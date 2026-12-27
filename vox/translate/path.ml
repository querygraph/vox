(* What is known on one path through a program: inequalities, tested bits and array reads.

   Arrays are immutable, so two reads at equal positions agree. The positions can turn out
   to be equal only after the reads, when a later test compares them. *)

type value =
  | Bit of bool
  | Opaque of string  (* A Boolean or a value of an unknown type, as it is spelled. *)
  | Int of Term.t
  | Made of string * value list  (* A constructor with its parts. That of a tuple has no name. *)
  | Unknown of { ty : Program.ty; text : string; fits : string option }
      (* It has several constructors, and a match has to find out which. [fits] proves that its
         integers fit. *)
  | Buffer of buffer

and buffer = {
  name : string;
  cells : string option;  (* A proof that every integer in the array fits. *)
  element : Program.ty;
  size : Term.t option;  (* The length of a constant, or of two strings together. *)
  made : made;
}

and made =
  | Given
  | Constant of string
  | Joined of buffer * buffer  (* One string after another. *)
  | Part of buffer * Term.t  (* The characters of a string from this position on. *)
  | Looped of { loop : string; types : Program.ty list; inputs : value list; given : string }
      (* What a loop makes of these arguments. [given] is the proof of [Direct.Made]. *)

(* Is every part of this value known? *)
let rec constant = function
  | Bit _ -> true
  | Int n -> List.for_all (fun (atom, _) -> Digits.is_literal atom) (snd (Term.linear n))
  | Made (_, parts) -> List.for_all constant parts
  | Opaque _ | Unknown _ | Buffer _ -> false

type observation = Certain | Missing of string | Present of { equation : string; payload : string }

type read = {
  buffer : buffer;
  index : Term.t;
  valid : string;
  seen : observation;
  content : value option;  (* Nothing if the element is an option that is absent. *)
  parts : (string option * value) list;  (* Its scalars, each with the function that reads it. *)
}

(* A call of a promised function. Two calls with the same arguments have one result. *)
type call = { promise : Promise.t; types : Program.ty list; arguments : string list }

(* [origin] has the steps that led to the call, with an equal value in place of an argument: the
   function and the argument of each. *)
type answer = { given : string; value : value; inputs : value list; origin : (string * string) list }

(* Two values that are equal, each with its spelling, and the proof. *)
type equation = { ty : Program.ty; left : string * value; right : string * value; same : string }

type t = {
  order : Order.t;
  bits : (string * (bool * string)) list;  (* The latest first, with proofs. *)
  tags : (string * (string * value list * string)) list;
      (* The constructors of unknown values, with their parts and proofs. *)
  reads : read list;
  answers : (call * answer) list;  (* The latest first. *)
  equations : equation list;  (* Those of lists and trees that a definition gave. [=] can give more. *)
  revisited : (string * string) list;  (* The answers for which an equal value took the place of an argument. *)
  origin : (string * string) list;  (* That of the next calls. *)
  sums : (Term.t * Term.t) list;  (* The names of computed integers. *)
  quotients : ((Term.t * Term.t) * (Term.t * Term.t)) list;  (* The quotient and remainder of two integers. *)
  areas : ((Term.t * Term.t) * Term.t) list;  (* The product of two integers that both vary. *)
  products : ((string * string) * Term.t) list;  (* A quotient times a positive constant. *)
}

let length buffer = Option.value buffer.size ~default:(Term.atom (buffer.name ^ ".0"))
let cell buffer index valid = Printf.sprintf "(%s.1 %s %s)" buffer.name (Term.show index) valid
let position = Term.atom Target.position
let low = Term.atom Target.low
let high = Term.atom Target.high
let byte = Digits.literal (Z.of_int 255)

let within lo x hi proof : Order.fact list =
  [ { left = lo; right = x; proof = proof ^ ".0" }; { left = x; right = hi; proof = proof ^ ".1" } ]

