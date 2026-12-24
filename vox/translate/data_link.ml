(* A module and its library of plain data, which are checked in the same run. *)
open Program

type t = {
  file : string;
  report : Decode.report;
  declarations : declaration list;
  laws : string option;
  required : (string * (string * Issue.span)) list;  (* The laws that the signature promises. *)
}

(* The author's AnTT goes next to the code of the library. *)
let main laws = "pub mod Code\n" ^ Option.value laws ~default:""

let from_library ty = Fragment.exists_type (function Data (name, _) -> String.contains name '.' | _ -> false) ty

(* The module takes the functions of the library as arguments, so its proofs can only use the
   laws in the library's signature. Another file applies it to the real functions. *)
let abstract ~budget client library =
  let supported { file; declarations; _ } =
    let check f =
      if List.exists from_library (f.output :: f.inputs) then
        Issue.unsupported ~file f.span "use imported data families at a direct parallel map";
      if List.exists (function Arrow _ -> true | _ -> false) f.inputs then
        Issue.unsupported ~file f.span "keep higher-order functions in a single module without --using" in
    List.iter check (functions declarations) in
  List.iter supported [ client; library ];
  let provider =
    Data_module.(text (sections ~symbolic:false ~file:library.file ~budget ~manual:[] library.declarations)) in
  let operations = Links.(operations ~file:client.file ~whole:(monomorphic ~file:client.file) client.report library.report) in
  let code = Data_module.client ~file:client.file ~operations client.declarations in
  let claims ?allow_empty m =
    let generated = Data_module.generated m.declarations in
    Laws.targets ~replace:false ?allow_empty ~file:(Laws.file m.file) ~generated ~required:m.required m.laws m.declarations in
  let supplied = claims ~allow_empty:true library in
  let requested = claims client in
  let actual = List.map (fun (f : func) -> "Provider.Code." ^ f.name) operations in
  let laws = List.filter_map (fun (f : func) -> Option.map (fun _ -> "Provider.law_" ^ f.name) f.law) operations in
  let words = String.concat " " in
  let rec ty = function
    | Data (name, []) when not (List.mem_assoc name Spelling.types) -> "Client." ^ name
    | Data (name, args) ->
      let name = Option.value (List.assoc_opt name Spelling.types) ~default:("Client." ^ name) in
      Text.app name (List.map ty args)
    | Tuple parts -> Text.parens " × " (List.map ty parts)
    | (Param _ | Arrow _ | Capability _) as t -> Spelling.ty t in
  (* The statement about the real functions, and the lines of its proof. *)
  let obligation f claim proof =
    if f.arity > 0 || f.output <> bool then
      Issue.unsupported ~file:client.file f.span "an instantiated law needs a monomorphic Boolean property";
    let names = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs in
    let inputs = List.map2 (fun x t -> Printf.sprintf "(%s : %s)" x (ty t)) names f.inputs in
    let applied = words ([ "Client." ^ f.name ] @ actual @ names) in
    String.concat "\n" (Printf.sprintf "%s : %s → %s ≡ true" claim (words inputs) applied :: proof) in
  let prove = Splits.prover ~symbolic:false ~file:client.file ~budget ~manual:[] client.declarations in
  let by_cases f =
    let claim = "check_" ^ f.name in
    let tag choice =
      match choice.Splits.text with "true" | "false" as tag -> tag | tag -> "Client." ^ tag in
    let line row = Printf.sprintf "%s %s = refl" claim (words (List.map tag row)) in
    let rows = Option.get (prove f) in
    obligation f claim (List.map line rows), [ "Link." ^ claim, "Client." ^ f.name ] in
  let by_law (claim, name) =
    let f = List.find (fun f -> f.name = name) (functions client.declarations) in
    let linked = "linked_" ^ name in
    let proof = Printf.sprintf "%s = Proof.law_%s %s" linked name (words (actual @ laws)) in
    obligation f linked [ proof ], [ "Proof." ^ claim, "Client." ^ name; "Link." ^ linked, "Client." ^ name ] in
  let checked = List.map by_cases (Splits.marked client.declarations) in
  let authored = List.filter (fun (claim, _) -> not (String.starts_with ~prefix:"Code." claim)) requested in
  let proved = if client.laws = None then [] else List.map by_law authored in
  let text = String.concat "\n\n" (List.map fst (checked @ proved)) in
  let proof = if client.laws = None then [] else [ "Proof" ] in
  let header = "mod Provider" :: List.map (( ^ ) "use vox.") ("Client" :: proof) @ [ Spelling.imports text ] in
  let root = List.map (( ^ ) "mod ") (("Client" :: proof) @ [ "Link" ]) in
  let targets =
    List.map (fun (claim, name) -> "Link.Provider." ^ claim, "Link.Provider.Code." ^ name) supplied
    @ List.concat_map snd (checked @ proved) in
  (* Each theorem has to be about the module applied to the real functions, in this order. *)
  let applied statements (claim, f) =
    let functions = List.map (Printf.sprintf "\"vox.Link.%s\"") actual in
    let statement = List.assoc ("Link." ^ claim) statements in
    let body = Audit.conclusion statement in
    let subject = Printf.sprintf "(\"vox.Client.%s\" %s " f.name (words functions) in
    if not (Text.contains subject body && Audit.(ends is_true) body) then
      failwith (claim ^ " does not specialize the captured operation");
    Audit.assumes claim (Statement.inputs ~namespace:"Client" f) statement in
  let sites =
    List.map (fun f -> "check_" ^ f.name, f) (Splits.marked client.declarations)
    @ (if client.laws = None then [] else List.map (fun (_, name) -> "linked_" ^ name, List.find (fun f -> f.name = name) (functions client.declarations)) authored) in
  let audit statements =
    Audit.data [] targets statements;
    List.iter (applied statements) sites in
  let files =
    [ "Client.antt", code;
      "Link.antt", String.concat "\n" header ^ "\n\n" ^ text ^ "\n";
      "Link/Provider.antt", main library.laws;
      "Link/Provider/Code.antt", provider;
      "Lib.antt", String.concat "\n" root ^ "\n" ]
    @ List.map (fun laws -> "Proof.antt", laws) (Option.to_list client.laws) in
  let contents = { (Proof.plain client.declarations) with provider = Some library.declarations; hypotheses = laws } in
  { Proof.files; targets; audit; contents; instead = None }

(* The library's part of the run. [selected] are the properties that a worker proves for every
   element, whether Vox or the author proved them here. *)
let provider ~budget ~selected { file; declarations; laws; required; _ } =
  let generated = Data_module.generated declarations in
  let targets = Laws.targets ~allow_empty:true ~file:(Laws.file file) ~generated ~required laws declarations in
  let manual = Laws.manual (Option.value laws ~default:"") in
  let functions = Hashtbl.create 16 in
  List.iter (fun f -> Hashtbl.replace functions f.name f) (Program.functions declarations);
  let properties = List.filter (fun f -> List.mem f.name selected && f.check <> None) (Program.functions declarations) in
  let goal f = if List.mem f.name manual then "" else "\n" ^ (Data_module.goal ~functions f).statement ^ "\n" in
  let witness f =
    let name = "witness₀" ^ f.name in
    let types = Spelling.parameters f.arity in
    let proof =
      if List.mem f.name manual then Printf.sprintf "%s = proof_%s" name f.name
      else
        Printf.sprintf "%s = %s" (String.concat " " (name :: types)) (Spelling.instance ("Code.check_" ^ f.name) types) in
    Printf.sprintf "\n\npub %s : Code.Goal_%s\n%s\n" name f.name proof in
  let code = Data_module.(text (sections ~file ~budget ~manual declarations)) in
  [ "Provider.antt", String.concat "" (main laws :: List.map witness properties);
    "Provider/Code.antt", String.concat "" (code :: List.map goal properties) ],
  targets,
  List.map (fun (claim, goal) -> "Provider." ^ claim, goal) (Data_module.written ~manual declarations)

(* Every function of the module applies one of the library to each element, in parallel. *)
let mapped ~budget client library =
  Machine_module.agree (Target.of_report client.report) (Target.of_report library.report);
  let unit_name = Links.unit_of library.file in
  ignore (Links.operations ~file:client.file ~whole:(fun _ _ -> ()) client.report library.report);
  let exported = match library.report.signature with Some s -> data_types s.declarations | None -> [] in
  let families = List.map (fun d -> d.data_name, unit_name ^ "." ^ d.data_name) exported in
  let known name args =
    match List.find_opt (fun d -> List.assoc d.data_name families = name) exported with
    | Some d -> d.data_arity = List.length args
    | None -> false in
  let foreign = function Data (name, args) -> String.contains name '.' && not (known name args) | _ -> false in
  let rec qualify = function
    | Data (name, args) -> Data (Option.value (List.assoc_opt name families) ~default:name, List.map qualify args)
    | Arrow parts -> Arrow (List.map qualify parts)
    | Tuple parts -> Tuple (List.map qualify parts)
    | (Param _ | Capability _) as t -> t in
  let file = client.file in
  let map d =
    let direct = match d with
      | Function_def f -> Option.map (fun name -> f, name) (Data_map.candidate ~imported:true f)
      | Data_type _ -> None in
    match direct with
    | None -> Issue.unsupported ~file (Interface.place d) "use a direct parallel map of an operation in the data library"
    | Some (f, name) ->
      if List.exists (Fragment.exists_type foreign) (f.inputs @ [ f.output ]) then
        Issue.contract ~file f.span "expected an exported type of %s with its full arguments" unit_name;
      let g = List.find (fun g -> g.name = name) (functions library.declarations) in
      let g = { g with inputs = List.map qualify g.inputs; output = qualify g.output } in
      f.name, Data_map.resolve ~imported:true ~file f g in
  let maps = List.map map client.declarations in
  let prove = Machine_module.read ~maps ~file client.report client.declarations in
  let checks (name, (m : Data_map.t)) =
    let worker = List.find (fun f -> f.name = name) (functions client.declarations) in
    if worker.check = None then None else Some m.func.name in
  let files, targets, written = provider ~budget ~selected:(List.filter_map checks maps) library in
  let own = prove ~laws:client.laws ~required:client.required ~budget in
  let root = function "Lib.antt", text -> "Lib.antt", "mod Provider\n" ^ text | file -> file in
  let audit statements =
    Proof.part "Provider." (Audit.data ~namespace:"Provider.Code" library.declarations targets) statements;
    own.audit (List.filter (fun (claim, _) -> not (Audit.starts "Provider." claim)) statements) in
  { Proof.files = files @ List.map root own.files; audit; instead = None;
    contents = { own.contents with provider = Some library.declarations; written = own.contents.written @ written };
    targets = List.map (fun (claim, name) -> "Provider." ^ claim, name) targets @ own.targets }
