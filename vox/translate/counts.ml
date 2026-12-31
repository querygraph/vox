(* Functions that count elements of a list, or steps into a tree.

   Each element of a list takes memory, so no list comes near [max_int] elements, and a count of
   them can't overflow. [List.length] uses this already. Here is the same for the author's own
   functions: [1 + length rest] becomes a sum that stops at [max_int], and no run can tell them apart.

   This assumes integers of 63 bits and a program with less than 2^63 bytes of memory. The processors that
   OxCaml compiles for give a program less than 2^57. With integers of 31 bits it would be false, so [Decode]
   leaves the sums of such a machine as they are.

   A cell of a list takes 24 bytes, so a list has less than 2^59 of them, and no string has more than 2^57
   characters. A sum of [several] such counts, as in [length a + length b], is below 2^61, and [max_int] is 2^62 - 1.

   The same is true for the steps on one path into any value, as from [Succ (Succ a)] to [a]. Each step
   from a value to one of the same type inside of it reaches another block in memory, of at least 16
   bytes, so a path has less than 2^59 of them.

   It is not true for all the nodes of a tree. A tree can use one part twice, so a tree that is small in
   memory can stand for more nodes than [max_int]. So [depth a + depth b] isn't such a count.

   Below, a list is any value like that, and its rests are the values of the same type inside of it. *)
open Program

(* A function counts if every call returns something between zero and the length of its list plus
   [allowance]. To see that, assume it of the calls inside, which are over sooner. *)
let allowance = 1000

(* So many counts can be added. *)
let several = 4

(* A function can also carry a count along, as in [go (count + 1) rest] or [go { t with count = t.count + 1 } rest].
   If it starts with a constant, the count is at most the number of elements in front of the rest, plus [allowance]. *)

