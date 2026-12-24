(* AnTT equations for a function on plain data. Each clause comes from one typed body. *)
open Program
module Slots = Map.Make (Int)
module Names = Set.Make (String)

(* A variable's type, and how to write it. *)
type scope = (ty * string) Slots.t

type context = {
  file : string;
  functions : (string, func) Hashtbl.t;  (* Those defined so far. *)
  operations : string list;  (* The library's functions that this module takes as arguments. *)
  mutable compared : Names.t;  (* Types that need an equality test. *)
}

(* While translating one clause. *)
type clause = {
  context : context;
  block : (string * int list) list;
      (* The functions that are defined together with this one, and the arguments of each that get smaller. *)
  mutable smaller : Slots.key list;
  mutable same : (int * Slots.key) list;  (* The variables for a whole argument that this clause takes apart. *)
  mutable used : Slots.key list;
  mutable blanks : int;
}

let context ~file operations = { file; functions = Hashtbl.create 16; operations; compared = Names.empty }

let error context span message = Issue.unsupported ~file:context.file span "%s" message

let operation = Text.indexed "op"

let blank c =
  c.blanks <- c.blanks + 1;
  Text.indexed "w" c.blanks

(* Alternatives in source order. Independent groups of them aren't multiplied. *)
let rec variants context p =
  match p.shape with
  | Or (a, b) -> variants context a @ variants context b
  | Alias (inner, binder) ->
    List.map (fun q -> { p with shape = Alias (q, binder) }) (variants context inner)
  | Product parts -> List.map (fun parts -> { p with shape = Product parts }) (rows context parts)
  | Case case -> List.map (fun parts -> { p with shape = Case { case with parts } }) (rows context case.parts)
  | Any | Omitted | Bind _ -> [ p ]

and rows context patterns =
  let choices = List.map (fun p -> p, variants context p) patterns in
  match List.filter (fun (_, options) -> List.length options > 1) choices with
  | [] -> [ patterns ]
  | [ (group, options) ] -> List.map (fun q -> List.map (fun p -> if p == group then q else p) patterns) options
  | _ :: (second, _) :: _ ->
    error context second.pattern_span "put independent groups of alternatives in separate matches"

(* Write a pattern and add its variables to the scope. [decreasing] is for the argument that
   gets smaller. Only what is strictly inside it, a [child], is smaller. *)
let rec pattern c ?(decreasing = false) ?(child = false) (scope : scope) p : scope * string =
  match p.shape with
  | Any | Omitted -> scope, blank c
  | Bind { slot; _ } ->
    if Slots.mem slot scope then error c.context p.pattern_span "repeated binding";
    if decreasing && child then c.smaller <- slot :: c.smaller;
    let name = Text.indexed "x" slot in
    Slots.add slot (p.pattern_type, name) scope, name
  | Alias (inner, binder) ->
    let scope, text = pattern c ~decreasing ~child scope inner in
    let scope, _ = pattern c ~decreasing ~child scope binder in
    (* A pattern is also a term, since its blanks have names. *)
    let named scope = function
      | { shape = Bind { slot; _ }; pattern_type; _ } -> Slots.add slot (pattern_type, text) scope
      | _ -> scope in
    named scope binder, text
  | Product parts ->
    let scope, parts = List.fold_left_map (pattern c ~decreasing ~child:true) scope parts in
    scope, Text.product parts
  | Case { constructor; parts; _ } ->
    let scope, parts = List.fold_left_map (pattern c ~decreasing ~child:true) scope parts in
    scope, Spelling.make constructor.tag parts
  | Or _ -> error c.context p.pattern_span "unsupported pattern"

let variable c scope span slot ty =
  match Slots.find_opt slot scope with
  | Some (known, name) when known = ty -> c.used <- slot :: c.used; name
  | _ -> error c.context span "unbound or polymorphic local variable"

let bind name ty value body = Printf.sprintf "(let %s : %s = %s in %s)" name (Spelling.ty ty) value body

let selects p = match p.shape with Or _ | Case _ -> true | _ -> false

let rec expression c scope (e : expr) =
  let fail message = error c.context e.span message in
  match e.term with
  | Var slot -> variable c scope e.span slot e.ty
  | Lambda (({ shape = Bind _ | Any; _ } as p), body) ->
    let scope, name = pattern c scope p in
    Printf.sprintf "(λ %s. %s)" name (expression c scope body)
  | Lambda (p, body) -> closure c scope [ { pattern = p; guard = None; admitted = None; body } ]
  | Cases cases -> closure c scope cases
  | Integer n -> if e.ty = int then Spelling.integer n else fail "expected a signed integer literal"
  | Not -> "not"
  | Function name ->
    if List.mem_assoc name c.block then fail "a recursive function must be called directly on a strict part";
    (match e.ty with
     | Arrow parts ->
       let last = List.length parts - 1 in
       Text.parens "" [ instance c e name (List.filteri (fun i _ -> i < last) parts) (List.nth parts last) ]
     | _ -> fail "call does not match the full type of its function")
  | Record { base; fields; record; width } ->
    let slots = List.init width (Text.indexed "r") in
    let field slot = function None -> slot | Some value -> expression c scope value in
    let answer = Spelling.make record.tag (List.map2 field slots fields) in
    (match base with None -> answer | Some base -> open_record c scope e base record slots answer)
  | Field { base; index; record; width; _ } ->
    let slots = List.init width (Text.indexed "r") in
    open_record c scope e base record slots (List.nth slots index)
  | Let (p, value, body) when List.exists selects (inside p) ->
    expression c scope { e with term = Match (value, [ { pattern = p; guard = None; admitted = None; body } ]) }
  | Let (p, value, body) ->
    let text = expression c scope value in
    let inner, name = pattern c scope p in
    bind name value.ty text (expression c inner body)
  | Match (subject, cases) ->
    (* AnTT has to know the type of a condition here before it reads the answers. *)
    let rec conditional e = match e.term with If _ -> true | Let (_, _, body) -> conditional body | _ -> false in
    let text = expression c scope subject in
    let text =
      if conditional subject then Printf.sprintf "(let chosen₀ : %s = %s in chosen₀)" (Spelling.ty subject.ty) text else text in
    eliminate c scope text cases
  | Apply (slot, args) ->
    let texts = List.map (expression c scope) args in
    let ty = Arrow (List.map (fun (a : expr) -> a.ty) args @ [ e.ty ]) in
    Text.app (variable c scope e.span slot ty) texts
  | Call (name, args) ->
    let texts = List.map (expression c scope) args in
    (match List.assoc_opt name c.block with
     | None -> ()
     | Some positions ->
       let rec check = function
         | [] -> error c.context e.span "recursive call must use a strict part of the matched argument"
         | position :: rest ->
           match List.nth args position with
           | { term = Var slot; _ } when List.mem slot c.smaller -> ()
           | { term = Var slot; _ } when rest <> [] && List.mem (position, slot) c.same -> check rest
           | arg -> error c.context arg.span "recursive call must use a strict part of the matched argument" in
       check positions);
    Text.app (instance c e name (List.map (fun (a : expr) -> a.ty) args) e.ty) texts
  | Make (constructor, args) -> Spelling.make constructor.tag (List.map (expression c scope) args)
  | Pair args -> Text.product (List.map (expression c scope) args)
  | If (a, b, d) -> Text.app "cond" (List.map (expression c scope) [ a; b; d ])
  | Primitive { name; family; args; _ } -> primitive c scope e name family args
  | Import { name; args; _ } ->
    (match List.find_index (( = ) name) c.context.operations with
     | Some i ->
       let args = List.map (expression c scope) args in
       Text.app (operation i) args
     | None -> fail "call has no verified dependency")
  | Text _ | Schedule_call _ | Traverse _ | Raise _ | Smallest | Largest | Assert _ | Unreachable _ | Empty_option -> fail "unsupported operation"

and primitive c scope e name family args =
  let fail message = error c.context e.span message in
  let texts = List.map (expression c scope) args in
  match family, name with
  | Some "int", _ ->
    let integers = match args with [ a; b ] -> a.ty = int && b.ty = int && e.ty = bool | _ -> false in
    (match List.assoc_opt name Spelling.comparisons with
     | Some answers when integers -> Text.app ("orderInt₀ " ^ answers) texts
     | _ -> fail "expected a comparison of two integers")
  | Some family, "=" ->
    c.context.compared <- Names.add family c.context.compared;
    Text.app (Splits.equality family) texts
  | _, "not" -> Text.app "not" texts
  | _, ("&&" | "||") -> Text.app ("◌" ^ name ^ "◌") texts
  | _ -> fail "unsupported operation"

and instance c e name inputs output =
  match Hashtbl.find_opt c.context.functions name with
  | None -> error c.context e.span "call does not match the full type of its function"
  | Some f ->
    match Instance.arguments f inputs output with
    | Some types -> Spelling.instance name (List.map Spelling.ty types)
    | None -> error c.context e.span "call does not match the full type of its function"

(* Read or change a record with one case. Its variables can't be those of the source. *)
and open_record c scope e base record slots answer =
  Printf.sprintf "(elim %s as (λ _. %s) [ %s ↦ %s ])"
    (expression c scope base) (Spelling.ty e.ty) (Spelling.make record.tag slots) answer

and closure c scope cases =
  let name = blank c in
  Printf.sprintf "(λ %s. %s)" name (eliminate c scope name cases)

and eliminate c scope subject cases =
  if has_guard cases then guarded c scope subject cases
  else decision c scope subject cases (fun (case : case) scope -> expression c scope case.body)

and decision c scope subject (cases : case list) ?default answer =
  let first = List.hd cases in
  match cases with
  | [ case ] when not (List.exists selects (inside first.pattern)) ->
    let inner, name = pattern c scope case.pattern in
    bind name first.pattern.pattern_type subject (answer case inner)
  | _ ->
    (* AnTT wants a constructor first in an elimination. Put one around a product, and leave
       the patterns in order even where they overlap. *)
    let wrapped = match (leading first.pattern).shape with Case _ -> false | _ -> true in
    let subject =
      if wrapped then
        let domain = Spelling.ty first.pattern.pattern_type in
        Printf.sprintf "(let packed₀ : Subject₀ %s = pack₀ %s in packed₀)" domain subject
      else subject in
    let definitions, branches = alternatives c scope cases answer ~wrapped in
    let branches = branches @ List.map (( ^ ) "_ ↦ ") (Option.to_list default) in
    Printf.sprintf "(%selim %s as (λ _. %s) [ %s ])" (String.concat "" definitions) subject
      (Spelling.ty first.body.ty) (String.concat " | " branches)

(* The cases without a guard cover everything, so match them once first. An earlier guard
   that passes overrides that answer. One that fails skips its whole case, with every other
   alternative that might also have matched. *)
and guarded c scope subject (cases : case list) =
  let first = List.hd cases in
  let plain = List.filter (fun case -> case.guard = None) cases in
  if plain = [] then error c.context first.pattern.pattern_span "a guarded match needs exhaustive plain cases";
  let source = Text.indexed "subject" 0 and normal = Text.indexed "plain" 0 in
  let domain = Spelling.ty first.pattern.pattern_type and result = Spelling.ty first.body.ty in
  let line name ty value = Printf.sprintf "let %s : %s = %s in " name ty value in
  let start = [ line normal result (eliminate c scope source plain); line source domain subject ] in
  let rec last_guard i = function
    | [] -> -1
    | case :: rest -> max (if case.guard = None then -1 else i) (last_guard (i + 1) rest) in
  let rec back i (lines, following) =
    if i < 0 then "(" ^ String.concat "" (List.rev lines) ^ following ^ ")"
    else begin
      let arm (case : case) scope =
        match case.guard with
        | None -> normal
        | Some guard ->
          let test = expression c scope guard in
          let value = expression c scope case.body in
          let body = Text.app "cond" [ test; value; following ] in
          match case.admitted with
          | None -> body
          | Some admitted -> Text.app "cond" [ expression c scope admitted; body; "false" ] in
      let name = Text.indexed "next" i in
      let text = decision c scope source [ List.nth cases i ] ~default:following arm in
      back (i - 1) (line name result text :: lines, name)
    end in
  back (last_guard 0 cases) (start, normal)

(* A body that several patterns share is defined once, as a function of their variables. *)
and alternatives c scope (cases : case list) answer ~wrapped =
  let wrap text = if wrapped then Text.app "pack₀" [ text ] else text in
  let branch text body = Printf.sprintf "%s ↦ %s" (wrap text) body in
  let bound inner = Slots.filter (fun slot _ -> not (Slots.mem slot scope)) inner in
  let signature inner = List.map (fun (slot, (ty, _)) -> slot, ty) (Slots.bindings (bound inner)) in
  let share definitions (case : case) choices =
    let name = Text.indexed "arm" (List.length definitions) in
    let call inner = Text.app name (List.map (fun (_, (_, text)) -> text) (Slots.bindings (bound inner))) in
    let first, rest = List.hd choices, List.tl choices in
    let inner, text = pattern c scope first in
    let expected = signature inner in
    let own (slot, ty) = slot, (ty, Text.indexed "x" slot) in
    let local = List.fold_left (fun scope (slot, item) -> Slots.add slot item scope) scope (List.map own expected) in
    let body = answer case local in
    let body =
      if expected = [] then body
      else
        let names = List.map (fun (slot, _) -> Text.indexed "x" slot) expected in
        Printf.sprintf "(λ %s. %s)" (String.concat " " names) body in
    let types = List.map (fun (_, ty) -> Spelling.ty ty) expected @ [ Spelling.ty case.body.ty ] in
    let definition = Printf.sprintf "let %s : %s = %s in " name (String.concat " → " types) body in
    let other p =
      let inner, text = pattern c scope p in
      if signature inner <> expected then
        error c.context p.pattern_span "alternatives bind different variables";
      branch text (call inner) in
    let first = branch text (call inner) in
    definition, first :: List.map other rest in
  let add (definitions, branches) case =
    match variants c.context case.pattern with
    | [ p ] ->
      let inner, text = pattern c scope p in
      definitions, branch text (answer case inner) :: branches
    | choices ->
      let definition, more = share definitions case choices in
      definition :: definitions, List.rev_append more branches in
  let definitions, branches = List.fold_left add ([], []) cases in
  List.rev definitions, List.rev branches

(* Functions *)

(* A function that ends in cases matches on one more argument. *)
let direct f =
  match f.body with
  | Expression _ -> f
  | Function_cases cases ->
    let slot p = match p.shape with Bind { slot; _ } -> slot | _ -> -1 in
    let patterns = f.params @ List.map (fun c -> c.pattern) (all_cases f) @ List.concat_map bound (expressions f) in
    let slot = 1 + List.fold_left (fun m p -> max m (slot p)) (-1) (List.concat_map inside patterns) in
    let ty = List.nth f.inputs (List.length f.inputs - 1) in
    let param = { shape = Bind { slot; name = "arg" }; pattern_type = ty; pattern_span = f.span } in
    let subject = { term = Var slot; ty; span = f.span } in
    { f with params = f.params @ [ param ];
      body = Expression { term = Match (subject, cases); ty = f.output; span = f.span } }

type equation = {
  patterns : pattern list;
  answer : expr;
  split : int list;  (* The arguments that this equation has a case of, as in [Descent.places]. *)
  whole : (int * pattern) list;  (* Their variables, which the answer may also use. *)
}

(* AnTT checks that recursion ends by looking at the patterns of each clause. So match on an
   argument there, and not inside the body. An argument can also be a pattern from the start. *)
let equations context f =
  let whole f answer =
    let taken_apart p = match (leading p).shape with Case _ -> true | _ -> false in
    [ { patterns = f.params; answer; split = Option.to_list (List.find_index taken_apart f.params); whole = [] } ] in
  if has_guard (body_cases f.body) then begin
    if f.recursive then
      error context f.span "use an unguarded outer match to expose the smaller argument";
    let f = direct f in
    match f.body with Expression e -> whole f e | Function_cases _ -> assert false
  end
  else
    let replace i p = List.mapi (fun j q -> if i = j then p else q) f.params in
    match f.body with
    | Function_cases cases ->
      let split = [ List.length f.params ] in
      List.map (fun (c : case) -> { patterns = f.params @ [ c.pattern ]; answer = c.body; split; whole = [] }) cases
    | Expression e ->
      let argument slot =
        List.find_index (fun p -> match p.shape with Bind b -> b.slot = slot | _ -> false) f.params in
      match e.term with
      | Match ({ term = Var slot; _ }, cases) when argument slot <> None ->
        let i = Option.get (argument slot) in
        let whole = [ i, List.nth f.params i ] in
        List.map (fun (c : case) -> { patterns = replace i c.pattern; answer = c.body; split = [ i ]; whole }) cases
      | _ ->
        match Descent.together f with
        | Some { places; clauses } ->
          let whole patterns = List.filter (fun (i, p) -> List.nth patterns i != p) (List.mapi (fun i p -> i, p) f.params) in
          List.map (fun (patterns, answer) -> { patterns; answer; split = places; whole = whole patterns }) clauses
        | None ->
          let equations = whole f e in
          if f.recursive && (List.hd equations).split = [] then
            error context e.span "a recursive function must match directly on its arguments, and pass on a part of one that it matches";
          equations

(* The patterns with something else in place of the variable in [slot], which keeps its name. *)
let refine slot pattern =
  let rec go p =
    match p.shape with
    | Bind b when b.slot = slot -> { p with shape = Alias (pattern, p) }
    | Product parts -> { p with shape = Product (List.map go parts) }
    | Case c -> { p with shape = Case { c with parts = List.map go c.parts } }
    | Alias (a, b) -> { p with shape = Alias (go a, b) }
    | Any | Omitted | Bind _ | Or _ -> p in
  List.map go

(* The variables strictly inside the arguments that get smaller. *)
let parts e = List.concat_map (fun i -> List.filter_map Descent.slot (List.tl (inside (List.nth e.patterns i)))) e.split

(* A recursive call can be on a field of such a variable. Then its pattern has to show the fields. *)
let rec open_fields names e =
  let small = parts e in
  let field (arg : expr) = match arg.term with
    | Field { base = { term = Var slot; ty; _ }; record; width; _ } when List.mem slot small -> Some (slot, ty, record, width)
    | _ -> None in
  let call (e : expr) = match e.term with Call (name, args) when List.mem name names -> List.find_map field args | _ -> None in
  match List.find_map call (within e.answer) with
  | None -> e
  | Some (slot, ty, record, width) ->
    let pattern, answer = Record_match.show e.patterns slot ty record width e.answer in
    open_fields names { e with patterns = refine slot pattern e.patterns; answer }

(* A recursive call can be inside another match on a part, as in [Node (b, kids) -> match kids with ...].
   Then the cases of that match become clauses too. *)
let rec expose names (e : equation) =
  let e = open_fields names e in
  let parts = parts e in
  let calls (case : case) = List.exists (fun e -> match e.term with Call (name, _) -> List.mem name names | _ -> false) (within case.body) in
  (* Does a recursive call get a part of this pattern? *)
  let passes pattern (e : expr) = match e.term with
    | Call (name, args) when List.mem name names ->
      let bound slot = List.exists (fun p -> match p.shape with Bind b -> b.slot = slot | _ -> false) (inside pattern) in
      List.exists (fun (arg : expr) -> match arg.term with Var slot -> bound slot | _ -> false) args
    | _ -> false in
  let inner (e : expr) = match e.term with
    | Let (pattern, { term = Var slot; _ }, body) when List.mem slot parts && List.exists (passes pattern) (within body) ->
      Some (slot, [ { pattern; guard = None; admitted = None; body } ])
    | Match ({ term = Var slot; _ }, cases) when List.mem slot parts && not (has_guard cases) && List.exists calls cases -> Some (slot, cases)
    | _ -> None in
  match List.find_opt (fun e -> inner e <> None) (within e.answer) with
  | None -> [ e ]
  | Some found ->
    let slot, cases = Option.get (inner found) in
    let clause (case : case) =
      let rec choose e = if e == found then case.body else map_children choose e in
      expose names { e with patterns = refine slot case.pattern e.patterns; answer = choose e.answer } in
    List.concat_map clause cases

let clause context block f { answer; split; whole; _ } row =
  let c = { context; block; smaller = []; same = []; used = []; blanks = 0 } in
  let argument (i, scope) p =
    let scope, text = pattern c ~decreasing:(List.mem i split) scope p in
    (i + 1, scope), text in
  let (_, scope), texts = List.fold_left_map argument (0, Slots.empty) row in
  (* AnTT only sees that an argument stays the same if the call has its pattern again. *)
  let several = List.length split > 1 in
  let alias scope (i, p) =
    match Descent.slot p with
    | Some slot when several ->
      c.same <- (i, slot) :: c.same;
      Slots.add slot (p.pattern_type, List.nth texts i) scope, None
    | _ -> let scope, name = pattern c scope p in scope, Some (i, p, name) in
  if several then c.same <- List.concat_map (fun i -> List.map (fun slot -> i, slot) (Descent.wholes (List.nth row i))) split;
  let scope, aliases = List.fold_left_map alias scope whole in
  let result = expression c scope answer in
  let named alias result =
    match alias with
    | Some (i, { shape = Bind { slot; _ }; pattern_type; _ }, name) when List.mem slot c.used -> bind name pattern_type (List.nth texts i) result
    | _ -> result in
  let result = List.fold_right named aliases result in
  String.concat " " ((Spelling.generic f :: texts) @ [ "="; result ])

let arrow f =
  let implicit = List.map (Printf.sprintf "{%s : Type 0}") (Spelling.parameters f.arity) in
  String.concat " → " (implicit @ List.map Spelling.ty (f.inputs @ [ f.output ]))

let access public = if public then "pub " else ""

(* Does [p] match everything that [q] does? *)
let rec covers p q =
  match p.shape, q.shape with
  | (Any | Omitted | Bind _), _ -> true
  | Alias (p, _), _ -> covers p q
  | _, Alias (q, _) -> covers p q
  | _, Or (a, b) -> covers p a && covers p b
  | Or (a, b), _ -> covers a q || covers b q
  | Case a, Case b -> a.constructor = b.constructor && List.for_all2 covers a.parts b.parts
  | Product a, Product b -> List.for_all2 covers a b
  | _ -> false

(* Without the rows that an earlier one covers. OCaml only warns about those, and AnTT refuses them. *)
let reachable rows =
  let add kept (equation, row) = if List.exists (fun (_, earlier) -> List.for_all2 covers earlier row) kept then kept else (equation, row) :: kept in
  List.rev (List.fold_left add [] rows)

let func context block (f, equations) =
  let rows_of equation =
    let types = List.map (fun p -> p.pattern_type) equation.patterns in
    if types <> f.inputs || equation.answer.ty <> f.output then
      error context equation.answer.span "clause disagrees with its signature";
    List.map (fun row -> equation, row) (rows context equation.patterns) in
  let lines = List.map (fun (equation, row) -> clause context block f equation row) (reachable (List.concat_map rows_of equations)) in
  let head = Printf.sprintf "%s%s : %s" (access f.public) f.name (arrow f) in
  String.concat "\n" (head :: lines)

(* Functions that need each other, or one of them. *)
let functions context fs =
  List.iter (fun f -> Hashtbl.replace context.functions f.name f) fs;
  let recursive = List.filter (fun f -> f.recursive || List.length fs > 1) fs in
  let names = List.map (fun f -> f.name) recursive in
  let made = List.map (fun f -> f, List.concat_map (expose names) (equations context f)) fs in
  let block = List.map (fun (f, equations) -> f.name, (List.hd equations).split) made in
  Blocks.write ~abbreviated:true (List.map (func context block) made)

let data d =
  let params = Spelling.parameters d.data_arity in
  let inputs = String.concat "" (List.map (Printf.sprintf " (%s : Type 0)") params) in
  let line v =
    let types = List.map Spelling.ty v.fields @ [ Text.app d.data_name params ] in
    Printf.sprintf "  %s : %s" v.variant (String.concat " → " types) in
  String.concat "\n" (Printf.sprintf "%sdata %s%s : Type 0 where" (access d.data_public) d.data_name inputs :: List.map line d.variants)
