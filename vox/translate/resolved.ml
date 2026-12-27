(* A function on machine integers, with its operations and calls resolved. The model and the
   proof search both read it, so they agree on what the program does and in what order.
   Only the branch that is taken is evaluated. *)
open Program

type step = Up | Down
type arithmetic = Plus | Minus
type comparison = Less | At_most | Equal
type division = Quotient | Remainder

(* [source] is the expression as the author wrote it. An explanation of a failure runs that
   one, so that a mistake in resolving it cannot hide. *)
type expr = { node : node; source : Program.expr }

and node =
  | Var of int
  | Integer of Z.t
  | Text of string
  | Boolean of bool
  | Limit of step  (* The largest integer is [Up], and the smallest is [Down]. *)
  | Step of { step : step; wraps : bool; operand : expr }  (* Add or subtract one. *)
  | Arithmetic of { op : arithmetic; wraps : bool; left : expr; right : expr }
  | Scale of { factor : Z.t; swapped : bool; operand : expr }  (* Swapped if the factor comes first. *)
  | Multiply of expr * expr  (* Neither side is a constant. *)
  | Divide of { part : division; left : expr; right : expr }
  | Compare of comparison * expr * expr
  | Choose of expr * expr * expr
  | Make of string * expr list  (* A constructor with its parts. That of a tuple has no name. *)
  | Switch of { subject : expr; arms : (string * int option list * expr) list }
      (* One arm for each constructor, which can name its parts. *)
  | Share of { label : int; default : expr; body : expr }
      (* [default] is evaluated where [body] says [Otherwise], with the variables from here. *)
  | Otherwise of int
  | Bind of int option * expr * expr
  | Length of expr
  | Join of expr * expr * expr  (* The length of the result, then two strings, one after the other. *)
  | Slice of expr * expr * expr  (* A string, where to start, and how many characters to take. They are there. *)
  | Depth of expr  (* How long a list is, as a natural number without a limit. Only rules that Vox finds itself mention it. *)
  | Read of expr * expr
  | Record of { tag : string; base : expr option; fields : expr option list }
      (* A field without a value comes from [base], which is evaluated first. *)
  | Field of { index : int; base : expr }  (* A part of a record or a tuple. *)
  | Is of { tag : string; operand : expr }  (* Does the value have this constructor? *)
  | Assert of expr * expr
  | Unreachable of string  (* What would have to be shown to get past it. *)
  | Succeed of expr  (* The outcome of a parallel callback, which can also fail. *)
  | Fail of string
  | Call of { callee : definition; types : ty list; guard : definition option; args : expr list; library : library option }
  | Apply of expr * expr list  (* Call a function that is an argument. The first expression is its variable. *)
  | Again of { callee : string; guard : definition option; args : expr list }  (* A call within the [group]. *)

(* A checked function. The rules of [func] name definitions that come before it. *)
and definition = {
  func : func;
  source : Program.expr;
  body : body;
  group : string list;  (* The functions that need each other, with this one. *)
  structure : structure option;
  linear : bool;  (* Its proof needs sums, beyond steps of one. *)
  given : promise list;  (* The functions of libraries that it takes as arguments. *)
  context : promise list;  (* Those that its theorem mentions as well. *)
}

(* A function that first matches on one of its arguments, and passes a part of it to every call of
   itself, can be defined by cases on that argument. So can functions that need each other, if each
   passes on a part of its own argument. A function that merges two lists needs cases of both: every
   call passes on a part of the first one, or the same first one and a part of the second. A case
   has a shape for each of the [places]. *)
and structure = { places : int list; cases : (shape list * expr) list }

(* What such a case says about an argument: a constructor with its parts, and the variables for
   the whole and for the parts that have a name. *)
and shape = { slot : int option; made : (string * shape list) option }

(* A library's function that its callers know only by its rule. The rule can mention functions
   of libraries further down. *)
and promise = { unit_name : string; promised : string; needs : promise list }

and library = {
  library : string;  (* The name of its compilation unit. *)
  file : string;
  target : Target.t;
  definitions : (string * definition) list;  (* In the order of the source. *)
  below : library list;  (* The libraries that it uses itself. *)
  hides : bool;  (* It has machine arithmetic, so functions with a rule keep their bodies private. *)
}

(* A plain data function, here or in a library, that a worker uses without looking inside. *)
and mapped = { func : Program.func; types : ty list; imported : bool }