(* What a function returns can also have counts inside, as in [count + 1, sum + x]. Each part of a
   tuple or a record is a count or not. Assume all of them of the calls inside, and drop those that
   the body doesn't keep, until the rest hold together. *)
type result = Count of int  (* A sum of at most so many counts. *) | Unknown | Each of result list

(* An integer that is never negative, or a value with such parts. *)
type bound =
  | Constant of int  (* It is at most this. *)
  | Below of int  (* It is at most the length of the whole list plus [allowance], minus this. *)
  | Carried of int  (* It is at most what the count can be at the start of this call, plus this. *)
  | Total of int  (* It is a sum of at most so many counts, and of constants. *)
  | Passed
      (* It comes from a call of a function that carries a count along: at most what the count can be
         at the start of this call, or [allowance] if that is more, plus the length of the whole list
         and [allowance]. The call inside has less of the list left, by as much as its count is larger. *)
  | Parts of bound option list  (* A tuple or a record. *)

type t = {
  name : string;
  place : int;  (* Which argument is the list. *)
  ty : ty;  (* The type of that argument. *)
  counters : (string * result) list;  (* The functions that count, and what they return. *)
  result : result;  (* What this function is assumed to return. *)
  carried : (int * result) list;  (* The arguments with counts that the function carries along. *)
  mutable next : int;  (* A slot that no variable has yet. *)
  mutable changed : bool;
  mutable passed : (int * result) list;  (* The same without those that can get larger than that in some call. *)
}

type known = {
  gone : int;  (* How many elements the list has at least. *)
  rests : (int * int) list;  (* The variables with a rest of the list, and how many elements are gone. *)
  counts : (int * bound) list;  (* The variables with a bound. *)
}

(* The arguments that a path can go into, lists first. *)
let paths inputs =
  let places = List.mapi (fun i ty -> i, ty) inputs in
  let lists, others = List.partition (function _, Data ("list", _) -> true | _ -> false) places in
  List.map fst (lists @ List.filter (function _, Data _ -> true | _ -> false) others)

(* The value of a call that returns this. *)
let rec returned count = function
  | Count n -> Some (count n)
  | Unknown -> None
  | Each parts -> Some (Parts (List.map (fun part -> returned count part) parts))

let rec counts = function Count _ -> true | Unknown -> false | Each parts -> List.exists counts parts

(* The parts whose bounds pass a test, among those that were assumed. *)
let rec kept test shape bound =
  match shape, bound with
  | Count n, Some b when test b -> Count n
  | Each shapes, Some (Parts bounds) -> Each (List.map2 (fun shape bound -> kept test shape bound) shapes bounds)
  (* No value at all, only an exception. *)
  | Each _, Some (Constant _) -> shape
  | (Count _ | Each _ | Unknown), _ -> Unknown

(* If the list is empty, a constant still has to fit below the limit. *)
let rec either a b =
  match a, b with
  | Some (Constant a), Some (Constant b) -> Some (Constant (max a b))
  | Some (Below a), Some (Below b) -> Some (Below (min a b))
  | Some (Constant c), Some (Below n) | Some (Below n), Some (Constant c) -> if c + n <= allowance then Some (Below n) else None
  | Some (Carried a), Some (Carried b) -> Some (Carried (max a b))
  | Some (Constant _), Some (Carried n) | Some (Carried n), Some (Constant _) -> Some (Carried n)
  | Some (Total a), Some (Total b) -> Some (Total (max a b))
  | Some (Constant _), Some (Total n) | Some (Total n), Some (Constant _) -> Some (Total n)
  | Some Passed, Some (Constant _ | Carried _ | Passed) | Some (Constant _ | Carried _), Some Passed -> Some Passed
  | Some (Parts a), Some (Parts b) when List.compare_lengths a b = 0 -> Some (Parts (List.map2 either a b))
  (* Only an exception has this bound where the other case has parts. *)
  | Some (Constant 0), Some (Parts parts) | Some (Parts parts), Some (Constant 0) -> Some (Parts parts)
  | Some (Constant _ | Below _ | Carried _ | Total _ | Passed | Parts _), Some (Constant _ | Below _ | Carried _ | Total _ | Passed | Parts _)
  | None, _ | _, None -> None

let sum known a b =
  match a, b with
  | Some (Constant c), Some (Carried n) | Some (Carried n), Some (Constant c) when n + c <= known.gone -> Some (Carried (n + c))
  | Some (Total a), Some (Total b) when a + b <= several -> Some (Total (a + b))
  | Some (Constant _), Some (Total n) | Some (Total n), Some (Constant _) -> Some (Total n)
  | Some (Constant a), Some (Constant b) when a + b <= allowance -> Some (Constant (a + b))
  | Some (Constant c), Some (Below n) | Some (Below n), Some (Constant c) when c <= n -> Some (Below (n - c))
  | _ -> None

(* The variables of a pattern with a value of type [ty], and how many steps each is from the start. [above] is
   the number of values of that type around this part of the pattern. *)
let rec rests ty above p =
  let inside = if p.pattern_type = ty then above + 1 else above in
  match p.shape with
  | Bind { slot; _ } -> if p.pattern_type = ty then [ slot, above ] else []
  | Alias (a, b) -> rests ty above a @ rests ty above b
  | Or (a, b) ->
    let others = rests ty above b in
    List.filter_map (fun (slot, n) -> Option.map (fun m -> slot, min n m) (List.assoc_opt slot others)) (rests ty above a)
  | Case { parts; _ } | Product parts -> List.concat_map (rests ty inside) parts
  | _ -> []

(* How many values of type [ty] are inside each other at least, if a value fits a pattern. *)
let rec nested ty p =
  let deepest parts = List.fold_left (fun most p -> max most (nested ty p)) 0 parts + if p.pattern_type = ty then 1 else 0 in
  match p.shape with
  | Alias (a, b) -> max (nested ty a) (nested ty b)
  | Or (a, b) -> min (nested ty a) (nested ty b)
  | Case { parts; _ } | Product parts -> deepest parts
  | _ -> deepest []

(* A part of the list with [gone] elements in front of it meets a pattern. *)
let meet ty known gone p =
  { known with gone = max known.gone (gone + max 0 (nested ty p - 1)); rests = rests ty gone p @ known.rests }

(* A part of a value that has no expression of its own. It can't be a rest of the list. *)
let nothing span = { term = Pair []; ty = Tuple []; span }

(* What the variables of a pattern are, if it meets the value of [e]. *)
let rec learn ty known p (e : expr) bound =
  let several n = match bound with Some (Parts bounds) when List.length bounds = n -> bounds | _ -> List.init n (fun _ -> None) in
  let all known parts values =
    let bounds = several (List.length parts) in
    List.fold_left2 (fun known (p, e) bound -> learn ty known p e bound) known (List.combine parts values) bounds in
  match p.shape, e.term with
  | Product parts, Pair values when List.compare_lengths parts values = 0 -> all known parts values
  | (Product parts | Case { parts; width = Some _; _ }), _ ->
    all known parts (List.map (fun _ -> nothing e.span) parts)
  | Alias (a, b), _ when bound <> None -> learn ty (learn ty known a e bound) b e bound
  | _, Var slot when List.mem_assoc slot known.rests -> meet ty known (List.assoc slot known.rests) p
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
  | Primitive ({ name = "Iarray.length"; args = [ s ]; _ } as p) when s.ty = string ->
    { e with term = Primitive { p with args = [ inside s ] } }, Some (Total 1)
  | Pair values ->
    let values, bounds = List.split (List.map (read t known) values) in
    { e with term = Pair values }, Some (Parts bounds)
  | Record ({ base; fields; _ } as record) ->
    let base = Option.map (read t known) base in
    let field i = function
      | Some value -> let value, bound = read t known value in Some value, bound
      | None -> None, (match base with Some (_, Some (Parts bounds)) -> List.nth bounds i | _ -> None) in
    let fields, bounds = List.split (List.mapi field fields) in
    { e with term = Record { record with base = Option.map fst base; fields } }, Some (Parts bounds)
  | Field ({ base; index; _ } as field) ->
    let base, bound = read t known base in
    { e with term = Field { field with base } }, (match bound with Some (Parts bounds) -> List.nth bounds index | _ -> None)
  | Assert a ->
    let body, bound = read t known a.body in
    { e with term = Assert { a with test = inside a.test; body } }, bound
  | Let (p, value, body) ->
    let value, bound = read t known value in
    let body, result = read t (learn t.ty known p value bound) body in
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
    let cases, result = read_cases t (fun p -> learn t.ty known p subject bound) cases in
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
    let fits = function
      | Constant _ -> true
      | Carried more -> (match gone with Some gone -> more <= gone | None -> false)
      | _ -> false in
    t.passed <- List.map (fun (i, shape) -> i, kept fits shape (Option.bind (List.nth_opt args i) snd)) t.passed;
    { e with term = Call (name, List.map fst args) },
    Option.bind gone (fun gone -> returned (fun _ -> if t.carried = [] then Below gone else Passed) t.result)
  | Call (name, args) when List.mem_assoc name t.counters -> { e with term = Call (name, List.map inside args) }, returned (fun n -> Total n) (List.assoc name t.counters)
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
    let last p = if place = List.length f.params then meet t.ty known 0 p else known in
    let cases, bound = read_cases t last cases in
    Function_cases cases, bound

(* [f] with sums that stop, if it counts the elements of the argument at [place], and which parts of
   what it returns are such counts. [shape] has those that could be. *)
let rec count ?(carried = []) ~shape (f : func) place =
  let t = { name = f.name; place; ty = List.nth f.inputs place; counters = []; result = shape; carried; next = unused_slot f; changed = false; passed = carried } in
  let start known (i, shape) =
    match List.nth_opt f.params i with
    | Some p -> learn t.ty known p (nothing f.span) (returned (fun _ -> Carried 0) shape)
    | None -> known in
  let known = List.fold_left start { gone = 0; rests = []; counts = [] } carried in
  let known = Option.fold ~none:known ~some:(meet t.ty known 0) (List.nth_opt f.params place) in
  let body, bound = read_body t known ~place f in
  if t.passed <> carried then
    match List.filter (fun (_, shape) -> counts shape) t.passed with
    | [] -> None
    | carried -> count ~carried ~shape f place
  else
    let fits = function Constant _ | Below _ | Carried _ | Passed -> true | Total _ | Parts _ -> false in
    let kept = kept fits shape bound in
    if kept <> shape then count ~carried ~shape:kept f place
    else if counts shape || (t.changed && carried <> []) then Some ({ f with body }, shape)
    else None

(* [f] with sums of these counts that stop, and the counts that it returns itself. *)
let totals counters (f : func) =
  let t = { name = ""; place = -1; ty = Tuple []; counters; result = Unknown; carried = []; next = unused_slot f; changed = false; passed = [] } in
  let body, bound = read_body t { gone = 0; rests = []; counts = [] } ~place:(-1) f in
  let rec shape = function
    | Some (Total n) -> Count n
    | Some (Parts bounds) -> Each (List.map shape bounds)
    | _ -> Unknown in
  (if t.changed then { f with body } else f), shape bound

(* Which integers of this argument start with a constant in every call of [f] from another function?
   A property is about all numbers, and so is a rule that uses [f]. *)
let starts_small ~exported all (f : func) (i, shape) =
  let rec small shape (e : expr) =
    match shape, e.term with
    | Count _, Integer n when Z.sign n >= 0 && Z.leq n (Z.of_int allowance) -> shape
    | Each shapes, Pair parts -> Each (List.map2 small shapes parts)
    | Each shapes, Record { base = None; fields; _ } ->
      Each (List.map2 (fun shape field -> Option.fold ~none:Unknown ~some:(small shape) field) shapes fields)
    | _ -> Unknown in
  let named e = match e.term with Function name | Schedule_call { callee = name; _ } -> name = f.name | _ -> false in
  let use inside shape e =
    match e.term with
    | Call (name, args) when name = f.name ->
      if inside then shape else (match List.nth_opt args i with Some e -> small shape e | None -> Unknown)
    | _ -> if named e then Unknown else shape in
  let elsewhere shape (g : func) =
    if List.exists (fun (_, r) -> r.predicate = f.name) g.rules then Unknown
    else List.fold_left (use (g.name = f.name)) shape (expressions g) in
  if exported f || f.check <> None || f.law <> None then Unknown else List.fold_left elsewhere shape all

(* Every integer in a tuple or a record of this type, a few levels down. *)
let rec integers ?(depth = 3) all ty =
  let each parts = Each (List.map (fun part -> integers ~depth:(depth - 1) all part) parts) in
  match ty with
  | _ when ty = int -> Count 1
  | _ when depth = 0 -> Unknown
  | Tuple parts -> each parts
  | Data (name, args) ->
    (match List.find_opt (fun d -> d.data_name = name) all with
     | Some { record = Some _; variants = [ v ]; _ } -> each (List.map (Instance.apply args) v.fields)
     | _ -> Unknown)
  | _ -> Unknown

(* [exported] says which functions another file can call. *)
let declarations ~exported all =
  let functions = functions all and types = data_types all in
  let one (f : func) =
    let places = List.mapi (fun i ty -> i, ty) f.inputs in
    let lists = paths f.inputs in
    let first count f = Option.value (List.find_map (count f) lists) ~default:(f, Unknown) in
    let shape = integers types f.output in
    let f, made = if counts shape then first (count ~shape) f else f, Unknown in
    let start (i, ty) =
      let shape = starts_small ~exported functions f (i, integers types ty) in
      if counts shape then Some (i, shape) else None in
    match if lists = [] then [] else List.filter_map start places with
    | [] -> f, made
    | carried ->
      let f, carries = first (count ~carried ~shape) f in
      f, if counts made then made else carries in
  let all = List.map (function Function_def f when f.recursive -> let f, made = one f in Function_def f, made | d -> d, Unknown) all in
  let add counters = function
    | Function_def f, made when counts made -> (f.name, made) :: counters, Function_def f
    | Function_def f, _ ->
      let f, made = totals counters f in
      (if counts made then (f.name, made) :: counters else counters), Function_def f
    | d, _ -> counters, d in
  snd (List.fold_left_map add [] all)
