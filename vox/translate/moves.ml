(* Laws that help with a count of a list, or with its largest or smallest number, so that no author
   has to write them:

   [f (a @ x :: b) = f (x :: a @ b)], [f (a @ []) = f a] and [f (a @ b) = f (b @ a)].

   They say that an element counts the same wherever it is. With them, induction proves the last
   one, [f (turn l) = f l], for example for [length] and [List.rev]. They aren't true for every function, so each one has to
   have a proof before a property can use it. [List.rev_append], or an author's own function that
   puts two lists together, can take the place of [@]. And [f] can be a count of what [List.map],
   [List.filter] or a function like them makes of the list.

   A property that has no proof yet can also need laws about a test, such as [List.for_all f]:

   [f (a @ b) = (f a && f b)], or [||] for one like [List.mem x], and [f (g l)] if [f l], for a [g] like
   [List.filter]. All that [g] keeps by the test [f] passes it: [f (g l)].

   For a [g] that puts one element somewhere in a list, as an insertion sort does, each kind can need
   [f (g x l) = f (x :: l)]. A test of the order needs [f (g x l) = f l] instead.

   Two sorted lists are equal if [g x (g y l) = g y (g x l)], and then a sort that uses [g] doesn't
   depend on the order of the elements, so the first three laws hold for it as well.

   Whether [upto low high] is in order depends on how it starts: [match upto low high with x :: _ -> x = low | [] -> true].

   A search such as [List.find_opt f] finds something exactly if a test such as [List.exists f] succeeds. So
   [if List.exists f l then List.find f l else ...] raises no exception.

   A property of [go l true] may only follow by induction from the same one for any flag. *)
open Program

let list_of = function Data ("list", [ item ]) -> Some item | _ -> None

(* The argument that [g] takes apart, if it makes one list from two. *)
let joins (g : func) =
  match g.inputs with
  | [ a; b ] when g.recursive && a = b && g.output = a && list_of a <> None ->
    Option.map (fun (w : Joins.walk) -> w.subject) (Joins.walk g)
  | _ -> None

(* The argument that [g] takes apart, if it puts one element into a list. *)
let inserts (g : func) =
  match g.inputs, list_of g.output with
  | [ a; b ], Some item when g.recursive && rule Requires g = None && ((a = item && b = g.output) || (a = g.output && b = item)) ->
    Option.bind (Joins.walk g) (fun (w : Joins.walk) -> if List.nth g.inputs w.subject = g.output then Some w.subject else None)
  | _ -> None

(* Something that is computed from one list and [others]. *)
type measure = { names : string list; arity : int; others : ty list; list : ty; result : ty; apply : expr list -> expr -> expr }

(* What a measure makes of two lists together: a sum for a count, or one of the two results. A test
   needs both or one of them. *)
type combine = Sum | Larger | Smaller | Both | Either

let combine kind ~slot (whole : expr) a b =
  match kind with
  | Sum -> Counts.total ~slot whole a b
  | Both | Either -> { whole with term = Primitive { name = (if kind = Both then "&&" else "||"); family = None; args = [ a; b ]; wraps = false } }
  | Larger | Smaller ->
    let make ty term = { whole with term; ty } in
    let name slot value body =
      make int (Let ({ shape = Bind { slot; name = "one" }; pattern_type = int; pattern_span = whole.span }, value, body)) in
    let first = make int (Var slot) and second = make int (Var (slot + 1)) in
    let test = make bool (Primitive { name = (if kind = Larger then "<=" else ">="); family = Some "int"; args = [ first; second ]; wraps = false }) in
    name slot a (name (slot + 1) b (make int (If (test, second, first))))

let suffix = function Sum -> "sum" | Larger -> "larger" | Smaller -> "smaller" | Both -> "both" | Either -> "either"

(* A function that carries something along, as in [go (n + 1) rest], can start with any number. As a
   measure it starts with [start], as the program does. [at start] is what it returns otherwise. *)
type carrying = { kind : combine; start : expr; from : measure; at : expr -> measure }

(* Can [f] choose between two numbers? *)
let chooses functions (f : func) =
  let compares (e : expr) = match e.term with
    | If ({ term = Primitive { name = "<" | "<=" | ">" | ">="; family = Some "int"; _ }; _ }, _, _) -> true
    | _ -> false in
  let used = Samples.reach functions [ f.name ] in
  List.exists (fun g -> List.exists compares (expressions g)) used

let kinds functions f = Sum :: if chooses functions f then [ Larger; Smaller ] else []

(* The places of a list among the arguments of [f]. *)
let lists (f : func) =
  if not f.recursive then []
  else List.filter_map Fun.id (List.mapi (fun i ty -> if list_of ty = None then None else Some (i, ty)) f.inputs)

(* What [f] returns for the list at [place], if [fixed] has some of its other arguments. *)
let measure ?(fixed = []) (f : func) (place, list) =
  let free = List.filter (fun i -> i <> place && not (List.mem_assoc i fixed)) (List.mapi (fun i _ -> i) f.inputs) in
  let apply others (l : expr) =
    let known = ((place, l) :: fixed) @ List.combine free others in
    let args = List.mapi (fun i _ -> List.assoc i known) f.inputs in
    (* The list can be one of integers where [f] takes any. *)
    let types = Instance.matching ~arity:f.arity f.inputs (List.map (fun (a : expr) -> a.ty) args) in
    let ty = Option.fold ~none:f.output ~some:(fun types -> Instance.apply types f.output) types in
    { term = Call (f.name, args); ty; span = l.span } in
  let name = String.concat "_" (f.name :: (if place = 0 then [] else [ string_of_int place ]) @ List.map (fun (i, _) -> "from" ^ string_of_int i) fixed) in
  { names = [ name ]; arity = f.arity; others = List.map (List.nth f.inputs) free; list; result = f.output; apply }

