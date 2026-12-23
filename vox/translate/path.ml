(* What is known on one path through a program: inequalities, tested bits and array reads.

   Arrays are immutable, so two reads at equal positions agree. The positions can turn out
   to be equal only after the reads, when a later test compares them. *)

type value =
  | Bit of bool
  | Opaque of string  (* A Boolean or a value of an unknown type, as it is spelled. *)
  | Int of Term.t
  | Member of string * string  (* The name of an enumeration, and how the value is spelled. *)
  | Optional of value option
  | Row of Program.data * value list
  | Buffer of buffer

and buffer = {
  name : string;
  cells : string option;  (* A proof that every integer in the array fits. *)
  element : Program.ty;
  record : Program.data option;
}

type observation = Certain | Missing of string | Present of { equation : string; payload : string }

type read = { buffer : buffer; index : Term.t; valid : string; seen : observation }

(* A call of a promised function. Two calls with the same arguments have one result. *)
type call = { promise : Promise.t; types : Program.ty list; arguments : string list }

type t = {
  order : Order.t;
  bits : (string * (bool * string)) list;  (* The latest first, with proofs. *)
  tags : (string * (string * string)) list;  (* The constructors of enumerations, with proofs. *)
  reads : read list;
  answers : (call * (string * value)) list;  (* The latest first. *)
}

let length buffer = Term.atom (buffer.name ^ ".0")
let position = Term.atom Target.position
let low = Term.atom Target.low
let high = Term.atom Target.high
let byte = Digits.literal (Z.of_int 255)

(* The least and the greatest value of a type. *)
let range ty = if ty = Program.char then Term.zero, byte else low, high

let within lo x hi proof : Order.fact list =
  [ { left = lo; right = x; proof = proof ^ ".0" }; { left = x; right = hi; proof = proof ^ ".1" } ]

