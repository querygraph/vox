(* The typed program that the reader takes from the compiler. Names and types are resolved.
   Variables have a slot, which is unique within one definition. *)
type span = Issue.span

type ty =
  | Param of int
  | Data of string * ty list  (* Includes int, bool, list, option and iarray. *)
  | Arrow of ty list  (* The arguments, then the result. *)
  | Tuple of ty list
  | Capability of string

let int = Data ("int", [])
let bool = Data ("bool", [])
let char = Data ("char", [])
let string = Data ("string", [])  (* An immutable array of characters, as far as proofs go. *)

(* The types that no module declares. *)
let builtin = [ "int"; "bool"; "char"; "string"; "iarray"; "list"; "option"; "result"; "unit" ]

type constructor = { family : string; tag : string }
type binder = { slot : int; name : string }

type pattern = { shape : shape; pattern_type : ty; pattern_span : span }

and shape =
  | Any
  | Omitted  (* A record field that the pattern leaves out. Its type is given as [Tuple []]. *)
  | Bind of binder
  | Alias of pattern * pattern  (* The second pattern is a [Bind]. *)
  | Or of pattern * pattern
  | Product of pattern list
  | Case of { constructor : constructor; parts : pattern list; width : int option }
      (* A record has a [width], the number of its fields. *)

type expr = { term : term; ty : ty; span : span }

and term =
  | Var of int
  | Integer of Z.t
  | Not
  | Function of string  (* A named function used as a value. *)
  | Lambda of pattern * expr
  | Cases of case list  (* [function] with cases. *)
  | Let of pattern * expr * expr
  | Match of expr * case list
  | If of expr * expr * expr
  | Make of constructor * expr list
  | Pair of expr list
  | Record of { base : expr option; fields : expr option list; record : constructor; width : int }
      (* A field without a value comes from [base]. *)
  | Field of { base : expr; index : int; label : string; uid : string; record : constructor; width : int }
  | Call of string * expr list
  | Schedule_call of { callee : string; args : expr list; labels : string option list; settings : (string * expr) list }
      (* Call a parallel function with a pool or labelled settings. [Settings] moves them out of [args]. *)
  | Apply of int * expr list  (* Call the function in a local variable. *)
  | Import of { unit_name : string; name : string; uid : string; args : expr list }
  | Primitive of { name : string; family : string option; args : expr list; wraps : bool }
      (* The author may allow an operation to wrap around at the machine limits. *)
  | Text of string
  | Smallest  (* [min_int] *)
  | Largest
  (* What has to be true before [body]. If it is the rule of a function that is written out here,
     [callee] is its name, and a program that breaks the rule goes on. *)
  | Assert of { test : expr; check : span; callee : string option; body : expr }
  | Unreachable of { test : expr; check : span }  (* [assert false] *)
  | Empty_option  (* What [Option.get] does with [None]. *)
  | Traverse of traversal
  | Raise of { name : string; message : string option }
      (* An exception. The message is only known for [invalid_arg], which a callback may use. *)

(* A loop over the positions of an array. The [body] is evaluated for each [index]. *)
and traversal = { operation : operation; declaration : string; length : expr; index : pattern; body : expr }

and operation =
  | Tabulate  (* [Iarray.init], [map] or [mapi]. *)
  | Fill of { initial : expr; ranges : schedule option }
      (* A loop that stores into a private array. The scheduler can divide it into ranges. *)
  | Fold of { accumulator : pattern; seed : expr; counter : bool }  (* The [counter] is a private reference. *)
  | Search of search
  | Parallel of schedule

(* The first position or element that passes a test, or whether any or every element does. *)
and search = First_index | First_item | Any | All

and schedule = { jobs : setting; grain : setting; pool : expr option; scheduler : string; place : span }
and setting = Fixed of Z.t | Given of expr  (* A parameter of the function can set it. *)

and case = {
  pattern : pattern;
  guard : expr option;
  admitted : expr option;  (* When the guard itself may be evaluated. *)
  body : expr;
}