(* The position is one of the array's. *)
let inside index buffer proof : Order.fact list =
  [ { left = Term.zero; right = index; proof = proof ^ ".0" };
    { left = Term.shift 1 index; right = length buffer; proof = proof ^ ".1" } ]

(* The value that is spelled [text], and what a proof that it fits says about its integers. *)
let rec known layouts ?fits ty text : value * Order.fact list =
  let integer lo hi =
    let x = Term.atom text in
    Int x, Option.fold ~none:[] ~some:(within lo x hi) fits in
  if ty = Program.int then integer low high
  else if ty = Program.char then integer Term.zero byte
  else if Fragment.array ty then
    let cells = Option.map (fun proof -> proof ^ ".1") fits in
    let size = Option.fold ~none:[] ~some:(fun proof -> within Term.zero (Term.atom (text ^ ".0")) high (proof ^ ".0")) fits in
    Buffer { name = text; cells; element = Fragment.element ty; size = None; made = Given }, size
  else
    match Layouts.fields layouts ty with
    | Some types ->
      let proofs = Option.fold ~none:(List.map (fun _ -> None) types) ~some:(Layouts.parts_fit layouts ty (Layouts.tag layouts ty)) fits in
      let part i (ty', fits) = known layouts ?fits ty' (Text.app (Layouts.projection ty i) [ text ]) in
      let values, facts = List.split (List.mapi part (List.combine types proofs)) in
      Made (Layouts.tag layouts ty, values), List.concat facts
    | None -> (if Layouts.choices layouts ty = None then Opaque text else Unknown { ty; text; fits }), []

(* The scalars and the unknown values in a value, each with the function that reads it. *)
let scalars layouts ty value =
  let rec go ty value read =
    match value, Layouts.fields layouts ty with
    | Made (_, values), Some types ->
      List.concat (List.mapi (fun i (ty', v) -> go ty' v (Layouts.projection ty i :: read)) (List.combine types values))
    | Buffer b, _ -> go Program.int (Int (length b)) ("Machine.extent" :: read)
    | _ ->
      let path = match read with
        | [] -> None
        | [ name ] -> Some name
        | names -> Some (Printf.sprintf "(λ v₀. %s)" (List.fold_right (fun name x -> Text.app name [ x ]) names "v₀")) in
      [ path, value ] in
  go ty value []

let equation read =
  match read.seen with Certain -> None | Missing equation | Present { equation; _ } -> Some equation

(* A proof that two reads are of the same cell. *)
let same_cell order a b =
  if a.buffer <> b.buffer then None
  else
    match Order.prove order a.index b.index, Order.prove order b.index a.index with
    | Some left, Some right ->
      Some (Text.app "Machine.sameCell"
        [ a.buffer.name; Term.show a.index; Term.show b.index; a.valid; b.valid; left; right ])
    | _ -> None

(* A proof that two reads gave the same content, or the same part of it. *)
let agree ?field order a b =
  let same =
    match same_cell order a b, a.seen, b.seen with
    | proof, Certain, _ -> proof
    | Some proof, Present { equation = p; _ }, Present { equation = q; _ } -> Some (Text.app "Choice.agree" [ proof; p; q ])
    | _ -> None in
  Option.map (fun proof -> match field with None -> proof | Some field -> Text.app "ap₀" [ field; proof ]) same

let rec pairs = function [] -> [] | x :: rest -> List.map (fun y -> x, y) rest @ pairs rest

(* Learn what equal reads say about their integers, until there is nothing new. *)
let reconcile t =
  let integers (a, b) =
    match a.parts, b.parts with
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

let start order = { order; bits = []; tags = []; reads = []; answers = []; equations = []; revisited = []; origin = []; sums = []; quotients = []; areas = []; products = [] }
let extend t facts = reconcile { t with order = Order.extend t.order facts }
let record t name bit proof = { t with bits = (name, (bit, proof)) :: List.remove_assoc name t.bits }

(* Which constructor a value has. This settles every test of it. *)
let field_equal name proof = Text.app "ap₀" [ name; proof ]
let mark t ~ty text tag parts proof ~tags =
  let bit other = Text.app (Eliminators.test ty other) [ text ], (other = tag, field_equal (Eliminators.test ty other) proof) in
  { t with bits = List.map bit tags @ t.bits; tags = (text, (tag, parts, proof)) :: t.tags }

let remember t call answer = { t with answers = (call, answer) :: t.answers }
let answer t call = List.assoc_opt call t.answers

(* An earlier call that only differs in values which are known to be equal, such as [l] and [x :: rest]
   after a match on [l]. Each difference has its place, whether [l] is in the earlier call, and the
   proof that [l] is equal to the other one. [spelled] writes a constructor with its parts. [same]
   may know another reason why two arguments at this place are equal. *)
let similar t call ~spelled ~same =
  let equal i (before, now) =
    if before = now then Some None
    else
      let known text other = match List.assoc_opt text t.tags with
        | Some (tag, parts, proof) when spelled i (Made (tag, parts)) = other -> Some proof
        | _ -> None in
      match known before now, known now before with
      | Some proof, _ -> Some (Some (i, true, proof))
      | None, Some proof -> Some (Some (i, false, proof))
      | None, None -> Option.map (fun proof -> Some (i, true, proof)) (same i before now) in
  let about (other, answer) =
    if other.promise <> call.promise || other.types <> call.types then None
    else
      let places = List.mapi equal (List.combine other.arguments call.arguments) in
      if List.mem None places then None else Some (other, answer, List.filter_map Option.get places) in
  List.find_map about t.answers

let named t z = List.find_map (fun (sum, name) -> if Term.equal sum z then Some name else None) t.sums

let find x y entries =
  Option.map snd (List.find_opt (fun ((a, b), _) -> Term.equal a x && Term.equal b y) entries)

let quotient t x y = find x y t.quotients
let area t x y = find x y t.areas
let product t x factor = List.assoc_opt (Term.show x, Z.to_string factor) t.products

let read t entry facts =
  let order = if facts = [] then t.order else Order.extend t.order facts in
  reconcile { t with order; reads = t.reads @ [ entry ] }

(* The reads, and fields of them, that [known] says something about. *)
let observed t known =
  let about read (field, value) = Option.map (fun known -> read, field, known) (known value) in
  List.concat_map (fun read -> List.filter_map (about read) read.parts) t.reads

let observations t = observed t (function Opaque name -> List.assoc_opt name t.bits | _ -> None)
let constructors t = observed t (function Unknown { text; ty; _ } -> Option.map (fun known -> ty, known) (List.assoc_opt text t.tags) | _ -> None)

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
    List.find_map (fun read -> List.find_map (known read) read.parts) t.reads

(* A proof that two bits are equal. Two reads can agree before anything is known about them. *)
let same_bit t (a : value) (b : value) =
  let read x y =
    let from r (field, value) =
      let into s = if List.mem (field, y) s.parts then agree ?field t.order r s else None in
      if value = x then List.find_map into t.reads else None in
    List.find_map (fun r -> List.find_map (from r) r.parts) t.reads in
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
  let members ((a, field, (ty, (x, _, p))), (b, other, (_, (y, _, q)))) =
    if x = y || field <> other then None
    else
      let is = field_equal (Eliminators.test ty x) in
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