(* The position is one of the array's. *)
let inside index buffer proof : Order.fact list =
  [ { left = Term.zero; right = index; proof = proof ^ ".0" };
    { left = Term.shift 1 index; right = length buffer; proof = proof ^ ".1" } ]

(* A value of a simple type. *)
let scalar ty text =
  match ty with
  | _ when ty = Program.int || ty = Program.char -> Int (Term.atom text)
  | Program.Data (name, []) when ty <> Program.bool -> Member (name, text)
  | _ -> Opaque text

(* A record as its fields, each read from [text]. *)
let row record field text =
  Row (record, List.mapi (fun i ty -> field ty (Text.app (Records.projection record i) [ text ])) (Records.fields record))

let stored record = row record scalar

let content { buffer; index; valid; seen } =
  let value text =
    match buffer.record with
    | Some record -> stored record text
    | None -> scalar (match buffer.element with Data ("option", [ payload ]) -> payload | ty -> ty) text in
  match seen with
  | Missing _ -> None
  | Present { payload; _ } -> Some (value payload)
  | Certain -> Some (value (Printf.sprintf "(%s.1 %s %s)" buffer.name (Term.show index) valid))

(* The integers and bits that a read gives, with the field that each one is in. *)
let parts read =
  match content read with
  | None -> []
  | Some (Row (record, values)) -> List.mapi (fun i v -> Some (Records.projection record i), v) values
  | Some value -> [ None, value ]

let equation read =
  match read.seen with Certain -> None | Missing equation | Present { equation; _ } -> Some equation

(* What it means that an integer, or every integer of a record, fits. The condition on a record
   is a product, with one part for each integer. *)
let bounded value proof =
  let integers = List.filter_map (function Int x -> Some x | _ -> None) (match value with Row (_, values) -> values | v -> [ v ]) in
  let part i = if List.length integers = 1 then proof else Printf.sprintf "%s.%d" proof i in
  List.concat (List.mapi (fun i x -> within low x high (part i)) integers)

let bounds read =
  match content read, read.buffer.cells with
  | None, _ | _, None -> []
  | Some value, Some cells ->
    let proof = Text.app cells [ Term.show read.index; read.valid ] in
    let proof = match equation read with None -> proof | Some tag -> Text.app "Choice.bounded" [ proof; tag ] in
    if read.buffer.element = Program.char then match value with Int c -> within Term.zero c byte proof | _ -> []
    else bounded value proof

(* A proof that two reads are of the same cell. *)
let same_cell order a b =
  if a.buffer <> b.buffer then None
  else
    match Order.prove order a.index b.index, Order.prove order b.index a.index with
    | Some left, Some right ->
      Some (Text.app "Machine.sameCell"
        [ a.buffer.name; Term.show a.index; Term.show b.index; a.valid; b.valid; left; right ])
    | _ -> None

(* A proof that two reads gave the same content, or the same field of it. *)
let agree ?field order a b =
  match same_cell order a b, a.seen, b.seen with
  | Some proof, _, _ when field <> None -> Some (Text.app "ap₀" [ Option.get field; proof ])
  | None, _, _ -> None
  | proof, Certain, _ -> proof
  | Some proof, Present { equation = p; _ }, Present { equation = q; _ } -> Some (Text.app "Choice.agree" [ proof; p; q ])
  | _ -> None

let rec pairs = function [] -> [] | x :: rest -> List.map (fun y -> x, y) rest @ pairs rest

(* Learn what equal reads say about their integers, until there is nothing new. *)
let reconcile t =
  let integers (a, b) =
    match parts a, parts b with
    | (_ :: _ as xs), (_ :: _ as ys) when a.buffer = b.buffer ->
      let both (field, x) (_, y) = match x, y with Int x, Int y -> Some (a, b, field, x, y) | _ -> None in
      List.filter_map Fun.id (List.map2 both xs ys)
    | _ -> [] in
  let rec settle order pending =
    if pending = [] || Order.contradiction order <> None then order
    else begin
      let step (learned, later) ((a, b, field, x, y) as pair) =
        if Order.prove order x y <> None && Order.prove order y x <> None then learned, later
        else
          match agree ?field order a b with
          | None -> learned, pair :: later
          | Some proof ->
            let fact left right rule : Order.fact = { left; right; proof = Text.app rule [ proof ] } in
            fact y x "Machine.reverse" :: fact x y "Machine.via" :: learned, later in
      match List.fold_left step ([], []) pending with
      | [], _ -> order
      | learned, later -> settle (Order.extend order (List.rev learned)) (List.rev later)
    end in
  match t.reads with
  | [] | [ _ ] -> t
  | reads -> { t with order = settle t.order (List.concat_map integers (pairs reads)) }

let start order = { order; bits = []; tags = []; reads = []; answers = [] }
let extend t facts = reconcile { t with order = Order.extend t.order facts }
let record t name bit proof = { t with bits = (name, (bit, proof)) :: List.remove_assoc name t.bits }

(* Which constructor a value has. This settles every test of it. *)
let field_equal name proof = Text.app "ap₀" [ name; proof ]
let mark t text tag proof ~tags =
  let bit other = Text.app (Records.test other) [ text ], (other = tag, field_equal (Records.test other) proof) in
  { t with bits = List.map bit tags @ t.bits; tags = (text, (tag, proof)) :: t.tags }

let remember t call answer = { t with answers = (call, answer) :: t.answers }
let answer t call = List.assoc_opt call t.answers

let read t entry =
  let order = match bounds entry with [] -> t.order | facts -> Order.extend t.order facts in
  reconcile { t with order; reads = t.reads @ [ entry ] }

(* The reads, and fields of them, that [known] says something about. *)
let observed t known =
  let about read (field, value) = Option.map (fun known -> read, field, known) (known value) in
  List.concat_map (fun read -> List.filter_map (about read) (parts read)) t.reads

let observations t = observed t (function Opaque name -> List.assoc_opt name t.bits | _ -> None)
let constructors t = observed t (function Member (_, text) -> List.assoc_opt text t.tags | _ -> None)

let transport equal proof = Text.app "Machine.transportBit" [ equal; proof ]

(* What a bit is on this path, with a proof. *)
let bit t name =
  match List.assoc_opt name t.bits with
  | Some known -> Some known
  | None ->
    let known target (field, value) =
      let from (read, other, (bit, proof)) =
        if other <> field then None
        else Option.map (fun equal -> bit, transport equal proof) (agree ?field t.order read target) in
      if value = Opaque name then List.find_map from (observations t) else None in
    List.find_map (fun read -> List.find_map (known read) (parts read)) t.reads

(* A proof that two bits are equal. Two reads can agree before anything is known about them. *)
let same_bit t (a : value) (b : value) =
  let read x y =
    let from r (field, value) =
      let into s = if List.mem (field, y) (parts s) then agree ?field t.order r s else None in
      if value = x then List.find_map into t.reads else None in
    List.find_map (fun r -> List.find_map (from r) (parts r)) t.reads in
  let known = function
    | Bit bit -> Some (bit, "refl")
    | Opaque name -> bit t name
    | _ -> None in
  if a = b then Some "refl"
  else
    match read a b with
    | Some proof -> Some proof
    | None ->
      match known a, known b with
      | Some (x, p), Some (y, q) when x = y -> Some (Text.app "Reference.same" [ p; q ])
      | _ -> None

let contradiction t =
  let tags (a, b) =
    let differ empty full = 
      Option.map (fun equal -> Text.app "Choice.different" (equal :: List.filter_map equation [ empty; full ]))
        (same_cell t.order empty full) in
    match a.seen, b.seen with
    | Missing _, Present _ -> differ a b
    | Present _, Missing _ -> differ b a
    | _ -> None in
  let bits ((a, field, (x, p)), (b, other, (y, q))) =
    if x = y || field <> other then None
    else
      let conflict equal =
        let h = transport equal p in
        Text.app "Machine.conflict" (if x then [ q; h ] else [ h; q ]) in
      Option.map conflict (agree ?field t.order a b) in
  let members ((a, field, (x, p)), (b, other, (y, q))) =
    if x = y || field <> other then None
    else
      let is = field_equal (Records.test x) in
      let conflict equal = Text.app "Machine.conflict" [ is q; transport (is equal) (is p) ] in
      Option.map conflict (agree ?field t.order a b) in
  match Order.contradiction t.order with
  | Some proof -> Some proof
  | None ->
    match List.find_map tags (pairs (List.filter (fun r -> r.seen <> Certain) t.reads)) with
    | Some proof -> Some proof
    | None ->
      match List.find_map bits (pairs (observations t)) with
      | Some proof -> Some proof
      | None -> List.find_map members (pairs (constructors t))
