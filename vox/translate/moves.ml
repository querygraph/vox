(* Laws that help with a count of a list, so that no author has to write them:

   [f (a @ x :: b) = f (x :: a @ b)], [f (a @ []) = f a] and [f (a @ b) = f (b @ a)].

   They say that an element counts the same wherever it is. With them, induction proves the last
   one, [f (turn l) = f l], for example for [length] and [List.rev]. They aren't true for every function, so each one has to
   have a proof before a property can use it. [List.rev_append], or an author's own function that
   puts two lists together, can take the place of [@]. And [f] can be a count of what [List.map],
   [List.filter] or a function like them makes of the list. *)
open Program

let list_of = function Data ("list", [ item ]) -> Some item | _ -> None

(* The argument that [g] takes apart, if it makes one list from two. *)
let joins (g : func) =
  match g.inputs with
  | [ a; b ] when g.recursive && a = b && g.output = a && list_of a <> None ->
    Option.map (fun (w : Joins.walk) -> w.subject) (Joins.walk g)
  | _ -> None

(* Something that is computed from one list and [others]. *)
type measure = { names : string list; arity : int; others : ty list; list : ty; result : ty; apply : expr list -> expr -> expr }

(* A function that carries a count along, as in [go (n + 1) rest], can start with any number. As a
   measure it starts with zero. [at start] is what it returns otherwise. *)
type carrying = { zero : measure; at : expr -> measure }

(* The places of a list among the arguments of [f]. *)
let lists (f : func) =
  if not f.recursive then []
  else List.filter_map Fun.id (List.mapi (fun i ty -> if list_of ty = None then None else Some (i, ty)) f.inputs)

(* What [f] returns for the list at [place], if [fixed] has some of its other arguments. *)
let measure ?(fixed = []) (f : func) (place, list) =
  let free = List.filter (fun i -> i <> place && not (List.mem_assoc i fixed)) (List.mapi (fun i _ -> i) f.inputs) in
  let apply others (l : expr) =
    let known = ((place, l) :: fixed) @ List.combine free others in
    { term = Call (f.name, List.mapi (fun i _ -> List.assoc i known) f.inputs); ty = f.output; span = l.span } in
  let name = String.concat "_" (f.name :: (if place = 0 then [] else [ string_of_int place ]) @ List.map (fun (i, _) -> "from" ^ string_of_int i) fixed) in
  { names = [ name ]; arity = f.arity; others = List.map (List.nth f.inputs) free; list; result = f.output; apply }

let measures f = if rule Requires f = None then List.map (measure f) (lists f) else []

let carrying (f : func) list =
  let carried i ty =
    if ty <> int then None
    else
      let at start = measure ~fixed:[ i, start ] f list in
      Some { zero = at { term = Integer Z.zero; ty = int; span = f.span }; at } in
  List.filter_map Fun.id (List.mapi carried f.inputs)

(* [m] for lists of this type, if it can take them. *)
let at list m =
  if m.list = list then Some m
  else
    Option.map (fun types -> { m with arity = 0; others = List.map (Instance.apply types) m.others; list; result = Instance.apply types m.result })
      (Instance.matching ~arity:m.arity [ m.list ] [ list ])

(* [count] of what [made] returns. *)
let after made count =
  let several = List.length count.others in
  let split others = List.filteri (fun i _ -> i < several) others, List.filteri (fun i _ -> i >= several) others in
  { names = count.names @ made.names; arity = made.arity; others = count.others @ made.others; list = made.list; result = count.result;
    apply = (fun others l -> let first, second = split others in count.apply first (made.apply second l)) }

(* A law next to [p]. [sides] has two results that are equal, given the other arguments of [m] and
   variables of the types in [more]. *)
let equal ?(given = fun _ _ -> None) (p : func) m suffix more sides =
  let span = p.span and first = List.length m.others in
  let inputs = m.others @ more in
  let variable i ty = { term = Var i; ty; span } in
  let others = List.mapi variable m.others and own = List.mapi (fun i ty -> variable (first + i) ty) more in
  let left, right = sides others own in
  let param i ty = { shape = Bind { slot = i; name = Printf.sprintf "x%d" i }; pattern_type = ty; pattern_span = span } in
  let body = { term = Primitive { name = "="; family = Some "int"; args = [ left; right ]; wraps = false }; ty = bool; span } in
  let body = match given others own with
    | None -> body
    | Some test -> { body with term = If (test, body, { body with term = Make ({ family = "bool"; tag = "true" }, []) }) } in
  let name = String.concat "_" (m.names @ suffix) in
  { p with name; uid = name; recursive = false; arity = m.arity; inputs; output = bool; params = List.mapi param inputs;
    body = Expression body; labels = None; optional = List.map (fun _ -> None) inputs; check = Some (None, span); law = None;
    rules = []; public = false; inside = Some p.name; generic = None; reach = Private; gate = None; sites = [] }

(* The same if [sides] has two lists that count the same. *)
let law p m suffix more sides =
  equal p m suffix more (fun others variables -> let left, right = sides variables in m.apply others left, m.apply others right)

(* [g] puts [a] and [b] together. *)
let join (g, subject) (a : expr) b = { a with term = Call (g.name, if subject = 0 then [ a; b ] else [ b; a ]) }

(* The measure of two lists together is the sum. *)
let about_sum p m ((g : func), _ as joined) =
  equal p m [ g.name; "sum" ] [ m.list; m.list ] (fun others -> function
    | [ a; b ] ->
      let measure = m.apply others in
      let whole = measure (join joined a b) in
      whole, Counts.total ~slot:(List.length m.others + 2) whole (measure a) (measure b)
    | _ -> assert false)