and body =
  | Compute of expr
  | Each of { array : int; index : int option; item : expr }  (* One result for every position of [array]. *)
  | Map of { array : int; mapped : mapped }
      (* A parallel worker that applies a plain data function to every element. *)
  | Fold of { array : int; seed : expr; index : int; accumulator : int; step : expr }
  | Search of { search : search; array : int; index : int; test : expr }
  | Entry of { validator : definition; worker : definition; call : Program.expr }
      (* Run the worker on inputs that the validator accepts. *)

let ty e = e.source.ty

(* The expressions that a function evaluates itself. *)
let parts = function
  | Compute e | Each { item = e; _ } | Search { test = e; _ } -> [ e ]
  | Fold { seed; step; _ } -> [ seed; step ]
  | Entry _ | Map _ -> []

let loops = function Compute _ -> false | Each _ | Map _ | Fold _ | Search _ | Entry _ -> true

let children e =
  match e.node with
  | Var _ | Integer _ | Text _ | Boolean _ | Limit _ | Otherwise _ | Unreachable _ -> []
  | Step { operand; _ } | Scale { operand; _ } | Length operand | Depth operand
  | Is { operand; _ } -> [ operand ]
  | Arithmetic { left; right; _ } -> [ left; right ]
  | Divide { left = a; right = b; _ } | Multiply (a, b) | Compare (_, a, b) | Bind (_, a, b) | Read (a, b) | Assert (a, b) -> [ a; b ]
  | Choose (a, b, c) | Join (a, b, c) | Slice (a, b, c) -> [ a; b; c ]
  | Make (_, parts) -> parts
  | Switch { subject; arms } -> subject :: List.map (fun (_, _, body) -> body) arms
  | Share { default; body; _ } -> [ default; body ]
  | Record { base; fields; _ } -> Option.to_list base @ List.filter_map Fun.id fields
  | Field { base; _ } | Succeed base -> [ base ]
  | Fail _ -> []
  | Apply (f, args) -> f :: args
  | Call { args; _ } | Again { args; _ } -> args

(* Change the expressions inside this one. *)
let map f e =
  let node = match e.node with
    | (Var _ | Integer _ | Text _ | Boolean _ | Limit _ | Otherwise _ | Unreachable _ | Fail _) as node -> node
    | Step s -> Step { s with operand = f s.operand }
    | Scale s -> Scale { s with operand = f s.operand }
    | Length a -> Length (f a)
    | Depth a -> Depth (f a)
    | Is i -> Is { i with operand = f i.operand }
    | Arithmetic a -> let left = f a.left in Arithmetic { a with left; right = f a.right }
    | Divide d -> let left = f d.left in Divide { d with left; right = f d.right }
    | Multiply (a, b) -> let a = f a in Multiply (a, f b)
    | Compare (op, a, b) -> let a = f a in Compare (op, a, f b)
    | Bind (slot, a, b) -> let a = f a in Bind (slot, a, f b)
    | Read (a, b) -> let a = f a in Read (a, f b)
    | Assert (a, b) -> let a = f a in Assert (a, f b)
    | Choose (a, b, c) -> let a = f a in let b = f b in Choose (a, b, f c)
    | Join (a, b, c) -> let a = f a in let b = f b in Join (a, b, f c)
    | Slice (a, b, c) -> let a = f a in let b = f b in Slice (a, b, f c)
    | Make (tag, parts) -> Make (tag, List.map f parts)
    | Switch { subject; arms } ->
      let subject = f subject in
      Switch { subject; arms = List.map (fun (tag, slots, body) -> tag, slots, f body) arms }
    | Share s -> let default = f s.default in Share { s with default; body = f s.body }
    | Record r -> let base = Option.map f r.base in Record { r with base; fields = List.map (Option.map f) r.fields }
    | Field { index; base } -> Field { index; base = f base }
    | Succeed a -> Succeed (f a)
    | Apply (g, args) -> let g = f g in Apply (g, List.map f args)
    | Call c -> Call { c with args = List.map f c.args }
    | Again a -> Again { a with args = List.map f a.args } in
  { e with node }

(* The body of a generic function for a call with these types. Only calls have types of their own. *)
let instantiate types body =
  let rec go e =
    let e = map go e in
    match e.node with
    | Call c -> { e with node = Call { c with types = List.map (Instance.apply types) c.types } }
    | _ -> e in
  if List.for_all Fun.id (List.mapi (fun i ty -> ty = Param i) types) then body else go body

