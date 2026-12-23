(* The interface that a library shows its callers, as an AnTT module of its own. It repeats the
   definitions that they may see and states the promises. A private edit leaves all of it alone. *)
open Program

type t = {
  library : Resolved.library;
  shown : Resolved.definition list;
  promises : Resolved.definition list;
}

let nodes (d : Resolved.definition) =
  let rec visit (e : Resolved.expr) = e :: List.concat_map visit (Resolved.children e) in
  List.concat_map visit (Resolved.parts d.body)

(* Start at the public names and the rules, then follow each visible call. *)
let make (library : Resolved.library) =
  let definitions = List.map snd library.definitions in
  let promises = List.filter (Promise.promised library) definitions in
  let start (d : Resolved.definition) =
    if List.memq d promises then List.filter_map (fun kind -> Option.map (fun r -> r.predicate) (rule kind d.func)) [ Requires; Ensures ]
    else
      match d.body with
      | Compute _ when d.func.public && not (Fragment.array d.func.output) -> [ d.func.name ]
      | _ -> [] in
  let calls (e : Resolved.expr) =
    match e.node with
    | Call { callee; guard; library = None; _ } ->
      List.map (fun (d : Resolved.definition) -> d.func.name) (callee :: Option.to_list guard)
    | _ -> [] in
  let rec reach found = function
    | [] -> found
    | name :: rest when List.mem name found -> reach found rest
    | name :: rest ->
      let next = List.concat_map calls (nodes (List.assoc name library.definitions)) in
      reach (name :: found) (next @ rest) in
  let names = reach [] (List.concat_map start definitions) in
  { library; promises; shown = List.filter (fun (d : Resolved.definition) -> List.mem d.func.name names) definitions }

(* The libraries whose interfaces this one mentions. *)
let below t =
  let promise (d : Resolved.definition) = (Promise.of_library t.library d).needs in
  let given = List.concat_map (fun (d : Resolved.definition) -> d.given) t.shown @ List.concat_map promise t.promises in
  let called (e : Resolved.expr) = match e.node with Call { library = Some l; _ } -> Some l.library | _ -> None in
  let called = List.concat_map (fun d -> List.filter_map called (nodes d)) t.shown in
  let units = List.map (fun (p : Promise.t) -> p.unit_name) given @ called in
  List.filter (fun (l : Resolved.library) -> List.mem l.library units) t.library.below

(* The interfaces that are needed to state these, each after those that it mentions. *)
let closure libraries =
  let rec add found (l : Resolved.library) =
    if List.exists (fun t -> t.library.library = l.library) found then found
    else let t = make l in List.fold_left add found (below t) @ [ t ] in
  List.fold_left add [] libraries

(* These first, then those further down that their interfaces need. *)
let reachable (libraries : Resolved.library list) =
  let direct (l : Resolved.library) = List.exists (fun (d : Resolved.library) -> d.library = l.library) libraries in
  libraries @ List.filter (fun l -> not (direct l)) (List.map (fun t -> t.library) (closure libraries))

let uses test t = List.exists (fun d -> List.exists (fun (e : Resolved.expr) -> test e.node) (nodes d)) t.shown

let options t =
  let optional (d : Resolved.definition) = List.exists (fun t -> Fragment.option (Fragment.element t)) d.func.inputs in
  List.exists optional (t.promises @ t.shown) || List.exists (fun d -> List.exists Resolved.options (nodes d)) t.shown

let tuple = function Tuple _ -> true | _ -> false
let tuples t = List.exists (fun (d : Resolved.definition) -> Fragment.mentions tuple d.func) (t.promises @ t.shown)

let products = uses (function Scale _ -> true | _ -> false)
let quotients = uses (function Divide _ -> true | _ -> false)

