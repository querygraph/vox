(* Functions that count elements of a list.

   Each element of a list takes memory, so no list comes near [max_int] elements, and a count of
   them can't overflow. [List.length] uses this already. Here is the same for the author's own
   functions: [1 + length rest] becomes a sum that stops at [max_int], and no run can tell them apart.

   This is only right for lists. A tree can use one part twice, so a tree that is small in memory
   can stand for more nodes than [max_int]. *)
open Program

(* A function counts if every call returns something between zero and the length of its list plus
   [allowance]. To see that, assume it of the calls inside, which are over sooner. *)
let allowance = 1000

(* An integer that is never negative. *)
type bound =
  | Constant of int  (* It is at most this. *)
  | Below of int  (* It is at most the length of the whole list plus [allowance], minus this. *)

type t = {
  name : string;
  place : int;  (* Which argument is the list. *)
  mutable next : int;  (* A slot that no variable has yet. *)
  mutable changed : bool;
}

type known = {
  rests : (int * int) list;  (* The variables with a rest of the list, and how many elements are gone. *)
  counts : (int * bound) list;  (* The variables with an integer that has a bound. *)
}

let is_list = function Data ("list", _) -> true | _ -> false

(* If the list is empty, a constant still has to fit below the limit. *)
let either a b =
  match a, b with
  | Some (Constant a), Some (Constant b) -> Some (Constant (max a b))
  | Some (Below a), Some (Below b) -> Some (Below (min a b))
  | Some (Constant c), Some (Below n) | Some (Below n), Some (Constant c) -> if c + n <= allowance then Some (Below n) else None
  | None, _ | _, None -> None

let sum a b =
  match a, b with
  | Some (Constant a), Some (Constant b) when a + b <= allowance -> Some (Constant (a + b))
  | Some (Constant c), Some (Below n) | Some (Below n), Some (Constant c) when c <= n -> Some (Below (n - c))
  | _ -> None

(* A part of the list with [gone] elements in front of it meets a pattern. *)
let rec rests gone p =
  match p.shape with
  | Bind { slot; _ } -> [ slot, gone ]
  | Alias (a, b) -> rests gone a @ rests gone b
  | Case { constructor = { tag = "::"; _ }; parts = [ _; rest ]; _ } -> rests (gone + 1) rest
  | _ -> []

(* What the variables of a pattern are, if it meets the value of [e]. *)
let rec learn known p (e : expr) bound =
  match p.shape, e.term with
  | Product parts, Pair values when List.compare_lengths parts values = 0 ->
    List.fold_left2 (fun known p e -> learn known p e None) known parts values
  | _, Var slot when List.mem_assoc slot known.rests -> { known with rests = rests (List.assoc slot known.rests) p @ known.rests }
  | Bind { slot; _ }, _ -> (match bound with Some b -> { known with counts = (slot, b) :: known.counts } | None -> known)
  | _ -> known

(* [large + small] without an overflow. The compiled program computes the right operand first. *)
let stopping t (e : expr) ~most a b ~large_first =
  t.changed <- true;
  let make ty term = { e with term; ty } in
  let primitive ?family ty name args = make ty (Primitive { name; family; args; wraps = false }) in
  let name (e : expr) body =
    match e.term with
    | Var _ | Integer _ -> body e
    | _ ->
      let slot = t.next in
      t.next <- slot + 1;
      let p = { shape = Bind { slot; name = "count" }; pattern_type = int; pattern_span = e.span } in
      make int (Let (p, e, body { e with term = Var slot })) in
  name b (fun b -> name a (fun a ->
    let large = if large_first then a else b in
    let limit = make int Largest in
    let limit = if most = 1 then limit else primitive int "-" [ limit; make int (Integer (Z.of_int (most - 1))) ] in
    make int (If (primitive ~family:"int" bool "<" [ large; limit ], { e with term = (match e.term with Primitive p -> Primitive { p with args = [ a; b ] } | term -> term) }, large))))