(* [go n l] is [n + go 0 l], if [go] can start with [n]. *)
let about_start (f : func) p { zero; at } =
  let given others = function
    | [ n; l ] ->
      let whole = (at n).apply others l in
      Option.map (fun r -> { whole with term = (match whole.term with Call (_, args) -> Call (r.predicate, args) | term -> term); ty = bool }) (rule Requires f)
    | _ -> None in
  equal ~given p zero [ "start" ] [ int; zero.list ] (fun others -> function
    | [ n; l ] ->
      let whole = (at n).apply others l in
      whole, Counts.total ~slot:(List.length others + 2) whole n (zero.apply others l)
    | _ -> assert false)

(* Two functions that count the same. *)
let about_same p first second =
  equal p second (first.names @ [ "too" ]) [ second.list ] (fun others -> function
    | [ l ] -> second.apply others l, first.apply others l
    | _ -> assert false)

(* The order of the elements doesn't matter to [m], also when [g] puts two lists together. *)
let about_join p m ((g : func), _ as joined) =
  let list = m.list and item = Option.get (list_of m.list) in
  let make term = { term; ty = list; span = p.span } in
  let nil = make (Make ({ family = "list"; tag = "[]" }, [])) in
  let cons x rest = make (Make ({ family = "list"; tag = "::" }, [ x; rest ])) in
  let join = join joined in
  let law suffix = law p m [ g.name; suffix ] in
  [ law "moved" [ list; item; list ] (function [ a; x; b ] -> join a (cons x b), cons x (join a b) | _ -> assert false);
    law "empty" [ list ] (function [ a ] -> join a nil, a | _ -> assert false);
    law "swapped" [ list; list ] (function [ a; b ] -> join a b, join b a | _ -> assert false) ]

(* It doesn't matter to [m] which of two functions puts the lists together. *)
let alike p m ((g : func), _ as first) ((h : func), _ as second) =
  law p m [ g.name; h.name; "alike" ] [ m.list; m.list ]
    (function [ a; b ] -> join second a b, join first a b | _ -> assert false)

(* What [turn] makes of a list counts the same for [m]. *)
let about_turn p m turn =
  law p m (turn.names @ [ "same" ]) (turn.others @ [ m.list ]) (fun variables ->
    let others, last = List.filteri (fun i _ -> i < List.length turn.others) variables, List.nth variables (List.length turn.others) in
    turn.apply others last, last)

(* The program with these laws, each in front of the first property that may need it. [holds] tells
   whether one has a proof that may use the [known] ones. *)
let add ~holds declarations =
  let all = functions declarations in
  let kept = ref [] and seen = ref [] in
  let with_ laws =
    let place = function
      | Function_def p as d -> List.filter_map (fun (law : func) -> if law.inside = Some p.name then Some (Function_def law) else None) laws @ [ d ]
      | d -> [ d ] in
    List.concat_map place declarations in
  let learn (law : func) =
    match List.assoc_opt law.name !seen with
    | Some answer -> answer
    | None ->
      let known = List.rev_map (fun (f : func) -> f.name) !kept in
      let answer = holds ~known (with_ (List.rev (law :: !kept))) law.name in
      seen := (law.name, answer) :: !seen;
      if answer then kept := law :: !kept;
      answer in
  let study (p : func) =
    let used = Samples.reach all [ p.name ] in
    let count (f : func) list =
      match List.find_opt (fun c -> learn (about_start f p c)) (carrying f list) with
      | Some { zero; _ } -> Some zero
      | None when rule Requires f = None -> Some (measure f list)
      | None -> None in
    let counts = List.concat_map (fun (f : func) -> if f.output = int then List.filter_map (count f) (lists f) else []) used in
    (* One of those that agree is enough. *)
    let add counts m =
      let agrees other = m.arity = other.arity && m.list = other.list && m.others = other.others && learn (about_same p other m) in
      if List.exists agrees counts then counts else counts @ [ m ] in
    let counts = List.fold_left add [] counts in
    let makes = List.concat_map measures (List.filter (fun (f : func) -> list_of f.output <> None && joins f = None) used) in
    let same_arity arity m = if arity = m.arity && arity <= 1 then Some m else None in
    let joined m (g : func) =
      match joins g, Option.bind (at g.output m) (same_arity g.arity) with
      | Some subject, Some m when learn (about_sum p m (g, subject)) -> None
      | Some subject, Some m when List.for_all learn (about_join p m (g, subject)) -> Some (m, (g, subject))
      | _ -> None in
    let changes m turn =
      match if turn.list = turn.result then Option.bind (at turn.list m) (same_arity turn.arity) else None with
      | Some m -> not (learn (about_turn p m turn))
      | None -> true in
    (* Only a list with other elements, or more or fewer of them, needs laws of its own. *)
    let one m =
      (match List.filter_map (joined m) used with
       | (m, first) :: rest -> List.iter (fun (_, other) -> ignore (learn (alike p m first other))) rest
       | [] -> ());
      List.filter (changes m) makes in
    let two m = List.iter (fun turn -> Option.iter (fun m -> ignore (one (after turn m))) (at turn.result m)) (one m) in
    List.iter two counts in
  List.iter (fun (p : func) -> if p.check <> None then study p) all;
  if !kept = [] then None else Some (with_ (List.rev !kept))
