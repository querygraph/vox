(* Functions that count elements of a list.

   Each element of a list takes memory, so no list comes near [max_int] elements, and a count of
   them can't overflow. [List.length] uses this already. Here is the same for the author's own
   functions: [1 + length rest] becomes a sum that stops at [max_int], and no run can tell them apart.

   The same is true for a sum of a few counts, such as [length a + length b]. A cell of a list takes
   24 bytes, so a list has less than 2^60 of them, and [max_int] is 2^62 - 1.

   This is only right for lists. A tree can use one part twice, so a tree that is small in memory
   can stand for more nodes than [max_int]. *)
open Program

(* A function counts if every call returns something between zero and the length of its list plus
   [allowance]. To see that, assume it of the calls inside, which are over sooner. *)
let allowance = 1000

(* So many counts can be added. *)
let several = 4

(* A function can also carry a count along, as in [go (count + 1) rest]. If it starts with a constant,
   the count is at most the number of elements in front of the rest, plus [allowance]. *)

(* An integer that is never negative. *)
type bound =
  | Constant of int  (* It is at most this. *)
  | Below of int  (* It is at most the length of the whole list plus [allowance], minus this. *)
  | Carried of int  (* It is at most what the count can be at the start of this call, plus this. *)
  | Total of int  (* It is a sum of at most so many counts, and of constants. *)
  | Passed
      (* It comes from a call of a function that carries a count along: at most what the count can be
         at the start of this call, or [allowance] if that is more, plus the length of the whole list
         and [allowance]. The call inside has less of the list left, by as much as its count is larger. *)

type t = {
  name : string;
  place : int;  (* Which argument is the list. *)
  counters : (string * int) list;  (* The functions that count, and how many counts they add. *)
  carried : int list;  (* Which arguments are counts that the function carries along. *)
  mutable next : int;  (* A slot that no variable has yet. *)
  mutable changed : bool;
  mutable larger : int list;  (* Those of them that can get larger than that in some call. *)
}

type known = {
  gone : int;  (* How many elements the list has at least. *)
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
  | Some (Carried a), Some (Carried b) -> Some (Carried (max a b))
  | Some (Constant _), Some (Carried n) | Some (Carried n), Some (Constant _) -> Some (Carried n)
  | Some (Total a), Some (Total b) -> Some (Total (max a b))
  | Some (Constant _), Some (Total n) | Some (Total n), Some (Constant _) -> Some (Total n)
  | Some Passed, Some (Constant _ | Carried _ | Passed) | Some (Constant _ | Carried _), Some Passed -> Some Passed
  | Some (Below _ | Carried _ | Total _ | Passed), Some (Below _ | Carried _ | Total _ | Passed) | None, _ | _, None -> None

let sum known a b =
  match a, b with
  | Some (Constant c), Some (Carried n) | Some (Carried n), Some (Constant c) when n + c <= known.gone -> Some (Carried (n + c))
  | Some (Total a), Some (Total b) when a + b <= several -> Some (Total (a + b))
  | Some (Constant _), Some (Total n) | Some (Total n), Some (Constant _) -> Some (Total n)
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

(* How many elements a list has if it fits a pattern. *)
let rec needs p =
  match p.shape with
  | Alias (a, b) -> max (needs a) (needs b)
  | Or (a, b) -> min (needs a) (needs b)
  | Case { constructor = { tag = "::"; _ }; parts = [ _; rest ]; _ } -> 1 + needs rest
  | _ -> 0

let meet known gone p = { known with gone = max known.gone (gone + needs p); rests = rests gone p @ known.rests }

(* What the variables of a pattern are, if it meets the value of [e]. *)
let rec learn known p (e : expr) bound =
  match p.shape, e.term with
  | Product parts, Pair values when List.compare_lengths parts values = 0 ->
    List.fold_left2 (fun known p e -> learn known p e None) known parts values
  | _, Var slot when List.mem_assoc slot known.rests -> meet known (List.assoc slot known.rests) p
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
    make int (If (primitive ~family:"int" bool "<" [ large; limit ], { e with term = (match e.term with Primitive p -> Primitive { p with args = [ a; b ] } | term -> term) }, make int Largest))))