(* Every rule states the exact limits of the machine, even if its proof doesn't need them. *)
let numbers t = t.promises <> [] || List.exists (fun (d : Resolved.definition) -> d.linear) t.shown

let characters (d : Resolved.definition) = Fragment.mentions (fun t -> t = char || t = string) d.func

let literals t =
  let literal (e : Resolved.expr) =
    match e.node with
    | Integer n when Z.gt (Z.abs n) Z.one -> Some n
    | Scale { factor; _ } -> Some factor
    | _ -> None in
  let characters d = if characters d then [ Z.of_int 255 ] else [] in
  List.concat_map (fun d -> List.filter_map literal (nodes d)) t.shown @ List.concat_map characters (t.shown @ t.promises)

(* The text *)

let shape (f : func) =
  let types = List.map (Printf.sprintf "(%s : Type 0)") (Spelling.parameters f.arity) in
  let inputs = types @ [ "ℤ"; "ℤ" ] @ List.map Spelling.ty f.inputs in
  Printf.sprintf "abbrev pub Shape₀%s : Type 1\nShape₀%s =\n  %s → Checked.Program %s" f.name f.name
    (String.concat " → " inputs) (Spelling.ty f.output)

(* Its premises are those of the library's own theorem about the function. *)
let rule t (d : Resolved.definition) =
  let name = d.func.name and goal = Goal.contract t.library d.func.name in
  let given = (Promise.of_library t.library d).needs in
  let types = List.map (Printf.sprintf "(%s : Type 0)") goal.parameters in
  let call = String.concat " " (("call₀" :: goal.parameters) @ [ Target.low; Target.high ] @ goal.arguments) in
  let condition = Option.value goal.condition ~default:"(Machine.value true)" in
  let functions = List.map (fun (x, ty) -> Printf.sprintf "(%s : %s)" x ty) (Promise.functions given) in
  let head = String.concat " → " (functions @ [ "Shape₀" ^ name; "Type 1" ]) in
  let kept = Printf.sprintf "Promise.Kept %s %s %s (%s).0" condition goal.safe (Option.get goal.ensured) call in
  Printf.sprintf "abbrev pub Rule₀%s : %s\n%s =\n  %s" name head
    (String.concat " " ((("Rule₀" ^ name) :: Promise.values given) @ [ "call₀" ]))
    (String.concat " →\n  " (types @ Goal.premises goal @ [ kept ]))

(* Import what the text uses. The kernels complain about every other import. *)
let header t text =
  let words = List.sort_uniq compare (Str.split (Str.regexp "[][ \n\t(){},]+") text) in
  let prefix word = Option.map (String.sub word 0) (String.index_opt word '.') in
  let prefixes = List.sort_uniq compare (List.filter_map prefix words) in
  let used name = List.mem name words || List.mem name prefixes in
  let support = [ "Machine"; "Checked"; "Promise"; "Quotient"; "Choice"; "Tuple"; "Digits"; "Product"; "Characters" ] in
  let code = List.filter_map (fun name -> if List.mem name prefixes then Some ("use vox.Code." ^ name) else None) support in
  let interface (l : Resolved.library) =
    let name = Promise.interface l.library in
    if List.mem name prefixes then Some ("use vox.Interface." ^ name) else None in
  let names =
    [ "Bool", [ "Bool"; "false"; "true" ]; "Int", [ "ℤ"; "pos as pos₀"; "suc_ℤ"; "pred_ℤ" ];
      "Nat", [ "zero as zero₀"; "suc as suc₀" ]; "Path", [ "◌≡◌"; "refl" ];
      "Option", [ "Option"; "none as none₀"; "some as some₀" ] ] in
  let spelled name =
    let last = List.hd (List.rev (String.split_on_char ' ' name)) in
    used (String.concat "" (Str.split (Str.regexp_string "◌") last)) in
  let line (source, names) =
    match List.filter spelled names with
    | [] -> None
    | names -> Some (Printf.sprintf "from std.%s use %s" source (String.concat ", " names)) in
  String.concat "\n" (code @ List.filter_map interface (reachable (below t)) @ List.filter_map line names)

let text t =
  let show = Model.func ~place:Interface_file ~checked:true in
  let promise (d : Resolved.definition) = [ shape d.func; rule t d ] in
  let body = String.concat "\n\n" (List.map show t.shown @ List.concat_map promise t.promises) ^ "\n" in
  header t body ^ "\n\n" ^ body

(* One file for each library, with the same text for the library and for every caller. *)
let files surfaces =
  let name t = t.library.library in
  if surfaces = [] then []
  else
    let import t = Printf.sprintf "pub mod %s\n" (Promise.interface (name t)) in
    ("Interface.antt", String.concat "" (List.map import surfaces))
    :: List.map (fun t -> Promise.path (name t), text t) surfaces

(* Turn the library's proof about a function into the rule that its callers assume. This goes
   after the author's own proofs in Lib.antt, so it cannot import anything. [theorem] is the
   proof that Vox found, and there is none if the author wrote it. *)
let kept t (d : Resolved.definition) (theorem : Goal.t option) =
  let f = d.func and goal = Goal.contract t.library d.func.name in
  let own = Promise.of_library t.library d in
  let run = Model.run f.name in
  let subject = String.concat " " (Spelling.instance ("Code." ^ run) goal.parameters :: Promise.values d.given) in
  let subject = List.fold_right (fun a body -> Printf.sprintf "λ %s. %s" a body) goal.parameters subject in
  let context = Promise.assumptions d.context in
  let types = List.map (fun (x, ty) -> Printf.sprintf "(%s : Interface.%s)" x ty) context in
  let rest = List.filteri (fun i _ -> i >= goal.assumed) goal.binders in
  let binders = List.map fst context @ goal.parameters @ rest in
  let arguments = Target.low :: Target.high :: goal.arguments in
  let applied head given = Printf.sprintf "(%s)" (String.concat " " (head :: Promise.values given @ arguments)) in
  let test kind =
    let predicate r = applied ("Code." ^ Model.run r.predicate) (List.assoc r.predicate t.library.definitions).given in
    Option.map predicate (Program.rule kind f) in
  let program = applied (Spelling.instance ("Code." ^ run) goal.parameters) d.given in
  let evidence =
    match theorem with
    | None -> Text.app ("proof_" ^ f.name) (goal.parameters @ goal.binders)
    | Some found ->
      if found.required <> [] then failwith "an offered contract must state the exact limits";
      let limits = List.map (fun (name, proof) -> proof, List.assoc name goal.limits) found.limits in
      let term x = Option.value (List.assoc_opt x limits) ~default:x in
      Text.app (Spelling.instance ("Code." ^ found.name) found.parameters) (List.map term found.binders) in
  Printf.sprintf "pub keeps_%s : %s\n%s =\n  Code.Promise.keep %s %s %s %s" f.name
    (String.concat " → " (types @ [ Printf.sprintf "Interface.%s" (Promise.rule own (Printf.sprintf "(%s)" subject)) ]))
    (String.concat " " (("keeps_" ^ f.name) :: binders))
    (Option.value (test Requires) ~default:"Code.Promise.always") (Option.get (test Ensures)) program evidence
