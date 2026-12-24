open Program

(* The same program in terms that AnTT can take. *)
let spelled ~file declarations =
  let fields = function Function_def f -> Function_def (Record_match.func f) | d -> d in
  Nested.declarations ~file (Names.distinct (List.map fields (Shared.declarations declarations)))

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

(* Blocks of declarations, each with its text. The functions that compare values come before
   their first use. *)
let define context ?(taken = []) declarations =
  let file = context.Equations.file in
  let claims = List.concat_map (fun f -> [ Splits.claim f; "Goal_" ^ f.name ]) (Splits.marked declarations) in
  let declare = Names.checker ~file ~taken:(Names.reserved @ claims @ taken) in
  Fields.check ~file declarations;
  let domains = Splits.enumerations declarations in
  List.iter declare declarations;
  let definitions fs =
    let before = context.compared in
    let own = Equations.functions context fs in
    let gates = List.filter_map (fun (f : func) -> f.gate) fs in
    let part = String.concat "\n\n" (own :: List.map (fun gate -> Equations.functions context [ gate ]) gates) in
    let needed = Equations.Names.elements (Equations.Names.diff context.compared before) in
    List.map (fun family -> Splits.compare family (List.assoc family domains)) needed @ [ part ] in
  let block ds =
    match data_types ds with
    | [] -> ds, definitions (functions ds)
    | types -> ds, [ Blocks.write (List.map Equations.data types) ] in
  List.map block (Blocks.sort ~name:Interface.key ~needs:Imported.needs declarations)

(* The import lines, and the code with the general definitions that it needs. *)
let complete ?(imported = []) parts =
  let body = String.concat "\n\n" parts in
  let body = String.concat "\n\n" (Spelling.support body @ [ body ]) in
  (* The machine library imports these two under other names. *)
  let body = if List.mem "some₀" imported then Text.map_tokens (function "some" -> "some₀" | "none" -> "none₀" | t -> t) body else body in
  Spelling.imports ~except:imported body, body

(* What proves the marked functions, unless the author does. [define] writes a function. *)
let proofs ?symbolic ~file ~budget ~manual ~define context declarations =
  let own = functions declarations and types = data_types declarations in
  let block name = List.find (List.exists (fun (g : func) -> g.name = name)) (Splits.blocks own) in
  let kin = Splits.kin declarations in
  let types name = List.filter (fun d -> List.mem d.data_name (Option.value (List.assoc_opt name kin) ~default:[])) types in
  let indices = Splits.inductions declarations kin in
  let companions f = match List.assoc_opt f.name indices with
    | Some index when not (List.mem f.name manual) -> Companions.find ~types ~block ~functions:own f index
    | _ -> [] in
  let marked = List.map (fun f -> f, companions f) (Splits.marked declarations) in
  let added = List.concat_map (fun (_, others) -> List.map (fun (c : Companions.t) -> Function_def c.func) others) marked in
  let rows = Splits.prover ?symbolic ~file ~budget ~manual (declarations @ added) in
  (* With only a few values, every case computes. *)
  let domains = Splits.enumerations declarations in
  let finite f = List.for_all (function Data (name, []) -> name = "bool" || List.mem_assoc name domains | _ -> false) f.inputs in
  let known =
    let lacking = Collects.lacking own in
    let all = own @ lacking in
    let every laws = List.concat_map laws all in
    (* The definition of a function that the module lacks comes with its first law. *)
    let append_rules (f : func) =
      match Rewriting.append_rules f with
      | (rule, text) :: rest when List.memq f lacking -> (rule, define f ^ "\n\n" ^ text) :: rest
      | laws -> laws in
    Joins.twins ~functions:own @ every append_rules @ every (Joins.lifts ~functions:all) @ every (Joins.rules ~functions:all ~types:(data_types declarations))
    @ every (Collects.rules ~functions:all ~types:(data_types declarations)) @ every (Flags.rules ~functions:all ~types:(data_types declarations) ~define) in
  let proved = List.filter (fun f -> f.check <> None && not (List.mem f.name manual)) (List.map fst marked) in
  (* The properties before [f] that can be rules in its proof. *)
  let rules_for f =
    let rec before = function g :: rest when g != f -> g :: before rest | _ -> [] in
    let rule g = Option.map (fun rule -> g, rule) (Rewriting.rule ~equation:(Induction.equation g.name) ~given:(Premises.given g.name) g) in
    let rules = List.filter_map rule (before proved) in
    let fits = Rewriting.relevant ~functions:own (List.map fst known @ List.map snd rules) f in
    fits, List.map fst (List.filter (fun (_, rule) -> List.memq rule fits) rules) in
  let rules = List.map (fun (f, _) -> f, if f.check = None || finite f then [], [] else rules_for f) marked in
  let used f = List.exists (fun (_, (_, from)) -> List.memq f from) rules in
  let prove (f, others) =
    let functions = context.Equations.functions in
    let claimed = List.map (fun (c : Companions.t) -> c.ty) others in
    match rows ~claimed f with
    | None -> { Induction.text = [ (goal ~functions f).statement ]; compares = None }
    | Some mine ->
      let whole = Option.map (List.nth f.inputs) (List.assoc_opt f.name indices) in
      let others = List.map (fun (c : Companions.t) -> { Induction.func = c.func; whole = Some c.ty; rows = Option.get (rows ~claimed:(Option.to_list whole @ claimed) c.func);
                                                                order = Splits.preferred ~functions:own c.func }) others in
      Induction.prove ~name:(Splits.claim f) ~statement:(predicate ~functions f ~explicit:false) ~declare:define
        ~rules:(fst (List.assq f rules)) ~used:(used f)
        ({ func = f; whole; rows = mine; order = Splits.preferred ~functions:own f } :: others) in
  let needed (rule, _) = List.exists (fun (_, (fits, _)) -> List.memq rule fits) rules in
  { Induction.text = List.map snd (List.filter needed known); compares = None } :: List.map prove marked