(* The sum of two counts, or [max_int] if it is larger. *)
let total ~slot (e : expr) a b =
  let make ty term = { e with term; ty } in
  let primitive ?family ty name args = make ty (Primitive { name; family; args; wraps = false }) in
  let variable slot = make int (Var slot) in
  let name slot value body =
    make int (Let ({ shape = Bind { slot; name = "count" }; pattern_type = int; pattern_span = e.span }, value, body)) in
  let first = variable (slot + 1) and second = variable slot in
  let fits = primitive ~family:"int" bool "<=" [ first; primitive int "-" [ make int Largest; second ] ] in
  name slot b (name (slot + 1) a (make int (If (fits, primitive int "+" [ first; second ], make int Largest))))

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
  | If ({ term = Primitive { name = "<"; family = Some "int"; args = [ { term = Var n; _ }; { term = Var _ | Integer _ | Largest; _ } ]; _ }; _ },
        { term = Primitive { name = "+"; args = [ { term = Var m; _ }; { term = Integer one; _ } ]; _ }; _ }, { term = Var k; _ })
    when n = m && n = k && Z.equal one Z.one ->
    e, sum known (List.assoc_opt n known.counts) (Some (Constant 1))
  | If (test, yes, no) ->
    let yes, a = read t known yes and no, b = read t known no in
    { e with term = If (inside test, yes, no) }, either a b
  | Match (subject, cases) ->
    let subject, bound = read t known subject in
    let cases, result = read_cases t (fun p -> learn known p subject bound) cases in
    { e with term = Match (subject, cases) }, result
  | Primitive ({ name = "+"; args = [ a; b ]; wraps = false; _ } as p) ->
    let a, first = read t known a and b, second = read t known b in
    let sum_ = sum known first second in
    (match sum_, first, second with
     | Some (Total _), Some (Total _), Some (Total _) ->
       let slot = t.next in
       t.next <- slot + 2;
       t.changed <- true;
       total ~slot e a b, sum_
     | Some (Below _ | Carried _ | Total _), Some (Constant most), _ when most > 0 -> stopping t { e with term = Primitive { p with args = [ a; b ] } } ~most a b ~large_first:false, sum_
     | Some (Below _ | Carried _ | Total _), _, Some (Constant most) when most > 0 -> stopping t { e with term = Primitive { p with args = [ a; b ] } } ~most a b ~large_first:true, sum_
     | _ -> { e with term = Primitive { p with args = [ a; b ] } }, sum_)
  | Call (name, args) when name = t.name ->
    let args = List.map (read t known) args in
    let gone = match List.nth_opt args t.place with Some ({ term = Var slot; _ }, _) -> List.assoc_opt slot known.rests | _ -> None in
    let fits i =
      match Option.bind (List.nth_opt args i) snd, gone with
      | Some (Constant _), _ -> true
      | Some (Carried more), Some gone -> more <= gone
      | _ -> false in
    t.larger <- List.filter (fun i -> not (fits i)) t.carried @ t.larger;
    { e with term = Call (name, List.map fst args) }, Option.map (fun gone -> if t.carried = [] then Below gone else Passed) gone
  | Call (name, args) when List.mem_assoc name t.counters -> { e with term = Call (name, List.map inside args) }, Some (Total (List.assoc name t.counters))
  | _ -> map_children inside e, None

and read_cases t known cases =
  let case c =
    let known = known c.pattern in
    let inside e = fst (read t known e) in
    let body, bound = read t known c.body in
    { c with guard = Option.map inside c.guard; admitted = Option.map inside c.admitted; body }, bound in
  let cases, bounds = List.split (List.map case cases) in
  cases, (match bounds with [] -> None | first :: rest -> List.fold_left either first rest)