let rec exists test e = test e || List.exists (exists test) (children e)

(* Name a value, unless the name is the subject of the first choice and has no other use. *)
let name slot value body =
  let rec uses e = (match e.node with Var other when other = slot -> 1 | _ -> 0) + List.fold_left (fun n e -> n + uses e) 0 (children e) in
  let is e = e.node = Var slot in
  let rec first e =
    match e.node with
    | Switch s when is s.subject -> Some { e with node = Switch { s with subject = value } }
    | Choose (test, yes, no) when is test -> Some { e with node = Choose (value, yes, no) }
    | Share s -> Option.map (fun body -> { e with node = Share { s with body } }) (first s.body)
    | _ -> None in
  match if uses body = 1 then first body else None with
  | Some body -> body
  | None -> { body with node = Bind (Some slot, value, body) }

(* Does it need the library's part about options? *)
let options e =
  exists (fun e -> match e.node with Share _ -> true | _ -> Fragment.exists_type Fragment.option (ty e)) e

let slot p = match p.shape with Bind { slot; _ } -> Some slot | _ -> None

(* Multiply by a constant with additions only, from its highest bit down. The partial
   results lie between zero and the answer, so they fit if the answer does. *)
let multiple ~known ~plus factor x =
  let sum n a b = match known n with Some value -> value | None -> plus n a b in
  let rec go bit n value =
    if bit < 0 then value
    else
      let twice = Z.add n n in
      let value = sum twice value value in
      if Z.testbit factor bit then go (bit - 1) (Z.succ twice) (sum (Z.succ twice) value x) else go (bit - 1) twice value in
  go (Z.numbits factor - 2) Z.one x

let scale ~zero ~plus ~minus factor x =
  if Z.sign factor = 0 then zero
  else multiple ~known:(fun _ -> None) ~plus:(fun _ -> plus) (Z.abs factor) (if Z.sign factor < 0 then minus zero x else x)

let fails body = List.exists (exists (fun e -> match e.node with Fail _ -> true | _ -> false)) (parts body)

let rec opened e =
  match e.node with
  | Switch { subject = { node = Var slot; _ }; arms } -> Some (slot, arms)
  | Share s ->
    let share (tag, slots, body) = tag, slots, { e with node = Share { s with body } } in
    Option.map (fun (slot, arms) -> slot, List.map share arms) (opened s.body)
  | _ -> None

let part slot = { slot; made = None }

(* The variables for something smaller than the argument. *)
let rec smaller shape = List.concat_map (fun s -> Option.to_list s.slot @ smaller s) (Option.fold ~none:[] ~some:snd shape.made)

let uses slot = exists (fun e -> e.node = Var slot)

(* The program may build a part of the argument again, as in [sorted (y :: rest)] after a match with
   [x :: y :: rest]. That is the part itself. *)
let rec rebuilt shape =
  match shape with
  | { slot = Some whole; made = Some (tag, (_ :: _ as parts)) } ->
    (* A part without a name can't be used, so nothing is known to be that part. *)
    let itself (v : expr) part = match v.node, part.slot with Var x, Some y -> x = y | _ -> false in
    let one e = match e.node with
      | Make (other, values) when other = tag && List.compare_lengths values parts = 0 && List.for_all2 itself values parts ->
        { e with node = Var whole }
      | _ -> e in
    let rec all e = one (map all e) in
    fun body -> List.fold_left (fun body part -> rebuilt part body) (all body) parts
  | { made = Some (_, parts); _ } -> fun body -> List.fold_left (fun body part -> rebuilt part body) body parts
  | _ -> Fun.id

(* A case for each constructor that a part of this one can have, if the body tells them apart. *)
let divide slot (shapes, body) =
  let rec matches e =
    (match e.node with Switch { subject = { node = Var other; _ }; arms } when other = slot -> [ arms ] | _ -> [])
    @ List.concat_map matches (children e) in
  match matches body with
  | [] -> None
  | (first :: _) as all ->
    let case (tag, _, _) =
      let arm arms = List.find (fun (other, _, _) -> other = tag) arms in
      let named = List.map (fun arms -> let _, slots, _ = arm arms in slots) all in
      let slots = List.fold_left (List.map2 (fun a b -> if a = None then b else a)) (List.hd named) (List.tl named) in
      (* Every match on this part gives the same names now. *)
      let others = List.concat_map (fun other -> List.filter_map Fun.id (List.map2 (fun a b -> Option.bind a (fun a -> Option.map (fun b -> b, a) b)) slots other)) named in
      let rec follow e =
        match e.node with
        | Switch { subject = { node = Var other; _ }; arms } when other = slot -> let _, _, body = arm arms in follow body
        | Var other when List.mem_assoc other others -> { e with node = Var (List.assoc other others) }
        | _ -> map follow e in
      let rec fill s =
        if s.slot = Some slot then { s with made = Some (tag, List.map part slots) }
        else { s with made = Option.map (fun (tag, parts) -> tag, List.map fill parts) s.made } in
      List.map fill shapes, follow body in
    Some (List.map case first)

(* Does every call in such a case pass on something smaller? The arguments at the first places can
   be the same as here, and the next one then has to be a part of this one. *)
let rec closer found shapes e =
  (match e.node with
   | Again { callee; args; _ } ->
     let rec smaller_ shapes places =
       match shapes, places with
       | shape :: shapes, place :: places ->
         (match (List.nth args place).node with
          | Var x -> List.mem x (smaller shape) || (shape.slot = Some x && smaller_ shapes places)
          | _ -> false)
       | _ -> false in
     Option.fold ~none:false ~some:(fun s -> smaller_ shapes s.places) (List.assoc_opt callee found)
   | _ -> true)
  && List.for_all (closer found shapes) (children e)

(* The structures of [found] whose calls all get closer to an end, with a case for each part that
   they need. *)
let settled group found =
  let rec settle (shapes, body) =
    let body = List.fold_left (fun body shape -> rebuilt shape body) body shapes in
    if closer found shapes body then Some [ shapes, body ]
    else
      let slots = List.concat_map (fun shape -> if shape.made = None then Option.to_list shape.slot else smaller shape) shapes in
      Option.bind (List.find_map (fun slot -> divide slot (shapes, body)) slots) all
  and all cases =
    let settled = List.map settle cases in
    if List.mem None settled then None else Some (List.concat_map Option.get settled) in
  let one d = Option.bind (List.assoc_opt d.func.name found) (fun s -> Option.map (fun cases -> d.func.name, { s with cases }) (all s.cases)) in
  List.filter_map one group

(* The [structure] of each function of a group, if they all have one. *)
let structured (group : definition list) =
  let candidate (d : definition) =
    match d.body with
    | Compute e when d.func.recursive ->
      let place other = List.find_index (fun p -> slot p = Some other) d.func.params in
      Option.bind (opened e) (fun (slot, arms) ->
        let case (tag, slots, body) = [ { slot = Some slot; made = Some (tag, List.map part slots) } ], body in
        Option.map (fun place -> { places = [ place ]; cases = List.map case arms }) (place slot))
    | _ -> None in
  let found = List.filter_map (fun d -> Option.map (fun s -> d.func.name, s) (candidate d)) group in
  match settled group found, group with
  | [], [ { func = { recursive = true; params; _ } as func; body = Compute e; _ } as d ] ->
    (* The match can come later, as after a test, or it takes two arguments together. *)
    let places = List.filter (fun i -> slot (List.nth params i) <> None) (List.init (List.length params) Fun.id) in
    let pairs = List.concat_map (fun i -> List.filter_map (fun j -> if i = j then None else Some [ i; j ]) places) places in
    let way places = settled group [ func.name, { places; cases = [ List.map (fun i -> part (slot (List.nth params i))) places, e ] } ] in
    let divided (_, s) = List.for_all (fun i -> List.exists (fun (shapes, _) -> (List.nth shapes i).made <> None) s.cases) (List.mapi (fun i _ -> i) s.places) in
    let found = List.find_opt divided (List.concat_map way (List.map (fun i -> [ i ]) places @ pairs)) in
    [ { d with structure = Option.map snd found } ]
  | settled, _ when List.compare_lengths settled group = 0 -> List.map (fun d -> { d with structure = List.assoc_opt d.func.name settled }) group
  | _ -> group

(* Consecutive definitions that need each other. *)
let rec groups = function
  | [] -> []
  | d :: _ as all ->
    let mine, rest = List.partition (fun (other : definition) -> List.mem other.func.name d.group) all in
    mine :: groups rest