(* [budget] is how many cases are left for proofs. A module that also computes with machine
   integers has names of its own in [taken], and imports [imported] already. *)
let sections ?symbolic ?taken ?imported ~file ~budget ~manual declarations =
  let context = Equations.context ~file [] in
  let definitions = List.concat_map snd (define context ?taken declarations) in
  let domains = Splits.enumerations declarations in
  let before = context.compared in
  let proofs = proofs ?symbolic ~file ~budget ~manual ~define:(fun f -> Equations.functions context [ f ]) context declarations in
  let text = List.concat_map (fun (p : Induction.proof) -> p.text) proofs in
  let needed = Equations.Names.elements (Equations.Names.diff context.compared before) in
  let compared = List.map (fun family -> Splits.compare family (List.assoc family domains)) needed in
  let families = List.sort_uniq compare (List.filter_map (fun (p : Induction.proof) -> p.compares) proofs) in
  let support = Induction.support ~functions:(functions declarations) ~domains families in
  let laws = if List.exists (fun text -> List.exists (fun name -> Text.contains name text) Induction.[ laws; swap "&&"; swap "||" ]) text then [ Induction.laws_code ~compared:(List.exists (Text.contains (Splits.equality "bool")) (definitions @ compared)) ] else [] in
  let logic = if List.exists (Text.contains Premises.logic) text then [ Premises.logic_code ] else [] in
  complete ?imported (definitions @ compared @ support @ laws @ logic @ text)

let text (imports, body) = String.concat "\n\n" (List.filter (( <> ) "") [ imports; body ]) ^ "\n"

(* A module that receives the functions of its library as arguments. Its own types don't depend
   on them. *)
let client ~file ~(operations : func list) declarations =
  let context = Equations.context ~file (List.map (fun (f : func) -> f.name) operations) in
  let types, functions = List.partition (fun (ds, _) -> data_types ds <> []) (define context declarations) in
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

let translate ?allow_empty ~file ~laws ~budget ~required source =
  let declarations = spelled ~file source in
  let manual = Laws.manual (Option.value laws ~default:"") in
  let code = text (sections ~file ~budget ~manual declarations) in
  let targets = Laws.targets ?allow_empty ~file:(Laws.file file) ~generated:(generated declarations) ~required laws declarations in
  { Proof.files = [ "Code.antt", code; "Lib.antt", Laws.main_module laws ]; targets;
    audit = Audit.data declarations targets; instead = None;
    contents = { (Proof.plain source) with written = written ~manual declarations } }

(* The same cases as in a generated proof, for the author to fill in. *)
let split ~file ~budget declarations f =
  let declarations = spelled ~file declarations in
  let f = List.find (fun g -> g.name = f.name) (functions declarations) in
  let rows = Option.get (Splits.prover ~file ~budget ~manual:[] declarations f) in
  let label = "proof_" ^ f.name in
  let head = String.concat " " (label :: Spelling.parameters f.arity) in
  let line row =
    let proof = match Induction.direct ~head:(fun _ -> head) (Splits.preferred ~functions:(functions declarations) f) row with [] -> "refl" | calls -> "Prim.simp " ^ Induction.list calls in
    Printf.sprintf "%s = ?  -- Try %s" (String.concat " " (head :: Induction.texts row)) proof in
  let body = String.concat "\n" (Printf.sprintf "%s : Code.Goal_%s" label f.name :: List.map line rows) in
  let tokens = Text.tokens body in
  let tags = List.concat_map (fun d -> List.map (fun v -> v.variant) d.variants) (data_types declarations) in
  let used = List.filter (Hashtbl.mem tokens) tags in
  let own = if used = [] then [] else [ "from Code use " ^ String.concat ", " used ] in
  String.concat "\n" (Spelling.imports body :: own @ [ ""; "-- Unchecked suggestions. Replace each ? with a proof."; body; "" ])
