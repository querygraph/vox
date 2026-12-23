open Program

(* The statement of a claim. The author's proof takes the types as arguments. *)
let predicate ~functions f ~explicit =
  let variables = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs in
  let parameter = Printf.sprintf (if explicit then "(%s : Type 0)" else "{%s : Type 0}") in
  let input name ty = Printf.sprintf "(%s : %s)" name (Spelling.ty ty) in
  let binders = List.map parameter (Spelling.parameters f.arity) @ List.map2 input variables f.inputs in
  let head name = Spelling.generic (Hashtbl.find functions name) in
  let head name = if Hashtbl.mem functions name then head name else Spelling.instance name (Spelling.parameters f.arity) in
  String.concat " → " (binders @ [ Splits.application f ~head variables ^ " ≡ true" ])

let goal ~functions f =
  let label = "Goal_" ^ f.name in
  Printf.sprintf "abbrev pub %s : Type %d\n%s = %s" label (min f.arity 1) label (predicate ~functions f ~explicit:true)

let proof ~functions f rows =
  let name = Splits.claim f in
  let generic = Spelling.instance name (Spelling.parameters f.arity) in
  let line row =
    let texts = List.map Splits.text row in
    let recursive = List.find_index (function Splits.Induction _ -> true | Value _ -> false) row in
    let children = match recursive with
      | Some i -> (match List.nth row i with Splits.Induction { children; _ } -> children | Value _ -> [])
      | None -> [] in
    let left head = String.concat " " (head :: texts) in
    let call child = Text.app generic (List.mapi (fun i t -> if Some i = recursive then child else t) texts) in
    match List.map call children with
    | [] -> left name ^ " = refl"
    | [ one ] -> Printf.sprintf "%s = Prim.simp %s" (left generic) one
    | calls -> Printf.sprintf "%s = Prim.simp %s" (left generic) (Text.product calls) in
  String.concat "\n" (Printf.sprintf "pub %s : %s" name (predicate ~functions f ~explicit:false) :: List.map line rows)

(* The import lines and the definitions. [budget] is how many cases are left for proofs. A module that also computes with machine integers
   has names of its own in [taken], and imports [imported] already. *)
let sections ?(taken = []) ?(imported = []) ~file ~budget ~manual declarations =
  let context = { Equations.file; functions = Hashtbl.create 16; compared = Equations.Names.empty } in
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
  let definitions = List.concat_map definition declarations in
  let functions = context.functions in
  let prove (f, rows) = match rows with None -> goal ~functions f | Some rows -> proof ~functions f rows in
  let proofs = List.map prove (Splits.proofs ~file ~budget ~manual declarations) in
  let body = String.concat "\n\n" (definitions @ proofs) in
  let body = String.concat "\n\n" (Spelling.support body @ [ body ]) in
  (* The machine library imports these two under other names. *)
  let body = if List.mem "some₀" imported then Text.map_tokens (function "some" -> "some₀" | "none" -> "none₀" | t -> t) body else body in
  Spelling.imports ~except:imported body, body

let code ~file ~cases ~manual declarations =
  let imports, body = sections ~file ~budget:(ref cases) ~manual declarations in
  String.concat "\n\n" (List.filter (( <> ) "") [ imports; body ]) ^ "\n"

let generated declarations = List.map (fun f -> "Code." ^ Splits.claim f, f.name) (Splits.marked declarations)

let translate ~file ~laws ~cases ~required declarations =
  let declarations = Interface.bind ~file ~machine:false declarations |> Conditions.prepare ~file in
  let manual = Laws.manual (Option.value laws ~default:"") in
  let code = code ~file ~cases ~manual declarations in
  let law_file = Filename.remove_extension file ^ ".antt" in
  let targets = Laws.targets ~file:law_file ~generated:(generated declarations) ~required laws declarations in
  [ "Code.antt", code; "Lib.antt", Laws.main_module laws ], targets