(* An expression with sums that stop, and its bound. *)
let rec read t known (e : expr) =
  let inside e = fst (read t known e) in
  match e.term with
  | Integer n when e.ty = int && Z.sign n >= 0 && Z.leq n (Z.of_int allowance) -> e, Some (Constant (Z.to_int n))
  | Var slot -> e, List.assoc_opt slot known.counts
  | Raise _ | Unreachable _ -> e, Some (Constant 0)
  | Assert a ->
    let body, bound = read t known a.body in
    { e with term = Assert { a with test = inside a.test; body } }, bound
  | Let (p, value, body) ->
    let value, bound = read t known value in
    let body, result = read t (learn known p value bound) body in
    { e with term = Let (p, value, body) }, result
  (* This one stops already, as those of [List.length] do. *)
  | If ({ term = Primitive { name = "<"; args = [ { term = Var n; _ }; { term = Largest; _ } ]; _ }; _ },
        { term = Primitive { name = "+"; args = [ { term = Var m; _ }; { term = Integer one; _ } ]; _ }; _ }, { term = Var k; _ })
    when n = m && n = k && Z.equal one Z.one ->
    e, sum (List.assoc_opt n known.counts) (Some (Constant 1))
  | If (test, yes, no) ->
    let yes, a = read t known yes and no, b = read t known no in
    { e with term = If (inside test, yes, no) }, either a b
  | Match (subject, cases) ->
    let subject, bound = read t known subject in
    let cases, result = read_cases t (fun p -> learn known p subject bound) cases in
    { e with term = Match (subject, cases) }, result
  | Primitive ({ name = "+"; args = [ a; b ]; wraps = false; _ } as p) ->
    let a, first = read t known a and b, second = read t known b in
    let total = sum first second in
    (match total, first, second with
     | Some (Below _), Some (Constant most), _ when most > 0 -> stopping t { e with term = Primitive { p with args = [ a; b ] } } ~most a b ~large_first:false, total
     | Some (Below _), _, Some (Constant most) when most > 0 -> stopping t { e with term = Primitive { p with args = [ a; b ] } } ~most a b ~large_first:true, total
     | _ -> { e with term = Primitive { p with args = [ a; b ] } }, total)
  | Call (name, args) when name = t.name ->
    let bound = match List.nth_opt args t.place with
      | Some { term = Var slot; _ } -> Option.map (fun gone -> Below gone) (List.assoc_opt slot known.rests)
      | _ -> None in
    map_children inside e, bound
  | _ -> map_children inside e, None

and read_cases t known cases =
  let case c =
    let known = known c.pattern in
    let inside e = fst (read t known e) in
    let body, bound = read t known c.body in
    { c with guard = Option.map inside c.guard; admitted = Option.map inside c.admitted; body }, bound in
  let cases, bounds = List.split (List.map case cases) in
  cases, (match bounds with [] -> None | first :: rest -> List.fold_left either first rest)

(* [f] as a count of the elements of this argument, if it is one. *)
let count (f : func) place =
  let t = { name = f.name; place; next = unused_slot f; changed = false } in
  let known = { rests = Option.fold ~none:[] ~some:(rests 0) (List.nth_opt f.params place); counts = [] } in
  let body, bound =
    match f.body with
    | Expression e -> let e, bound = read t known e in Expression e, bound
    | Function_cases cases ->
      let last p = if place = List.length f.params then { known with rests = rests 0 p } else known in
      let cases, bound = read_cases t last cases in
      Function_cases cases, bound in
  if t.changed && bound <> None then Some { f with body } else None

let declarations all =
  let one = function
    | Function_def f when f.recursive && f.output = int ->
      let places = List.filter (fun i -> is_list (List.nth f.inputs i)) (List.mapi (fun i _ -> i) f.inputs) in
      Function_def (Option.value (List.find_map (count f) places) ~default:f)
    | d -> d in
  List.map one all
