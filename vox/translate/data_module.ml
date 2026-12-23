open Program

(* The statement of a claim. The author's proof takes the types as arguments. *)
let predicate ~functions f ~explicit =
  let variables = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs in
  let parameter = Printf.sprintf (if explicit then "(%s : Type 0)" else "{%s : Type 0}") in
  let input name ty = Printf.sprintf "(%s : %s)" name (Spelling.ty ty) in
  let binders = List.map parameter (Spelling.parameters f.arity) @ List.map2 input variables f.inputs in
  let head ?types name =
    let arity = match Hashtbl.find_opt functions name with Some known -> known.arity | None -> f.arity in
    Spelling.instance name (match types with Some types -> List.map Spelling.ty types | None -> Spelling.parameters arity) in
  String.concat " → " (binders @ [ Splits.application f ~head variables ^ " ≡ true" ])

let goal ~functions f =
  let label = "Goal_" ^ f.name in
  let statement = Printf.sprintf "abbrev pub %s : Type %d\n%s = %s" label (min f.arity 1) label (predicate ~functions f ~explicit:true) in
  Draft.make ~name:f.name ~arguments:(Spelling.parameters f.arity @ List.mapi (fun i _ -> Text.indexed "p" i) f.inputs) statement

(* One equation for each row of cases, and what should prove it. The author's proof takes the
   types as arguments. *)
let clauses f rows name ~explicit =
  let types = Spelling.parameters f.arity in
  let generic = if explicit then String.concat " " (name :: types) else Spelling.instance name types in
  let line row =
    let texts = List.map Splits.text row in
    let recursive = List.find_index (function Splits.Induction _ -> true | Value _ -> false) row in
    let children = match recursive with
      | Some i -> (match List.nth row i with Splits.Induction { children; _ } -> children | Value _ -> [])
      | None -> [] in
    let left head = String.concat " " (head :: texts) in
    let plain = if explicit then generic else name in
    let call child = Text.app generic (List.mapi (fun i t -> if Some i = recursive then child else t) texts) in
    match List.map call children with
    | [] -> left plain, "refl"
    | [ one ] -> left generic, "Prim.simp " ^ one
    | calls -> left generic, "Prim.simp " ^ Text.product calls in
  List.map line rows

let proof ~functions f rows =
  let name = Splits.claim f in
  let line (left, right) = left ^ " = " ^ right in
  String.concat "\n"
    (Printf.sprintf "pub %s : %s" name (predicate ~functions f ~explicit:false) :: List.map line (clauses f rows name ~explicit:false))

(* Each declaration with its equations. Those that compare values come before their first use. *)
let define context ?(taken = []) declarations =
  let file = context.Equations.file in
  let claims = List.concat_map (fun f -> [ Splits.claim f; "Goal_" ^ f.name ]) (Splits.marked declarations) in
  let declare = Names.checker ~file ~taken:(Names.reserved @ claims @ taken) in
  Records.check ~file declarations;
  let domains = Splits.enumerations declarations in
  let definition d =
    declare d;
    match d with
    | Data_type d -> [ Equations.data d ]
    | Function_def f ->
      let before = context.compared in
      let define f = Hashtbl.replace context.functions f.name f; Equations.func context f in
      let own = define f in
      let part = String.concat "\n\n" (own :: List.map define (Option.to_list f.gate)) in
      let needed = Equations.Names.elements (Equations.Names.diff context.compared before) in
      List.map (fun family -> Splits.compare family (List.assoc family domains)) needed @ [ part ] in
  List.map (fun d -> d, definition d) declarations

(* The import lines, and the code with the general definitions that it needs. *)
let complete ?(imported = []) parts =
  let body = String.concat "\n\n" parts in
  let body = String.concat "\n\n" (Spelling.support body @ [ body ]) in
  (* The machine library imports these two under other names. *)
  let body = if List.mem "some₀" imported then Text.map_tokens (function "some" -> "some₀" | "none" -> "none₀" | t -> t) body else body in
  Spelling.imports ~except:imported body, body

(* [budget] is how many cases are left for proofs. A module that also computes with machine
   integers has names of its own in [taken], and imports [imported] already. *)
let sections ?symbolic ?taken ?imported ~file ~budget ~manual declarations =
  let context = Equations.context ~file [] in
  let definitions = List.concat_map snd (define context ?taken declarations) in
  let functions = context.functions in
  let prove = Splits.prover ?symbolic ~file ~budget ~manual declarations in
  let prove f = match prove f with None -> (goal ~functions f).statement | Some rows -> proof ~functions f rows in
  complete ?imported (definitions @ List.map prove (Splits.marked declarations))

let text (imports, body) = String.concat "\n\n" (List.filter (( <> ) "") [ imports; body ]) ^ "\n"

(* A module that receives the functions of its library as arguments. Its own types don't depend
   on them. *)
let client ~file ~(operations : func list) declarations =
  let context = Equations.context ~file (List.map (fun (f : func) -> f.name) operations) in
  let types, functions = List.partition (function Data_type _, _ -> true | _ -> false) (define context declarations) in
  let parts found = List.concat_map snd found in
  let indent line = if String.trim line = "" then line else "  " ^ line in
  let block = String.split_on_char '\n' (String.concat "\n\n" (parts functions)) |> List.map indent |> String.concat "\n" in
  let argument i f = Printf.sprintf "(%s : %s)" (Equations.operation i) (Equations.arrow f) in
  let header = Printf.sprintf "mod _ %s where\n" (String.concat " " (List.mapi argument operations)) in
  text (complete (parts types @ [ header ^ block ]))

(* The goals of the author's proofs. *)
let written ~manual declarations =
  let functions = Hashtbl.create 16 in
  List.iter (fun f -> Hashtbl.replace functions f.name f) (Program.functions declarations);
  let goal f = if List.mem f.name manual then Some ("proof_" ^ f.name, goal ~functions f) else None in
  List.filter_map goal (Splits.marked declarations)

let generated declarations = List.map (fun f -> "Code." ^ Splits.claim f, f.name) (Splits.marked declarations)

let translate ?allow_empty ~file ~laws ~budget ~required declarations =
  let manual = Laws.manual (Option.value laws ~default:"") in
  let code = text (sections ~file ~budget ~manual declarations) in
  let targets = Laws.targets ?allow_empty ~file:(Laws.file file) ~generated:(generated declarations) ~required laws declarations in
  { Proof.files = [ "Code.antt", code; "Lib.antt", Laws.main_module laws ]; targets;
    audit = Audit.data declarations targets;
    contents = { (Proof.plain declarations) with written = written ~manual declarations } }

(* The same cases as in a generated proof, for the author to fill in. *)
let split ~file ~budget declarations f =
  let rows = Option.get (Splits.prover ~file ~budget ~manual:[] declarations f) in
  let label = "proof_" ^ f.name in
  let line (left, right) = Printf.sprintf "%s = ?  -- Try %s" left right in
  let body = String.concat "\n" (Printf.sprintf "%s : Code.Goal_%s" label f.name :: List.map line (clauses f rows label ~explicit:true)) in
  let tokens = Text.tokens body in
  let tags = List.concat_map (fun d -> List.map (fun v -> v.variant) d.variants) (data_types declarations) in
  let used = List.filter (Hashtbl.mem tokens) tags in
  let own = if used = [] then [] else [ "from Code use " ^ String.concat ", " used ] in
  String.concat "\n" (Spelling.imports body :: own @ [ ""; "-- Unchecked suggestions. Replace each ? with a proof."; body; "" ])