let measures f = if rule Requires f = None then List.map (measure f) (lists f) else []

let carrying functions (f : func) list =
  let carried i ty =
    if ty <> int then []
    else
      let starts (g : func) (e : expr) =
        match e.term with
        | Call (name, args) when name = f.name && g.name <> f.name && g.check = None ->
          (match List.nth args i with { term = Integer _ | Smallest | Largest; _ } as start -> [ { start with span = f.span } ] | _ -> [])
        | _ -> [] in
      let used = List.concat_map (fun g -> List.concat_map (starts g) (expressions g)) functions in
      let zero = { term = Integer Z.zero; ty = int; span = f.span } in
      let one kind start =
        let at start = measure ~fixed:[ i, start ] f list in
        { kind; start; from = at start; at } in
      let choices = if chooses functions f then List.sort_uniq compare used else [] in
      one Sum zero :: List.concat_map (fun start -> [ one Larger start; one Smaller start ]) choices in
  List.concat (List.mapi carried f.inputs)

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
  let compare_ family = Primitive { name = "="; family = Some family; args = [ left; right ]; wraps = false } in
  let term = match left.ty with
    | Data (("bool" | "int") as family, []) -> compare_ family
    | ty -> Call (Equality.for_type ty, [ left; right ]) in
  let body = { term; ty = bool; span } in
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

(* The measure of two lists together is what [combine] makes of both. *)
let about_both kind p m ((g : func), _ as joined) =
  equal p m [ g.name; suffix kind ] [ m.list; m.list ] (fun others -> function
    | [ a; b ] ->
      let measure = m.apply others in
      let whole = measure (join joined a b) in
      whole, combine kind ~slot:(List.length m.others + 2) whole (measure a) (measure b)
    | _ -> assert false)