(* What does the function return? The list of the call is at [place]. *)
let read_body t known ~place (f : func) =
  match f.body with
  | Expression e -> let e, bound = read t known e in Expression e, bound
  | Function_cases cases ->
    let last p = if place = List.length f.params then meet known 0 p else known in
    let cases, bound = read_cases t last cases in
    Function_cases cases, bound

(* [f] with sums that stop, if it counts the elements of the argument at [place], and whether all
   that it returns is such a count. *)
let rec count ?(carried = []) (f : func) place =
  let t = { name = f.name; place; counters = []; carried; next = unused_slot f; changed = false; larger = [] } in
  let start i bound = match Option.map (fun p -> p.shape) (List.nth_opt f.params i) with Some (Bind { slot; _ }) -> [ slot, bound ] | _ -> [] in
  let known = { gone = 0; rests = []; counts = List.concat_map (fun i -> start i (Carried 0)) carried } in
  let known = Option.fold ~none:known ~some:(meet known 0) (List.nth_opt f.params place) in
  let body, bound = read_body t known ~place f in
  if t.larger <> [] then
    match List.filter (fun i -> not (List.mem i t.larger)) carried with
    | [] -> None
    | carried -> count ~carried f place
  else if bound <> None || (t.changed && carried <> []) then Some ({ f with body }, bound <> None)
  else None

(* [f] with sums of these counts that stop, and how many counts it adds itself. *)
let totals counters (f : func) =
  let t = { name = ""; place = -1; counters; carried = []; next = unused_slot f; changed = false; larger = [] } in
  let body, bound = read_body t { gone = 0; rests = []; counts = [] } ~place:(-1) f in
  (if t.changed then { f with body } else f), (match bound with Some (Total n) -> Some n | _ -> None)

(* Does every call of [f] from another function start with a constant here? A property is about
   all numbers, and so is a rule that uses [f]. *)
let starts_small ~exported all (f : func) i =
  let small e = match e.term with Integer n -> Z.sign n >= 0 && Z.leq n (Z.of_int allowance) | _ -> false in
  let named e = match e.term with Function name | Schedule_call { callee = name; _ } -> name = f.name | _ -> false in
  let fine e = match e.term with
    | Call (name, args) when name = f.name -> (match List.nth_opt args i with Some e -> small e | None -> false)
    | _ -> not (named e) in
  let elsewhere (g : func) =
    List.for_all (fun (_, r) -> r.predicate <> f.name) g.rules
    && List.for_all (if g.name = f.name then fun e -> not (named e) else fine) (expressions g) in
  (not (exported f)) && f.check = None && f.law = None && List.for_all elsewhere all

(* [exported] says which functions another file can call. *)
let declarations ~exported all =
  let functions = functions all in
  let one (f : func) =
    let places test = List.filter (fun i -> test (List.nth f.inputs i)) (List.mapi (fun i _ -> i) f.inputs) in
    let lists = places is_list in
    let first count f = Option.value (List.find_map (count f) lists) ~default:(f, false) in
    let f, counts = if f.output = int then first count f else f, false in
    match if lists = [] then [] else List.filter (starts_small ~exported functions f) (places (( = ) int)) with
    | [] -> f, counts
    | carried -> let f, carries = first (count ~carried) f in f, counts || carries in
  let all = List.map (function Function_def f when f.recursive -> let f, counts = one f in Function_def f, counts | d -> d, false) all in
  let add counters = function
    | Function_def f, true -> (f.name, 1) :: counters, Function_def f
    | Function_def f, false ->
      let f, counts = totals counters f in
      Option.fold ~none:counters ~some:(fun n -> (f.name, n) :: counters) counts, Function_def f
    | d, _ -> counters, d in
  snd (List.fold_left_map add [] all)
