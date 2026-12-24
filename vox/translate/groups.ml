(* A module can have plain data next to machine arithmetic. Functions that are connected by a
   call or a contract belong together, and one that needs machine integers brings its whole
   group along. The rest keeps its simpler translation. *)
open Program

type t = {
  machine : func list;
  data : declaration list;
  maps : (string * Data_map.t) list;  (* The machine functions that apply a data function. *)
}

(* Functions that are connected with these by a call or a contract, on either side. *)
let connected ~links functions names =
  let linked = List.map (fun f -> f.name, links f) functions in
  let neighbors name =
    Option.value (List.assoc_opt name linked) ~default:[] @ List.filter_map (fun (f, links) -> if List.mem name links then Some f else None) linked in
  let rec reach found = function
    | [] -> found
    | name :: rest when List.mem name found -> reach found rest
    | name :: rest -> reach (name :: found) (neighbors name @ rest) in
  reach [] names

let links f =
  let callee e = match e.term with Call (name, _) | Function name -> Some name | _ -> None in
  List.filter_map callee (expressions f) @ List.map (fun (_, r) -> r.predicate) f.rules

(* Does a function belong with one that needs the prover for arithmetic, whatever else is there, or
   with one of [moved]? *)
let computes ~moved declarations =
  let functions = functions declarations in
  let effects = List.filter_map (fun f -> if Fragment.effects f then Some f.name else None) functions in
  let group = connected ~links functions (effects @ moved) in
  fun (f : func) -> List.mem f.name group

(* Comparing integers next to records and enumerations needs no safety proof, but the prover for
   arithmetic is the one that knows about their order. It takes a contract or a property if it can
   read all that belongs with it. A comparison with zero or one stays if the function isn't
   recursive, because splitting the integer into cases settles it. *)
let compares declarations =
  let layouts = Layouts.make declarations and functions = functions declarations in
  let supported = Layouts.supported layouts in
  let small e = match e.term with Integer n -> Z.leq (Z.abs n) Z.one | _ -> false in
  let compares f e =
    match e.term with Primitive { family = Some "int"; args; _ } -> f.recursive || not (List.exists small args) | _ -> false in
  let readable f =
    let expression e = match e.term with Lambda _ | Cases _ | Function _ | Not | Apply _ | Import _ -> false | _ -> true in
    let ty = function Tuple parts -> List.for_all supported parts | t -> supported t in
    List.for_all supported (f.output :: f.inputs)
    && List.for_all ty (Fragment.types f) && List.for_all expression (expressions f) in
  let eligible f =
    List.exists (compares f) (expressions f)
    && begin
      let group = connected ~links functions [ f.name ] in
      let group = List.filter (fun f -> List.mem f.name group) functions in
      List.exists Splits.observed group && List.for_all readable group
    end in
  List.filter eligible functions

(* The declarations with a name for each type inside a type that contains itself. *)
let plain ~file declarations = Record_match.declarations ~file (Nested.declarations ~file (Names.distinct declarations))

let supported layouts f =
  Fragment.scalar_function f
  || Layouts.supported layouts (Fragment.element f.output) && List.for_all (fun t -> Layouts.parameter_type layouts (Fragment.element t)) f.inputs

(* The prover for arithmetic may take such a function too, if there is a reason to. The other one
   knows more about a function that is an argument, and about a type that contains itself. *)
let plainly layouts f =
  supported layouts f && not (Equality.own f) && not (List.exists Layouts.is_function f.inputs)

(* The functions that the prover for arithmetic has to take. It can only take one with all that
   belongs to it, so a preference doesn't count if it can't read some of that. It doesn't count
   either for a function in [kept], for which the other prover gets a try. *)
let needing ?(kept = []) layouts functions =
  let readable f =
    let group = connected ~links functions [ f.name ] in
    List.for_all (fun g -> plainly layouts g || not (List.mem g.name group)) functions in
  List.filter (fun f -> Fragment.effects f || (Fragment.prefers_machine f && (not (List.mem f.name kept)) && readable f)) functions

(* Whether each call to itself in these cases passes on a part of what was matched, as argument [i]. *)
let steps_into f i cases =
  let one (c : case) =
    let rec parts p = match p.shape with Alias (p, _) -> parts p | Bind _ -> [] | _ -> List.tl (inside p) in
    let smaller = List.filter_map (fun p -> match p.shape with Bind b -> Some b.slot | _ -> None) (parts c.pattern) in
    let fine e = match e.term with
      | Call (name, args) when name = f.name ->
        (match List.nth_opt args i with Some { term = Var slot; _ } -> List.mem slot smaller | _ -> false)
      | _ -> true in
    List.for_all fine (within c.body) in
  List.for_all one cases

(* A recursive function on plain data matches on the argument that gets smaller, and does nothing
   before. The prover for arithmetic can count the steps of any other. *)
let unstructured f =
  f.recursive
  && (Fragment.guarded f
      || match f.body with
      | Function_cases cases -> not (steps_into f (List.length f.params) cases)
      | Expression { term = Match ({ term = Var slot; _ }, cases); _ } ->
        let argument = List.find_index (fun p -> match p.shape with Bind b -> b.slot = slot | _ -> false) f.params in
        not (Option.fold ~none:false ~some:(fun i -> steps_into f i cases) argument)
      | Expression _ -> true)

(* Those that the other prover can take, with all that belongs to them. *)
let counted declarations =
  let layouts = Layouts.make declarations and functions = functions declarations in
  let readable f =
    let group = connected ~links functions [ f.name ] in
    List.for_all (fun g -> plainly layouts g || not (List.mem g.name group)) functions in
  List.filter (fun f -> unstructured f && readable f) functions

