(* What is known on one path through a program: inequalities, tested bits and array reads.

   Arrays are immutable, so two reads at equal positions agree. The positions can turn out
   to be equal only after the reads, when a later test compares them. *)

type value =
  | Bit of bool
  | Opaque of string  (* A Boolean or a value of an unknown type, as it is spelled. *)
  | Int of Term.t
  | Optional of value option
  | Buffer of buffer

and buffer = {
  name : string;
  cells : string option;  (* A proof that every integer in the array fits. *)
  optional : bool;
}

type observation = Certain | Missing of string | Present of { equation : string; payload : string }

type read = { buffer : buffer; index : Term.t; valid : string; seen : observation }

type t = {
  order : Order.t;
  bits : (string * (bool * string)) list;  (* The latest first, with proofs. *)
  reads : read list;
}

let length buffer = Term.atom (buffer.name ^ ".0")
let low = Term.atom Target.low
let high = Term.atom Target.high

let within lo x hi proof : Order.fact list =
  [ { left = lo; right = x; proof = proof ^ ".0" }; { left = x; right = hi; proof = proof ^ ".1" } ]

let content { buffer; index; valid; seen } =
  let value text = if buffer.cells <> None then Int (Term.atom text) else Opaque text in
  match seen with
  | Missing _ -> None
  | Present { payload; _ } -> Some (value payload)
  | Certain -> Some (value (Printf.sprintf "(%s.1 %s %s)" buffer.name (Term.show index) valid))

let equation read =
  match read.seen with Certain -> None | Missing equation | Present { equation; _ } -> Some equation

let bounds read =
  match content read, read.buffer.cells with
  | Some (Int x), Some cells ->
    let proof = Text.app cells [ Term.show read.index; read.valid ] in
    let proof = match equation read with None -> proof | Some tag -> Text.app "Choice.bounded" [ proof; tag ] in
    within low x high proof
  | _ -> []

(* A proof that two reads are of the same cell. *)
let same_cell order a b =
  if a.buffer <> b.buffer then None
  else
    match Order.prove order a.index b.index, Order.prove order b.index a.index with
    | Some left, Some right ->
      Some (Text.app "Machine.sameCell"
        [ a.buffer.name; Term.show a.index; Term.show b.index; a.valid; b.valid; left; right ])
    | _ -> None

(* A proof that two reads gave the same content. *)
let agree order a b =
  match same_cell order a b, a.seen, b.seen with
  | None, _, _ -> None
  | proof, Certain, _ -> proof
  | Some proof, Present { equation = p; _ }, Present { equation = q; _ } -> Some (Text.app "Choice.agree" [ proof; p; q ])
  | _ -> None

let rec pairs = function [] -> [] | x :: rest -> List.map (fun y -> x, y) rest @ pairs rest

(* Learn what equal reads say about their integers, until there is nothing new. *)
let reconcile t =
  let integers (a, b) =
    match content a, content b with
    | Some (Int x), Some (Int y) when a.buffer = b.buffer -> Some (a, b, x, y)
    | _ -> None in
  let rec settle order pending =
    if pending = [] || Order.contradiction order <> None then order
    else begin
      let step (learned, later) ((a, b, x, y) as pair) =
        if Order.prove order x y <> None && Order.prove order y x <> None then learned, later
        else
          match agree order a b with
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
  | reads -> { t with order = settle t.order (List.filter_map integers (pairs reads)) }

let start order = { order; bits = []; reads = [] }
let extend t facts = reconcile { t with order = Order.extend t.order facts }
let record t name bit proof = { t with bits = (name, (bit, proof)) :: List.remove_assoc name t.bits }

let read t entry =
  let order = match bounds entry with [] -> t.order | facts -> Order.extend t.order facts in
  reconcile { t with order; reads = t.reads @ [ entry ] }

(* The reads whose bit was tested, with the answers. *)
let observations t =
  let tested read =
    match content read with
    | Some (Opaque name) -> Option.map (fun known -> read, known) (List.assoc_opt name t.bits)
    | _ -> None in
  List.filter_map tested t.reads

let transport equal proof = Text.app "Machine.transportBit" [ equal; proof ]

(* What a bit is on this path, with a proof. *)
let bit t name =
  match List.assoc_opt name t.bits with
  | Some known -> Some known
  | None ->
    let from target (read, (bit, proof)) =
      Option.map (fun equal -> bit, transport equal proof) (agree t.order read target) in
    let known target =
      if content target = Some (Opaque name) then List.find_map (from target) (observations t) else None in
    List.find_map known t.reads

let contradiction t =
  let tags (a, b) =
    let differ empty full = 
      Option.map (fun equal -> Text.app "Choice.different" (equal :: List.filter_map equation [ empty; full ]))
        (same_cell t.order empty full) in
    match a.seen, b.seen with
    | Missing _, Present _ -> differ a b
    | Present _, Missing _ -> differ b a
    | _ -> None in
  let bits ((a, (x, p)), (b, (y, q))) =
    if x = y then None
    else
      let conflict equal =
        let h = transport equal p in
        Text.app "Machine.conflict" (if x then [ q; h ] else [ h; q ]) in
      Option.map conflict (agree t.order a b) in
  match Order.contradiction t.order with
  | Some proof -> Some proof
  | None ->
    match List.find_map tags (pairs (List.filter (fun r -> r.seen <> Certain) t.reads)) with
    | Some proof -> Some proof
    | None -> List.find_map bits (pairs (observations t))