type body = Expression of expr | Function_cases of case list

(* A contract names an earlier function. *)
type rule = {
  predicate : string;
  rule_file : string option;
  rule_span : span;
  types : ty list option;  (* Its type arguments, unless they are the caller's own. *)
  universal : bool;  (* It tests every element, and the function relies on each one. *)
}

type rule_kind = Requires | Ensures | Ensures_each | Same_as | Invariant | Step | First | Test

(* Can another file call a function with values of its own? A signature may leave the function out,
   or not say what one of its types is. *)
type reach = Reachable | Private | Abstract

type call_site = { callee : string; site : span; needs : string }

type func = {
  name : string;
  owner : string option;  (* The library that this is a copy from. *)
  uid : string;
  span : span;
  recursive : bool;
  arity : int;  (* The number of type parameters. *)
  inputs : ty list;
  output : ty;
  params : pattern list;
  body : body;
  labels : string option list option;  (* The argument labels of a scheduler call. *)
  entry : bool;  (* Does it validate an array for a worker: [if valid xs then Some (work xs) else None]? *)
  optional : string option list;  (* The names of the optional parameters. A compiled call repeats them. *)
  check : (string option * span) option;
  law : span option;
  rules : (rule_kind * rule) list;  (* In the order of [rule_kinds]. *)
  public : bool;
  inside : string option;  (* The function that this one was written in, if the reader took it out. *)
  generic : string option;  (* The author's function that this is a copy of, for some types. *)
  reach : reach;
  gate : func option;  (* When the restricted calls in the body are allowed. *)
  sites : call_site list;
}

type label = { label : string; label_uid : string }
type variant = { variant : string; fields : ty list; variant_span : span }

type data = {
  data_name : string;  (* Its name in AnTT. *)
  type_name : string;  (* Its name in OxCaml. *)
  owner : string option;
  data_arity : int;
  data_span : span;
  data_public : bool;
  variants : variant list;
  record : label list option;
}

type declaration = Data_type of data | Function_def of func

let rule_kinds =
  [ Requires, "requires"; Ensures, "ensures"; Ensures_each, "ensures_each"; Same_as, "same_as";
    Invariant, "invariant"; Step, "step"; First, "first"; Test, "test" ]

let rule kind f = List.assoc_opt kind f.rules

(* The function with only the rules that its author wrote. One that Vox found has the place of the
   function, because it is nowhere in the source. *)
let stated (f : func) =
  if f.inside <> None then f else { f with rules = List.filter (fun (_, r) -> r.rule_span <> f.span) f.rules }

(* A place for the guess with this number. No source has such a line. *)
let guess i = let at = { Issue.line = -1 - i; column = 0 } in { Issue.first = at; last = at }
let guessed (span : span) = span.first.line < 0

(* The settings of a schedule that the caller supplies. *)
let supplied { jobs; grain; _ } =
  List.filter_map (function name, Given e -> Some (name, e) | _, Fixed _ -> None) [ "jobs", jobs; "grain", grain ]

(* Is it a function of [List]? The reader writes one for each place that uses it. *)
let from_list (f : func) = String.starts_with ~prefix:"List." f.uid

(* The name of a lifted function inside the one around it. The second use of [List.length] there is
   [length_], which the author can't know. A copy of [hits] for a test in [over] is only [hits]. *)
let own_name (f : func) =
  match f.inside with
  | None -> f.name
  | Some outer when not (String.starts_with ~prefix:(outer ^ "_") f.name) -> f.name
  | Some outer ->
    let start = String.length outer + 1 in
    let name = String.sub f.name start (String.length f.name - start) in
    let rec first name = if String.ends_with ~suffix:"_" name then first (String.sub name 0 (String.length name - 1)) else name in
    if from_list f then first name else name

let traversal f = match f.body with Expression { term = Traverse t; _ } -> Some t | _ -> None

(* Does it make an array or a string with a loop, in order and without an exception of its own? Then
   other functions can use what it makes. *)
let makes f = match traversal f with
  | Some { operation = Tabulate | Fill { ranges = None; _ }; _ } ->
    not (List.exists (fun (kind, r) -> kind = Requires && r.universal) f.rules)
  | _ -> false

(* The names of all types in a type. *)
let rec mentioned = function
  | Data (name, args) -> name :: List.concat_map mentioned args
  | Arrow parts | Tuple parts -> List.concat_map mentioned parts
  | Param _ | Capability _ -> []

let rec leading p =
  match p.shape with Or (p, _) | Alias (p, _) -> leading p | _ -> p

let functions = List.filter_map (function Function_def f -> Some f | Data_type _ -> None)
let data_types = List.filter_map (function Data_type d -> Some d | Function_def _ -> None)

let owner = function Function_def f -> f.owner | Data_type d -> d.owner

(* A function at the top level, or its copy for a type. It may be called with anything, but something
   can be true of each result. *)
let top (f : func) = f.inside = None || f.inside = f.generic

(* The name of a copy in AnTT. *)
let joined owner name = owner ^ "_" ^ name

let original owner name =
  match owner with
  | Some owner when String.starts_with ~prefix:(joined owner "") name ->
    let from = String.length owner + 1 in
    String.sub name from (String.length name - from)
  | _ -> name

(* The full name in OxCaml of something that is called [name] in AnTT. *)
let native ~unit_name owner name =
  Option.value owner ~default:unit_name ^ "." ^ Text.dotted (original owner name)

(* A type annotation that leaves its arguments open. *)
let annotation ~name d =
  match d.data_arity with
  | 0 -> name d.type_name
  | 1 -> "_ " ^ name d.type_name
  | n -> Printf.sprintf "(%s) %s" (String.concat ", " (List.init n (fun _ -> "_"))) (name d.type_name)

(* Every pattern inside a pattern, itself first. *)
let rec inside p =
  p :: List.concat_map inside
    (match p.shape with
     | Any | Omitted | Bind _ -> []
     | Alias (a, b) | Or (a, b) -> [ a; b ]
     | Product parts | Case { parts; _ } -> parts)

let cases = function Match (_, cases) | Cases cases -> cases | _ -> []

(* The expressions and patterns directly inside a case or an expression. *)
let case_parts c = Option.to_list c.guard @ Option.to_list c.admitted @ [ c.body ]

let children e =
  match e.term with
  | Var _ | Integer _ | Text _ | Not | Function _ | Raise _ | Smallest | Largest | Empty_option -> []
  | Assert { test; body; _ } -> [ test; body ]
  | Unreachable { test; _ } -> [ test ]
  | Lambda (_, body) -> [ body ]
  | Cases cases -> List.concat_map case_parts cases
  | Let (_, value, body) -> [ value; body ]
  | Match (subject, cases) -> subject :: List.concat_map case_parts cases
  | If (a, b, c) -> [ a; b; c ]
  | Make (_, args) | Pair args | Call (_, args) | Schedule_call { args; _ } | Apply (_, args) | Import { args; _ } | Primitive { args; _ } -> args
  | Record { base; fields; _ } -> Option.to_list base @ List.filter_map Fun.id fields
  | Field { base; _ } -> [ base ]
  | Traverse { operation; length; body; _ } ->
    let own = function Fixed _ -> [] | Given e -> [ e ] in
    let schedule { jobs; grain; pool; _ } = own jobs @ own grain @ Option.to_list pool in
    let extra = match operation with
      | Tabulate | Search _ -> []
      | Fill { initial; ranges } -> initial :: Option.fold ~none:[] ~some:schedule ranges
      | Fold { seed; _ } -> [ seed ]
      | Parallel settings -> schedule settings in
    length :: body :: extra

(* The same expression, with each one directly inside it changed. *)
let map_case f c = { c with guard = Option.map f c.guard; admitted = Option.map f c.admitted; body = f c.body }

let map_children f e =
  let all = List.map f in
  let setting = function Fixed _ as s -> s | Given e -> Given (f e) in
  let schedule s = { s with jobs = setting s.jobs; grain = setting s.grain; pool = Option.map f s.pool } in
  let term =
    match e.term with
    | (Var _ | Integer _ | Text _ | Not | Function _ | Raise _ | Smallest | Largest | Empty_option) as term -> term
    | Assert a -> Assert { a with test = f a.test; body = f a.body }
    | Unreachable u -> Unreachable { u with test = f u.test }
    | Lambda (p, body) -> Lambda (p, f body)
    | Cases cases -> Cases (List.map (map_case f) cases)
    | Let (p, value, body) -> let value = f value in Let (p, value, f body)
    | Match (subject, cases) -> let subject = f subject in Match (subject, List.map (map_case f) cases)
    | If (a, b, c) -> let a = f a in let b = f b in If (a, b, f c)
    | Make (c, args) -> Make (c, all args)
    | Pair args -> Pair (all args)
    | Call (name, args) -> Call (name, all args)
    | Apply (slot, args) -> Apply (slot, all args)
    | Schedule_call c -> Schedule_call { c with args = all c.args }
    | Import i -> Import { i with args = all i.args }
    | Primitive p -> Primitive { p with args = all p.args }
    | Record r -> Record { r with base = Option.map f r.base; fields = List.map (Option.map f) r.fields }
    | Field r -> Field { r with base = f r.base }
    | Traverse t ->
      let operation = match t.operation with
        | (Tabulate | Search _) as o -> o
        | Fill { initial; ranges } -> Fill { initial = f initial; ranges = Option.map schedule ranges }
        | Fold o -> Fold { o with seed = f o.seed }
        | Parallel s -> Parallel (schedule s) in
      Traverse { t with operation; length = f t.length; body = f t.body } in
  { e with term }

let map_body f = function
  | Expression e -> Expression (f e)
  | Function_cases cases -> Function_cases (List.map (map_case f) cases)

(* Every expression inside an expression, itself first. *)
let rec within e = e :: List.concat_map within (children e)

let bound e =
  match e.term with
  | Lambda (p, _) | Let (p, _, _) -> [ p ]
  | Traverse { operation = Fold { accumulator; _ }; index; _ } -> [ index; accumulator ]
  | Traverse { index; _ } -> [ index ]
  | term -> List.map (fun c -> c.pattern) (cases term)

let roots = function
  | Expression e -> [ e ]
  | Function_cases cases -> List.concat_map case_parts cases

let body_cases = function
  | Function_cases cases -> cases
  | Expression e -> cases e.term

(* Everything in a function, with the condition on its calls. *)
let bodies f = f.body :: List.map (fun g -> g.body) (Option.to_list f.gate)
let expressions f = List.concat_map within (List.concat_map roots (bodies f))

(* The names of the functions that [f] calls or passes on. *)
let calls f =
  List.filter_map (fun e -> match e.term with Call (name, _) | Function name -> Some name | _ -> None) (expressions f)

let all_cases f =
  let direct = function Function_cases cases -> cases | Expression _ -> [] in
  List.concat_map direct (bodies f) @ List.concat_map (fun e -> cases e.term) (expressions f)

let has_guard = List.exists (fun c -> c.guard <> None)

let schedule f =
  match traversal f with
  | Some { operation = Parallel s | Fill { ranges = Some s; _ }; _ } -> Some s
  | _ -> None

let pool = Capability "Aurox.Parallel.pool"

(* A slot that no variable of a function has. *)
let unused_slot f =
  let patterns = f.params @ List.map (fun c -> c.pattern) (all_cases f) @ List.concat_map bound (expressions f) in
  let slot p = match p.shape with Bind { slot; _ } -> slot | _ -> -1 in
  1 + List.fold_left (fun n p -> max n (slot p)) (-1) (List.concat_map inside patterns)