(* [go n l] is [n + go 0 l], if [go] can start with [n]. For a largest number it is the larger one of
   [n] and [go start l], if [n] isn't below [start]. *)
let about_start (f : func) p { kind; start; from; at } =
  let given others = function
    | [ n; l ] ->
      let whole = (at n).apply others l in
      let make term = { whole with term; ty = bool } in
      let rule = Option.map (fun r -> make (match whole.term with Call (_, args) -> Call (r.predicate, args) | term -> term)) (rule Requires f) in
      let order name = Some (make (Primitive { name; family = Some "int"; args = [ start; n ]; wraps = false })) in
      (match rule, (match kind with Larger -> order "<=" | Smaller -> order ">=" | Sum | Both | Either -> None) with
       | Some a, Some b -> Some (make (If (a, b, make (Make ({ family = "bool"; tag = "false" }, [])))))
       | a, None -> a
       | None, b -> b)
    | _ -> None in
  equal ~given p from [ "start"; suffix kind ] [ int; from.list ] (fun others -> function
    | [ n; l ] ->
      let whole = (at n).apply others l in
      whole, combine kind ~slot:(List.length others + 2) whole n (from.apply others l)
    | _ -> assert false)

(* The same if the program starts with other numbers, such as the first element. Of two of them, the
   one that isn't better can go. *)
let about_starts kind p { from; at; _ } =
  let given _ = function
    | m :: n :: _ -> Some { m with term = Primitive { name = (if kind = Larger then "<=" else ">="); family = Some "int"; args = [ n; m ]; wraps = false }; ty = bool }
    | _ -> None in
  equal ~given p from [ "starts"; suffix kind ] [ int; int; from.list ] (fun others -> function
    | [ m; n; l ] ->
      let whole = (at m).apply others l in
      whole, combine kind ~slot:(List.length others + 3) whole m ((at n).apply others l)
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

(* What [g] makes counts as the list with the element in front, or as the list [without] it. *)
let about_insert ~without p m ((g : func), subject) =
  law p m [ g.name; (if without then "without" else "inserted") ] [ Option.get (list_of m.list); m.list ] (function
    | [ x; l ] ->
      let list term = { l with term } in
      list (Call (g.name, if subject = 0 then [ l; x ] else [ x; l ])),
      if without then l else list (Make ({ family = "list"; tag = "::" }, [ x; l ]))
    | _ -> assert false)

(* It doesn't matter which of two elements [g] puts into a list first. *)
let about_order (g : func) subject p =
  let insert x (l : expr) = { l with term = Call (g.name, if subject = 0 then [ l; x ] else [ x; l ]) } in
  let nothing = { names = [ g.name ]; arity = g.arity; others = []; list = g.output; result = g.output; apply = (fun _ l -> l) } in
  let item = List.nth g.inputs (1 - subject) in
  equal p nothing [ "order" ] [ item; item; g.output ] (fun _ -> function
    | [ x; y; l ] -> insert x (insert y l), insert y (insert x l)
    | _ -> assert false)

(* It doesn't matter to [m] which of two functions puts the lists together. *)
let alike p m ((g : func), _ as first) ((h : func), _ as second) =
  law p m [ g.name; h.name; "alike" ] [ m.list; m.list ]
    (function [ a; b ] -> join second a b, join first a b | _ -> assert false)

(* What [turn] makes of a list counts the same for [m]. *)
let about_turn p m turn =
  law p m (turn.names @ [ "same" ]) (turn.others @ [ m.list ]) (fun variables ->
    let others, last = List.filteri (fun i _ -> i < List.length turn.others) variables, List.nth variables (List.length turn.others) in
    turn.apply others last, last)

(* What is true of a list is true of what [turn] makes of it. *)
let about_kept p m turn =
  let several = List.length turn.others in
  let sides variables = List.filteri (fun i _ -> i < several) variables, List.nth variables several in
  equal p m (turn.names @ [ "kept" ]) (turn.others @ [ m.list ])
    ~given:(fun others variables -> Some (m.apply others (snd (sides variables))))
    (fun others variables ->
      let mine, l = sides variables in
      let whole = m.apply others (turn.apply mine l) in
      whole, { whole with term = Make ({ family = "bool"; tag = "true" }, []) })

(* What [turn] keeps by a test passes that test. *)
let about_made p m turn =
  equal p m (turn.names @ [ "made" ]) [ m.list ] (fun others -> function
    | [ l ] ->
      let whole = m.apply others (turn.apply others l) in
      whole, { whole with term = Make ({ family = "bool"; tag = "true" }, []) }
    | _ -> assert false)

(* [g] with the types of a call that makes a list of integers. *)
let on_integers (g : func) =
  let typed types = { g with arity = 0; inputs = List.map (Instance.apply types) g.inputs; output = Instance.apply types g.output } in
  Option.map typed (Instance.matching ~arity:g.arity [ g.output ] [ Data ("list", [ int ]) ])

(* What the first element of a list that [g] makes may be compared with. *)
type bound =
  | Number of expr
  | Front of int  (* The first element of the list at this place of the arguments. *)

(* The integers among the arguments of [g], what it puts in front of a list, if that only needs its
   arguments, and the lists among them. *)
let bounds (g : func) =
  let g, _ = Resolve.direct g in
  let slots = List.map (fun p -> Option.get (Resolved.slot p)) g.params in
  let place slot = List.find_index (( = ) slot) slots in
  (* Without their places in the source, two of the same are equal. *)
  let rec plain (e : expr) =
    let e = { e with span = g.span } in
    match e.term with
    | Var slot -> Option.map (fun i -> { e with term = Var i }) (place slot)
    | Integer _ | Smallest | Largest -> Some e
    | Primitive ({ args; _ } as operation) ->
      let args = List.map plain args in
      if List.mem None args then None else Some { e with term = Primitive { operation with args = List.map Option.get args } }
    | _ -> None in
  let front (e : expr) = match e.term with
    | Make ({ family = "list"; tag = "::" }, [ x; _ ]) when x.ty = int -> Option.to_list (plain x)
    | _ -> [] in
  let argument i ty = if ty = int then [ Number { term = Var i; ty; span = g.span } ] else [] in
  let same i ty = if ty = g.output then [ Front i ] else [] in
  let once found e = if List.mem e found then found else found @ [ e ] in
  List.fold_left once [] (List.concat (List.mapi argument g.inputs) @ List.map (fun e -> Number e) (List.concat_map front (expressions g))
    @ List.concat (List.mapi same g.inputs))

(* How the first element of the list that [g] makes compares with one of the [bounds]. *)
let about_first (g : func) (p : func) number bound name =
  let span = p.span and item = Option.get (list_of g.output) and slot = List.length g.inputs in
  let pattern pattern_type shape = { shape; pattern_type; pattern_span = span } in
  let make term = { term; ty = bool; span } in
  let variable slot ty = { term = Var slot; ty; span } in
  let whole = { term = Call (g.name, List.mapi variable g.inputs); ty = g.output; span } in
  let compare_ other = make (Primitive { name; family = Some "int"; args = [ variable slot item; other ]; wraps = false }) in
  let truth b = make (Make ({ family = "bool"; tag = string_of_bool b }, [])) in
  let case shape body = { pattern = pattern g.output shape; guard = None; admitted = None; body } in
  let starts slot = Case { constructor = { family = "list"; tag = "::" }; parts = [ pattern item (Bind { slot; name = "first" }); pattern g.output Any ]; width = None } in
  (* An empty list has no first element, and then the answer is [empty]. *)
  let with_first list slot test ~empty = make (Match (list, [ case (starts slot) test; case Any (truth empty) ])) in
  let test = match bound with
    | Number n -> compare_ n
    | Front place -> with_first (variable place g.output) (slot + 1) (compare_ (variable (slot + 1) item)) ~empty:false in
  let body = with_first whole slot test ~empty:true in
  let word = match name with "=" -> "is" | "<=" -> "below" | _ -> "above" in
  let name = String.concat "_" [ g.name; "first"; word; string_of_int number ] in
  { p with name; uid = name; recursive = false; arity = g.arity; inputs = g.inputs; output = bool;
    params = List.mapi (fun slot ty -> pattern ty (Bind { slot; name = Printf.sprintf "x%d" slot })) g.inputs;
    body = Expression body; labels = None; optional = List.map (fun _ -> None) g.inputs; law = None; rules = [];
    public = false; inside = Some p.name; generic = None; reach = Private; gate = None; sites = [] }

(* Laws about [f], which compares two values of one type, or two strings from a position on. *)
type equality =
  | Itself  (* a = a *)
  | Turned  (* a = b is b = a *)
  | Through  (* If a = b and b = c, then a = c. *)
  | Cells  (* If a and b agree from a position on, then a.[i] = b.[i] for each i from there on. *)
  | Past  (* There is nothing to compare after the end of a string. *)
  | Pieces of piece  (* Two ways to make the same string. *)

and piece =
  | Before  (* "" ^ a = a *)
  | After  (* a ^ "" = a *)
  | Whole  (* All of a string, taken out of it, is that string. *)
  | Front  (* The part of a ^ b that comes from a *)
  | Back  (* The part of a ^ b that comes from b *)
  | Regrouped  (* (a ^ b) ^ c = a ^ (b ^ c) *)
  | Cut  (* The two parts of a string, together again, are that string. *)

(* The two strings that such a law compares, and what has to be true of the [numbers] in it. Those say
   where a part starts and how long it is. A program can compute them in many ways, so the law is
   about any number that is equal. Each piece gets slots of its own from [slot] on. *)
let two_ways piece ~slot xs numbers =
  let like = List.hd xs in
  let next = ref slot in
  let fresh () = let slot = !next in next := slot + Pieces.slots; slot in
  let constant = { like with term = Text "" } and zero = { like with term = Integer Z.zero; ty = int } in
  let join a b = Pieces.join (fresh ()) like a b in
  let part s from size = Pieces.part (fresh ()) like s from size in
  let minus a b = Pieces.primitive like int "-" [ a; b ] in
  let test name a b = Pieces.primitive ~family:"int" like bool name [ a; b ] in
  let length = Pieces.length in
  match piece, xs, numbers with
  | Before, [ a ], [] -> [], join constant a, a
  | After, [ a ], [] -> [], join a constant, a
  | Whole, [ a ], [ size ] -> [ test "=" size (length a) ], part a zero size, a
  | Front, [ a; b ], [ size ] -> [ test "=" size (length a) ], part (join a b) zero size, a
  | Back, [ a; b ], [ from; size ] ->
    (* The model has strings that are too long for their sum. *)
    let fits = test "<=" (length a) (minus { zero with term = Largest } (length b)) in
    [ fits; test "=" from (length a); test "=" size (length b) ], part (join a b) from size, b
  | Regrouped, [ a; b; c ], [] -> [], join (join a b) c, join a (join b c)
  | Cut, [ a ], [ place; size ] ->
    [ test "<=" zero place; test "<=" place (length a); test "=" size (minus (length a) place) ], join (part a zero place) (part a place size), a
  | _ -> invalid_arg "Moves.two_ways"

(* How many strings and numbers it is about. *)
let sizes = function
  | Before | After -> 1, 0
  | Whole -> 1, 1
  | Front -> 2, 1
  | Back -> 2, 2
  | Regrouped -> 3, 0
  | Cut -> 1, 2

let word = function
  | Before -> "in_front" | After -> "behind" | Whole -> "whole" | Front -> "front" | Back -> "back" | Regrouped -> "regrouped" | Cut -> "cut"

let about_equality kind (f : func) p =
  let ty = List.hd f.inputs and position = List.tl (List.tl f.inputs) in
  let nothing = { names = [ f.name ]; arity = f.arity; others = []; list = ty; result = bool; apply = (fun _ e -> e) } in
  let term like ty term = { like with term; ty } in
  let truth (like : expr) = term like bool (Make ({ family = "bool"; tag = "true" }, [])) in
  let test (like : expr) family name args = term like bool (Primitive { name; family; args; wraps = false }) in
  let call name (x : expr) y more = term x bool (Call (name, x :: y :: more)) in
  (* The scan says nothing about bytes after the end of the shorter string. *)
  let length (s : expr) = term s int (Primitive { name = "Iarray.length"; family = None; args = [ s ]; wraps = false }) in
  let same_length x y = if f.name = Equality.bytes then [ test x (Some "int") "=" [ length x; length y ] ] else [] in
  let accepted (e : expr) = match e.term, rule Requires f with
    | Call (name, args), Some r when name = f.name -> [ { e with term = Call (r.predicate, args) } ]
    | _ -> [] in
  (* [sides] are equal for so many values and a position, if the tests that are [given] succeed. The
     sides may only make sense after those that come [first]. *)
  let law suffix values ?(extra = []) ?(first = fun _ _ -> []) ?(given = fun _ _ -> []) sides =
    let split own = List.filteri (fun i _ -> i < values) own, List.filteri (fun i _ -> i >= values) own in
    let given _ own =
      let xs, more = split own in
      let tests = given xs more and left, right = sides xs more in
      match first xs more @ List.concat_map accepted (tests @ [ left; right ]) @ tests with
      | [] -> None
      | one :: rest -> Some (List.fold_left (fun a b -> test one None "&&" [ a; b ]) one rest) in
    equal ~given p nothing [ suffix ] (List.init values (fun _ -> ty) @ position @ extra) (fun _ own -> let xs, more = split own in sides xs more) in
  let same a b xs more = call f.name (List.nth xs a) (List.nth xs b) more in
  let always a b xs more = let whole = same a b xs more in whole, truth whole in
  match kind with
  | Itself -> law "itself" 1 (always 0 0)
  | Turned -> law "turned" 2 (fun xs more -> same 0 1 xs more, same 1 0 xs more)
  | Through ->
    let given xs more = same_length (List.nth xs 0) (List.nth xs 1) @ [ same 0 1 xs more; same 1 2 xs more ] in
    law "through" 3 ~given (always 0 2)
  | Cells ->
    let start more = [ List.hd more ] and place more = List.nth more 1 in
    let below a b = test a (Some "int") "<" [ a; b ] and upto a b = test a (Some "int") "<=" [ a; b ] in
    let given xs more =
      [ upto (List.hd more) (place more); below (place more) (length (List.nth xs 0)); below (place more) (length (List.nth xs 1));
        same 0 1 xs (start more) ] in
    let cell s i = term s char (Primitive { name = "Iarray.get"; family = None; args = [ s; i ]; wraps = false }) in
    let sides xs more =
      let equal = test (List.hd xs) (Some "int") "=" [ cell (List.nth xs 0) (place more); cell (List.nth xs 1) (place more) ] in
      equal, truth equal in
    law "cells" 2 ~extra:[ int ] ~given sides
  | Pieces piece ->
    let values, numbers = sizes piece in
    let ways xs more = two_ways piece ~slot:(values + 1 + numbers) xs (List.tl more) in
    let first xs more = let needed, _, _ = ways xs more in needed in
    law (word piece) values ~extra:(List.init numbers (fun _ -> int)) ~first (fun xs more ->
      let _, left, right = ways xs more in
      let whole = call f.name left right [ List.hd more ] in
      whole, truth whole)
  | Past ->
    let given xs more = [ test (List.hd xs) (Some "int") "<=" [ length (List.hd xs); List.hd more ] ] in
    law "past" 2 ~given (always 0 1)

(* A test that goes through a string by position, as [Loops_apart] writes a search. It takes other
   values, then the string and then the position. The answer is the place of the string. *)
let walks (f : func) =
  match List.rev f.inputs with
  | position :: _ when f.recursive && f.arity = 0 && f.output = bool && position = int ->
    (match List.filter (fun i -> List.nth f.inputs i = string) (List.init (List.length f.inputs) Fun.id) with
     | [ subject ] -> Some subject
     | _ -> None)
  | _ -> None

(* What such a test says about [a ^ b]. *)
type walk =
  | Beyond  (* Behind the end of a, it goes through b. *)
  | Border  (* At the end of a, it starts with b. *)
  | Across of combine  (* Before that, it is the answer for the rest of a and for b together. *)

let about_walk kind (f : func) subject p =
  let last = List.length f.inputs - 1 in
  let others = List.filteri (fun i _ -> i < last && i <> subject) f.inputs in
  let nothing = { names = [ f.name ]; arity = 0; others; list = string; result = bool; apply = (fun _ e -> e) } in
  let suffix, numbers = match kind with
    | Beyond -> "beyond", 2
    | Border -> "border", 1
    | Across c -> "across_" ^ suffix c, 1 in
  let more = [ string; string ] @ List.init numbers (fun _ -> int) in
  let split = function a :: b :: numbers -> a, b, numbers | _ -> assert false in
  let zero (like : expr) = { like with term = Integer Z.zero; ty = int } in
  let sides others own =
    let a, b, numbers = split own in
    let call (s : expr) position =
      let before, after = List.filteri (fun i _ -> i < subject) others, List.filteri (fun i _ -> i >= subject) others in
      { s with term = Call (f.name, before @ [ s ] @ after @ [ position ]); ty = bool } in
    let whole = call (Pieces.join (List.length others + List.length more) a a b) in
    match kind, numbers with
    | Beyond, [ i; place ] -> whole place, call b i
    | Border, [ place ] -> whole place, call b (zero a)
    | Across c, [ i ] -> let left = whole i in left, combine c ~slot:0 left (call a i) (call b (zero a))
    | _ -> assert false in
  let given others own =
    let a, b, numbers = split own in
    let test name x y = Pieces.primitive ~family:"int" a bool name [ x; y ] in
    let minus x y = Pieces.primitive a int "-" [ x; y ] and length = Pieces.length in
    let place i s = [ test "<=" (zero a) i; test "<=" i (length s) ] in
    (* The model has strings that are too long for their sum. *)
    let fits = test "<=" (length a) (minus { (zero a) with term = Largest } (length b)) in
    let tests = match kind, numbers with
      | Beyond, [ i; whole ] -> place i b @ [ test "=" whole (Pieces.primitive a int "+" [ length a; i ]) ]
      | Border, [ whole ] -> [ test "=" whole (length a) ]
      | Across _, [ i ] -> place i a
      | _ -> assert false in
    let accepted (e : expr) = match e.term, rule Requires f with
      | Call (name, args), Some r when name = f.name -> [ { e with term = Call (r.predicate, args) } ]
      | _ -> [] in
    let left, right = sides others own in
    Some (List.fold_left (fun x y -> Pieces.primitive a bool "&&" [ x; y ]) fits (tests @ List.concat_map accepted (within left @ within right))) in
  equal ~given p nothing [ suffix ] more sides

(* The search [g] finds something if a call of [asked] with the same arguments returns true, and only then. Without it,
   [g] always finds something if the tests that are [given] succeed. *)
let about_found ?(given = fun _ -> []) ?asked (g : func) p names =
  let make (like : expr) ty term = { like with term; ty } in
  let given _ own =
    let rules f = match rule Requires f with Some r -> [ make (List.hd own) bool (Call (r.predicate, own)) ] | None -> [] in
    let both a b = make a bool (Primitive { name = "&&"; family = None; args = [ a; b ]; wraps = false }) in
    match rules g @ Option.fold ~none:[] ~some:rules asked @ given own with
    | [] -> None
    | first :: rest -> Some (List.fold_left both first rest) in
  let nothing = { names; arity = g.arity; others = []; list = g.output; result = bool; apply = (fun _ e -> e) } in
  let sides _ own =
    let first = List.hd own in
    let truth b = make first bool (Make ({ family = "bool"; tag = string_of_bool b }, [])) in
    let pattern shape = { shape; pattern_type = g.output; pattern_span = first.span } in
    let case shape body = { pattern = pattern shape; guard = None; admitted = None; body } in
    let none = Case { constructor = { family = "option"; tag = "None" }; parts = []; width = None } in
    let found = make first bool (Match (make first g.output (Call (g.name, own)), [ case none (truth false); case Any (truth true) ])) in
    match asked with Some h -> make first bool (Call (h.name, own)), found | None -> found, truth true in
  equal ~given p nothing [ "found" ] g.inputs sides

(* [h] tells whether the search [g] finds something. One of them can be for any type and the other for
   a certain one. Then the law is about that type. *)
let about_search (h : func) (g : func) p =
  let law g = Some (about_found g p [ h.name; g.name ] ~asked:h) in
  match g.output with
  | Data ("option", _) when h.output = bool ->
    if h.inputs = g.inputs && h.arity = g.arity then law g
    else if g.arity = 0 then Option.bind (Instance.arguments h g.inputs bool) (fun _ -> law g)
    else if h.arity = 0 then
      Option.bind (Instance.matching ~arity:g.arity g.inputs h.inputs) (fun types ->
        law { g with arity = 0; inputs = h.inputs; output = Instance.apply types g.output })
    else None
  | _ -> None

(* Every position of a list has an element. [h] counts them. *)
let about_place (h : func) (g : func) p =
  match g.inputs, h.inputs with
  | [ n; list ], [ other ] when Shared.is_length h && h.output = int && rule Requires h = None && n = int
                                && from_list g && own_name g = "nth_opt" && (list = other || h.arity > 0) ->
    let given = function
      | [ n; l ] ->
        let test name args = { n with ty = bool; term = Primitive { name; family = Some "int"; args; wraps = false } } in
        let zero = { n with term = Integer Z.zero } and length = { n with term = Call (h.name, [ l ]) } in
        [ test "<=" [ zero; n ]; test "<" [ n; length ] ]
      | _ -> [] in
    Some (about_found g p [ h.name; g.name ] ~given)
  | _ -> None

(* A function that only calls another one, with its own arguments and constants, stands for that call.
   So does each function of a group, which starts the loop of all of them with its own number. *)
let started functions (e : expr) =
  match e.term with
  (* Two equal strings also have the same length, but the law is about their bytes. *)
  | Call (name, args) when name = Equality.for_type string ->
    { e with term = Call (Equality.bytes, args @ [ { e with term = Integer Z.zero; ty = int } ]) }
  | Call (name, args) ->
    (match List.find_opt (fun (g : func) -> g.name = name && not g.recursive) functions with
     | Some ({ body = Expression { term = Call (loop, given); _ }; _ } as g) ->
       let slots = List.map Resolved.slot g.params in
       let value (given : expr) = match given.term with
         | Var slot -> List.assoc_opt (Some slot) (List.combine slots args)
         | Integer _ | Make (_, []) -> Some given
         | _ -> None in
       let given = List.map value given in
       if List.mem None given then e else { e with term = Call (loop, List.map Option.get given) }
     | _ -> e)
  | _ -> e

(* The body of [g] for these arguments, with variables from [first] on. *)
let written ~first (g : func) args (e : expr) =
  let variable b = { b with slot = first + b.slot } in
  let g, body = Resolve.direct (Rename.func { Rename.nothing with variable } g) in
  { e with term = (List.fold_right2 (fun param value body -> { body with term = Let (param, value, body) }) g.params args body).term }

(* What [p] promises about its result, as a property of its arguments. *)
let as_property functions (p : func) =
  match p.check, rule Ensures p with
  | Some _, _ -> Some p
  | None, Some { predicate; types = None; _ } when not p.recursive && traversal p = None ->
    let p, result = Resolve.direct p in
    let own = List.map (fun param -> Option.map (fun slot -> { term = Var slot; ty = param.pattern_type; span = p.span }) (Resolved.slot param)) p.params in
    (match List.find_opt (fun (g : func) -> g.name = predicate) functions with
     | Some g when (not g.recursive) && traversal g = None && not (List.mem None own) ->
       let body = written ~first:(unused_slot p) g (List.map Option.get own @ [ result ]) { result with ty = bool } in
       Some { p with output = bool; body = Expression body; check = Some (None, p.span); rules = List.filter (fun (kind, _) -> kind = Requires) p.rules }
     | _ -> None)
  | _ -> None

(* The laws that say the same as [p] for any value in place of a constant that a recursive function
   starts with, if it accepts that value. The property can mention the constant itself too, as in
   [i < 0 || ... || walk s 0], so another law has the value there as well. *)
let about_any functions (p : func) =
  let p, _ = Resolve.direct p in
  let recursive name = List.exists (fun (f : func) -> f.name = name && f.recursive) functions in
  let constant (e : expr) = match e.term with Integer _ | Make (_, []) -> true | _ -> false in
  let begins (e : expr) = match e.term with Call (name, args) -> recursive name && List.exists constant args | _ -> false in
  (* A helper that starts one is opened. *)
  let helper name =
    let opens (g : func) = g.name = name && (not g.recursive) && g.arity = 0 && g.rules = [] && g.gate = None && List.exists begins (expressions g) in
    List.find_opt opens functions in
  let first = ref (unused_slot p) in
  let rec go e =
    let e = started functions (map_children go e) in
    match e.term with
    | Call (name, args) when not (begins e) ->
      (match helper name with
       | Some g -> let e = written ~first:!first g args e in first := !first + unused_slot g + List.length args; e
       | None -> e)
    | _ -> e in
  let p = { p with body = map_body go p.body } in
  let starts (e : expr) = match e.term with
    | Call (name, args) when recursive name ->
      List.concat (List.mapi (fun i (arg : expr) -> if constant arg then [ name, i, arg.term, arg.ty ] else []) args)
    | _ -> [] in
  let slot = unused_slot p in
  let own = Some slot :: List.map Resolved.slot p.params in
  let known (e : expr) = match e.term with Var slot -> List.mem (Some slot) own | _ -> constant e in
  (* What the property itself requires comes first. *)
  let assumed = match rule Requires p, p.body with
    | Some r, Expression body ->
      let arg param = { body with term = Var (Option.value (Resolved.slot param) ~default:(-1)); ty = param.pattern_type } in
      [ { body with term = Call (r.predicate, List.map arg p.params); ty = bool } ]
    | _ -> [] in
  let law ~everywhere (name, i, term, ty) =
    let requirement = Option.bind (List.find_opt (fun (f : func) -> f.name = name) functions) (rule Requires) in
    let given (test : expr) (e : expr) = { e with term = If (test, e, { e with term = Make ({ family = "bool"; tag = "true" }, []) }) } in
    (* The law is only about arguments that the function accepts. Those of [p] are tested first, and others at the call. *)
    let rec replace (e : expr) =
      let e = map_children replace e in
      match e.term with
      | Call (other, args) when other = name ->
        let args = List.mapi (fun j (arg : expr) -> if j = i && arg.term = term then { arg with term = Var slot } else arg) args in
        let e = { e with term = Call (name, args) } in
        (match requirement with
         | Some r when e.ty = bool && not (List.for_all known args) -> given { e with term = Call (r.predicate, args) } e
         | _ -> e)
      | _ when everywhere && e.term = term && e.ty = ty -> { e with term = Var slot }
      | _ -> e in
    let body = map_body replace p.body in
    let premise (e : expr) = match requirement, e.term with
      | Some r, Call (other, args) when other = name && List.for_all known args -> [ { e with term = Call (r.predicate, args); ty = bool } ]
      | _ -> [] in
    let premises = List.sort_uniq compare (List.concat_map premise (expressions { p with body })) in
    let body = map_body (List.fold_right given (assumed @ premises)) body in
    let name = String.concat "_" [ p.name; name; (if everywhere then "every" else "any"); string_of_int i ] in
    { p with name; uid = name; inputs = p.inputs @ [ ty ]; body; labels = None;
      params = p.params @ [ { shape = Bind { slot; name = "any" }; pattern_type = ty; pattern_span = p.span } ];
      optional = List.map (fun _ -> None) (ty :: p.inputs); law = None; rules = []; public = false; inside = Some p.name;
      generic = None; reach = Private; gate = None; sites = [] } in
  let place (name, i, _, _) = name, i in
  let once found start = if List.exists (fun other -> place other = place start) found then found else found @ [ start ] in
  let plain = function Some { universal = false; types = None; _ } -> not (List.exists (fun param -> Resolved.slot param = None) p.params) | r -> r = None in
  if not (plain (rule Requires p)) then [] else
  let starts = List.fold_left once [] (List.concat_map starts (expressions p)) in
  let mentioned (name, _, term, _) =
    let inside_calls = List.concat_map (fun (e : expr) -> match e.term with Call (other, args) when other = name -> args | _ -> []) (expressions p) in
    let count all = List.length (List.filter (fun (e : expr) -> e.term = term) all) in
    count (expressions p) > count inside_calls in
  List.map (law ~everywhere:false) starts @ List.map (law ~everywhere:true) (List.filter mentioned starts)

(* The first property or promise that has no proof in a program, other than those to [skip]. The
   author of a module may have [authored] some proofs, and then the others still matter. *)
type tests = { open_ : skip:string list -> declaration list -> string option; authored : bool }

(* The program with these laws, each in front of the first property that may need it. [holds] tells
   whether one has a proof that may use the [known] ones. *)
let add ?tests ~holds declarations =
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
  let fitting arity (m : measure) = m.arity = arity || m.arity = 0 in
  let insert ~without p m (g : func) =
    match inserts g, at g.output m with
    | Some subject, Some m when fitting g.arity m -> ignore (learn (about_insert ~without p m (g, subject)))
    | _ -> () in
  let study (p : func) =
    let used = Samples.reach all [ p.name ] in
    let count (f : func) list =
      match List.find_opt (fun c -> learn (about_start f p c)) (carrying used f list) with
      | Some { from; kind; _ } -> Some ([ kind ], from)
      | None when rule Requires f = None ->
        let choices = List.filter (fun kind -> kind <> Sum) (kinds used f) in
        let zeros = List.filter (fun c -> c.kind = Sum) (carrying used f list) in
        ignore (List.exists (fun c -> List.exists (fun kind -> learn (about_starts kind p c)) choices) zeros);
        Some (kinds used f, measure f list)
      | None -> None in
    let counts = List.concat_map (fun (f : func) -> if f.output = int then List.filter_map (count f) (lists f) else []) used in
    (* One of those that agree is enough. *)
    let known counts m =
      let agrees (_, other) = m.arity = other.arity && m.list = other.list && m.others = other.others && learn (about_same p other m) in
      List.exists agrees counts in
    let add counts (kinds, m) = if known counts m then counts else counts @ [ kinds, m ] in
    let counts = List.fold_left add [] counts in
    let makes = List.concat_map measures (List.filter (fun (f : func) -> list_of f.output <> None && joins f = None) used) in
    let same_arity arity m = if arity = m.arity && arity <= 1 then Some m else None in
    let joined kinds m (g : func) =
      match joins g, Option.bind (at g.output m) (same_arity g.arity) with
      | Some subject, Some m when List.exists (fun kind -> learn (about_both kind p m (g, subject))) kinds -> None
      | Some subject, Some m when List.for_all learn (about_join p m (g, subject)) -> Some (m, (g, subject))
      | _ -> None in
    let changes m turn =
      match if turn.list = turn.result then Option.bind (at turn.list m) (same_arity turn.arity) else None with
      | Some m -> not (learn (about_turn p m turn))
      | None -> true in
    (* Only a list with other elements, or more or fewer of them, needs laws of its own. *)
    let one kinds m =
      (match List.filter_map (joined kinds m) used with
       | (m, first) :: rest -> List.iter (fun (_, other) -> ignore (learn (alike p m first other))) rest
       | [] -> ());
      List.iter (insert ~without:false p m) used;
      List.filter (changes m) makes in
    let two (kinds, m) = List.iter (fun turn -> Option.iter (fun m ->
      let whole = after turn m in
      if not (known counts whole) then ignore (one kinds whole)) (at turn.result m)) (one kinds m) in
    List.iter two counts in
  (* What a proof of [p] may mention. The laws come in front of [p], so they can't mention it. *)
  let around (p : func) =
    let place name = List.find_index (fun (f : func) -> f.name = name) all in
    List.filter (fun (f : func) -> place f.name < place p.name) (Samples.near ~lemmas:true all p) in
  let questions used = List.concat_map measures (List.filter (fun (f : func) -> f.output = bool) used) in
  (* The laws about tests, for a property or a promise without a proof. *)
  let test (p : func) =
    let used = around p in
    let used_here = p :: used in
    (* Equal values are the same value for AnTT, except for strings, which have more than their bytes there. *)
    let with_strings (f : func) = List.exists (fun (g : func) -> g.name = Equality.bytes) (Samples.reach all [ f.name ]) in
    let kinds (f : func) =
      if f.name = Equality.bytes then [ Itself; Turned; Through; Cells; Past ]
        @ if List.exists Pieces.used used_here then List.map (fun piece -> Pieces piece) [ Before; After; Whole; Front; Back; Regrouped; Cut ] else []
      else if with_strings f then [ Itself; Turned; Through ]
      else [ Itself ] in
    List.iter (fun (f : func) ->
      if f.recursive && Equality.meaning f then List.iter (fun kind -> ignore (learn (about_equality kind f p))) (kinds f)) used;
    let walk (f : func) =
      Option.iter (fun subject ->
        let learn kind = learn (about_walk kind f subject p) in
        if learn Beyond && learn Border then ignore (List.exists learn [ Across Either; Across Both ])) (walks f) in
    if List.exists Pieces.used used_here then List.iter walk used;
    let turns = List.concat_map measures (List.filter (fun (f : func) -> list_of f.output <> None && joins f = None) used) in
    let about m =
      let join (g : func) =
        match joins g, at g.output m with
        | Some subject, Some m when fitting g.arity m -> ignore (List.exists (fun kind -> learn (about_both kind p m (g, subject))) [ Both; Either ])
        | _ -> () in
      let keep turn =
        if turn.list = turn.result then
          match at turn.list m with
          | Some m when fitting turn.arity m ->
            ignore (learn (about_kept p m turn));
            if m.others = turn.others && m.others <> [] then ignore (learn (about_made p m turn))
          | _ -> () in
      List.iter join used;
      List.iter (insert ~without:false p m) used;
      List.iter keep turns in
    List.iter about (questions used) in
  (* How a list starts matters to a test that compares neighbors. *)
  let start (p : func) =
    let used = around p in
    let starts (g : func) =
      let compare_ i bound =
        let names = match bound with Number _ -> [ "="; "<="; ">=" ] | Front _ -> [ "=" ] in
        ignore (List.exists (fun name -> learn (about_first g p i bound name)) names) in
      List.iteri compare_ (bounds g) in
    let makes = List.filter_map (fun (g : func) -> if g.recursive && rule Requires g = None then on_integers g else None) used in
    if List.exists (fun (f : func) -> f.output = bool && lists f <> []) used then List.iter starts makes;
    List.iter (fun m -> List.iter (insert ~without:true p m) used) (questions used) in
  (* A function that sorts gives the same list for the same elements in another order. *)
  let arrange (p : func) =
    let used = around p in
    let compared ty = List.exists (fun (f : func) -> Equality.own f && List.hd f.inputs = ty) used in
    let order (g : func) = match inserts g with
      | Some subject -> compared g.output && learn (about_order g subject p)
      | None -> false in
    let sorts (f : func) = List.exists (fun g -> List.memq g (Samples.reach all [ f.name ])) in
    let ordered = List.filter (fun g -> order g) used in
    let about m =
      let join (g : func) = match joins g with
        | Some subject when g.output = m.list -> ignore (List.for_all learn (about_join p m (g, subject)))
        | _ -> () in
      List.iter join used in
    let sorting (f : func) = f.arity = 0 && list_of f.output <> None && inserts f = None && joins f = None && compared f.output && sorts f ordered in
    List.iter about (List.concat_map measures (List.filter (fun f -> sorting f) used)) in
  (* Whether a search finds something, for a function that would raise an exception otherwise. *)
  let found (p : func) =
    let used = List.filter (fun (f : func) -> f.recursive) (around p) in
    let learn law = Option.iter (fun law -> ignore (learn law)) law in
    List.iter (fun g -> List.iter (fun h -> learn (about_search h g p); learn (about_place h g p)) used) used in
  let any (p : func) = Option.iter (fun q -> ignore (List.exists learn (about_any (around p) q))) (as_property (around p) p) in
  (match tests with
   | None -> List.iter (fun (p : func) -> if p.check <> None then study p) all
   | Some { open_; authored } ->
     (* Help the first one. If nothing does, that is the error to report, and the rest can wait. *)
     let next skip = open_ ~skip (with_ (List.rev !kept)) in
     let promised propose (f : func) = if f.check <> None || rule Ensures f <> None then propose f in
     let rec settle skip =
       Option.iter (fun name -> help skip name (found :: List.map promised [ test; start; arrange; any ]))
     and help skip name = function
       | [] -> if authored then let skip = name :: skip in settle skip (next skip)
       | propose :: rest ->
         let before = List.length !kept in
         List.iter (fun (p : func) -> if p.name = name && p.inside = None then propose p) all;
         let still = if List.length !kept = before then Some name else next skip in
         if still = Some name then help skip name rest else settle skip still in
     settle [] (next []));
  if !kept = [] then None else Some (with_ (List.rev !kept))