(* The functions that belong with [name], if either prover can take them. The one for arithmetic
   knows more about integers. The one for data can find an induction about several functions. *)
let either declarations name =
  let functions = functions declarations in
  let group = connected ~links functions [ name ] in
  let mine f = List.mem f.name group in
  let bound f = Fragment.effects f || List.memq f (counted declarations) in
  if List.exists (fun f -> mine f && f.recursive) functions && not (List.exists (fun f -> mine f && bound f) functions) then group else []

(* The functions that belong with a property on plain data, if the prover for arithmetic can take
   them. It can look further into an argument than the other one, such as at two neighbors. *)
let movable ~file declarations name =
  let declarations = plain ~file declarations in
  let layouts = Layouts.make declarations and functions = functions declarations in
  let group = connected ~links functions [ name ] in
  let mine = List.filter (fun f -> List.mem f.name group) functions in
  let expression e = match e.term with Lambda _ | Cases _ | Function _ | Not | Import _ -> false | _ -> true in
  let readable f = supported layouts f && (not (Equality.own f)) && List.for_all expression (expressions f) in
  if List.exists (fun f -> f.recursive) mine && List.for_all readable mine then List.map (fun f -> f.name) mine else []

(* Another module can only use a library's records as plain data, so records count only in a
   module that stands [alone]. There, the functions in [kept] still go to the prover for data, and
   those in [moved] to the one for arithmetic. *)
type alone = { kept : string list; moved : string list }

let kept alone = Option.fold ~none:[] ~some:(fun a -> a.kept) alone

let compared alone declarations = match alone with
  | Some { kept; moved } ->
    List.filter (fun f -> not (List.mem f.name kept)) (compares declarations)
    @ List.filter (fun f -> List.mem f.name moved) (functions declarations)
  | None -> []

let uses_machine ?alone ~file declarations =
  let fs = functions declarations in
  let scalar_only f = (not f.recursive) && List.for_all Fragment.value (f.output :: f.inputs) && not (Fragment.guarded f) in
  let data_effect d = List.exists (fun v -> List.exists (Fragment.exists_type Fragment.native) v.fields) d.variants in
  needing ~kept:(kept alone) (Layouts.make (plain ~file declarations)) fs <> []
  || compared alone declarations <> []
  || (alone <> None && counted declarations <> [])
  || List.exists data_effect (data_types declarations)
  || (List.exists (fun f -> rule Requires f <> None) fs && data_types declarations = [] && List.for_all scalar_only fs)

let split ?alone ~file declarations =
  let declarations = plain ~file declarations in
  let own = compared alone declarations @ (if alone = None then [] else counted declarations) and layouts = Layouts.make declarations in
  let functions = functions declarations in
  let scalar = function Function_def f -> Fragment.scalar_function f | Data_type _ -> false in
  if List.for_all scalar declarations then { machine = functions; data = []; maps = [] }
  else begin
    (* Such a worker has its own rule for the call, so the two can stay apart. *)
    let maps_to f =
      let rec before = function g :: rest when g != f -> g :: before rest | _ -> [] in
      match Data_map.candidate f with
      | None -> None
      | Some name ->
        let apart g = g.name = name && not (Fragment.scalar_function f && Fragment.scalar_function g) in
        if List.exists apart (before functions) then Some name else None in
    let links f =
      let rules = List.map (fun (_, r) -> r.predicate) f.rules in
      match maps_to f with
      | Some name -> List.filter (( <> ) name) (links { f with rules = [] }) @ rules
      | None -> links f in
    let needing = needing ~kept:(kept alone) layouts functions in
    let needs f = List.memq f needing || List.memq f own in
    let native = connected ~links functions (List.map (fun f -> f.name) (List.filter needs functions)) in
    let crossing = List.filter_map (fun f -> Option.map (fun name -> f.name, name) (maps_to f)) functions in
    let crossing = List.filter (fun (_, name) -> not (List.mem name native)) crossing in
    let reason f =
      let within t = match t with Data (_, args) | Tuple args -> List.exists (Fragment.exists_type Fragment.native) args | _ -> false in
      if List.exists (fun t -> within (Fragment.element t)) (f.output :: f.inputs) then
        "keep arrays, strings and characters out of options, tuples and other data"
      else if List.exists (function Arrow parts -> List.for_all (Layouts.supported layouts) parts | _ -> false) f.inputs then
        "a function that is an argument can't return integers here, because nothing says how large they are"
      else "keep functions on this type apart from integer arithmetic, exceptions and loops" in
    let machine f =
      if List.mem f.name native && Equality.own f then
        Issue.unsupported ~file f.span "Vox can't compare values of a type that contains itself next to integer arithmetic yet. Write a recursive function for it";
      List.mem f.name native
      && (List.mem_assoc f.name crossing || supported layouts f
          || Issue.unsupported ~file f.span "%s" (reason f)) in
    let machine = List.filter machine functions in
    let with_records = List.filter (fun f -> (not (List.mem_assoc f.name crossing)) && Layouts.used layouts f <> []) machine in
    if with_records <> [] then
      Fields.check ~file (List.map (fun d -> Data_type d) (List.concat layouts) @ List.map (fun f -> Function_def f) with_records);
    let data = function Function_def f -> not (List.mem f.name native) | Data_type _ -> true in
    let data = Conditions.prepare ~file (List.filter data declarations) in
    let map f =
      let resolve name =
        match List.find_opt (fun g -> g.name = name) (Program.functions data) with
        | Some g -> f.name, Data_map.resolve ~file f g
        | None -> Issue.unsupported ~file f.span "the mapped function must belong entirely to the data group" in
      Option.map resolve (List.assoc_opt f.name crossing) in
    { machine; data; maps = List.filter_map map machine }
  end
