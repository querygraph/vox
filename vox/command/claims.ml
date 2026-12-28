(* Named claims for a program that joins several verifiers, as Rat does. Its request lists functions
   and what to prove about them, and the folder of the answer has nothing in it that depends on the
   time or the place. So a replay is a new check that has to give the same folder. *)
open Vox_system
open Vox_build
open Vox_report
module J = Yojson.Safe.Util

(* {1 The request} *)

type claim = { name : string; kind : string; unit_name : string; source : string; symbol : string }
type operation = Check | Replay of string  (* The folder of an earlier answer. *)
type request = { operation : operation; root : string; target : string; claims : claim list }

let fail format = Printf.ksprintf failwith format

(* A path with [/] that stays inside the root, also through links. *)
let inside root path =
  let parts = String.split_on_char '/' path in
  if List.exists (fun part -> List.mem part [ ""; "."; ".." ]) parts then fail "expected a path inside the project, got %s" path;
  let full = Filename.concat root path in
  if not (Sys.file_exists full) then fail "missing %s" path;
  if Unix.realpath full <> Filename.concat (Unix.realpath root) path then fail "%s leads somewhere else by a link" path

let distinct what names =
  if List.mem "" names || List.compare_lengths (List.sort_uniq compare names) names <> 0 then fail "expected a different name for each %s" what

(* An unknown field could ask for something that Vox doesn't do. *)
let only names json =
  match List.find_opt (fun (name, _) -> not (List.mem name names)) (J.to_assoc json) with
  | Some (name, _) -> fail "unknown field %s in the request" name
  | None -> json

let request text =
  let json = only [ "format"; "engine"; "operation"; "root"; "target"; "units"; "claims"; "supplied"; "saved" ] (Yojson.Safe.from_string text) in
  let field name j = match J.member name j with `String s -> s | _ -> fail "expected a text for %s in the request" name in
  let items name = match J.member name json with `List (_ :: _ as l) -> l | _ -> fail "expected a list of %s in the request" name in
  if field "format" json <> "engine-request-1" then failwith "expected a request in the format engine-request-1";
  if field "engine" json <> "vox" then failwith "this request is for another engine";
  if J.member "supplied" json <> `List [] then failwith "Vox takes nothing from other engines";
  let operation = match field "operation" json with
    | "check" -> Check
    | "replay" -> Replay (field "saved" json)
    | other -> fail "expected check or replay, got %s" other in
  let root = field "root" json in
  let units = List.map (fun u -> field "name" (only [ "name"; "source"; "symbol" ] u), (field "source" u, field "symbol" u)) (items "units") in
  distinct "unit" (List.map fst units);
  List.iter (fun (_, (source, _)) -> inside root source) units;
  let claim c =
    let name = field "name" (only [ "name"; "kind"; "units" ] c) in
    match J.member "units" c with
    | `List [ `String unit_name ] ->
      (match List.assoc_opt unit_name units with
       | Some (source, symbol) -> { name; kind = field "kind" c; unit_name; source; symbol }
       | None -> fail "claim %s is about an unknown unit %s" name unit_name)
    | _ -> fail "expected one unit for claim %s" name in
  let claims = List.map claim (items "claims") in
  distinct "claim" (List.map (fun c -> c.name) claims);
  { operation; root; target = field "target" json; claims }

(* {1 One claim} *)

(* What there is to prove about a function follows from its rules. A contract includes that the
   function is safe. *)
let kind (f : Outline.found) =
  let has keys = List.exists (fun (key, _) -> List.mem key keys) f.rules in
  if has [ "check" ] then "property" else if has [ "ensures"; "ensures_each"; "same_as"; "first"; "test" ] then "contract" else "safety"

(* Where a file of a module is in the project. *)
let beside source name = match Filename.dirname source with "." -> name | folder -> folder ^ "/" ^ name

type input = { path : string; bytes : string option }  (* Without bytes, there is no such file. *)

(* Every file that this check reads, and those that it would read if they were there. *)
let inputs ~root source project sources =
  let of_module m = List.map (( ^ ) (Filename.remove_extension (Project.name m))) [ ".ml"; ".mli"; ".antt" ] in
  let own = List.map (fun name -> { path = beside source name; bytes = List.assoc_opt name sources })
      (List.concat_map of_module (Project.closure project @ [ project ])) in
  let plan = beside source Manifest.file in
  let full = Filename.concat root plan in
  own @ [ { path = plan; bytes = (if Sys.file_exists full then Some (Compiler.read_file full) else None) } ]

(* The names of the machine that others use. *)
let target (compiler : Compiler.t) =
  let field = Compiler.field compiler.config in
  let known names name = Option.value (List.assoc_opt name names) ~default:name in
  known [ "amd64", "x86_64"; "arm64", "aarch64" ] (field "architecture") ^ "-" ^ known [ "macosx", "macos" ] (field "system")

type tool = { root : string; files : string list }

(* The compiler, and the interfaces of its library that the module imports. *)
let toolchain (compiler : Compiler.t) reports =
  let root = Filename.dirname (Filename.dirname compiler.path) in
  let interface (name, _) =
    let path = Filename.concat compiler.standard_library (String.uncapitalize_ascii name ^ ".cmi") in
    if Sys.file_exists path then Some path else None in
  let local path =
    match Functions.after (root ^ "/") path with Some path -> path | None -> fail "the compiler's files are in several places" in
  let library report = match J.member "libraries" report with `List l -> l | _ -> [] in
  let reports = reports @ List.concat_map library reports in
  let imports = List.concat_map (fun r -> J.to_assoc (J.member "imports" r)) reports in
  { root; files = List.sort_uniq compare (List.map local (compiler.path :: List.filter_map interface imports)) }

(* The promise with the source of all that it uses. The digest also covers the types. *)
let statement (c : claim) (rule : Review.t) functions sources =
  let text key =
    let unit_name, name = match String.index_opt key '.' with
      | Some i -> String.sub key 0 i, Str.string_after key (i + 1)
      | None -> invalid_arg "Claims.statement" in
    let file = String.uncapitalize_ascii unit_name ^ ".ml" in
    let same (f : Outline.found) = f.name = Vox_translate.Text.dotted name in
    match List.find_opt same (Option.value (List.assoc_opt file functions) ~default:[]) with
    | Some { bytes = first, last; _ } -> String.sub (List.assoc file sources) first (last - first)
    | None -> key in
  let promise = match J.member "promise" rule.contract with `String p -> " " ^ Vox_translate.Text.dotted p | _ -> " is safe" in
  let used = List.map fst (J.to_assoc (J.member "definitions" rule.contract)) in
  String.concat "\n" (((c.symbol ^ promise) :: List.map text used) @ [ "rule " ^ rule.digest ])

(* The same if Vox can't read what the function promises. *)
let unread (c : claim) (f : Outline.found) =
  String.concat " " (c.symbol :: List.map Verdicts.rule f.rules) ^ "\nVox can't read what this means."

(* What the statement takes for granted. *)
let given (compiler : Compiler.t) (f : Outline.found) =
  let rules, _ = Verdicts.sorted f.rules in
  [ Printf.sprintf "int has %d bits" compiler.int_size; "the shared libraries of the system" ] @ List.map Verdicts.rule rules

(* The input that fails, as OxCaml expressions. Vox found it by running its model, and no kernel has seen it. *)
let witness symbol report = function
  | Outcome.Problems [ { code = "V110"; native = Replay { inputs; _ }; _ } ] ->
    let same d = J.member "name" d = `String (Vox_translate.Text.undotted symbol) && J.member "kind" d = `String "function" in
    let params = J.to_list (J.member "params" (List.find same (J.to_list (J.member "declarations" report)))) in
    let name i = match List.nth_opt params i with
      | Some p when J.member "op" p = `String "bind" -> J.to_string (J.member "name" p)
      | _ -> Printf.sprintf "arg%d" (i + 1) in
    let plain = Str.regexp "^(\\(-?[0-9]+\\))$" in
    let input i text = name i, Json.text (Str.global_replace plain "\\1" text) in
    [ "witness", (`Assoc [ "inputs", `Assoc (List.mapi input inputs); "checked_by", Json.texts [ "vox" ] ] : Json.t) ]
  | _ -> []

type answer = { verdict : Verdicts.verdict; json : Json.t; inputs : input list; tools : tool; files : (string * string) list }

let answer ~jobs ~cases ~root compiler (c : claim) =
  let path = Filename.concat root c.source in
  let project = Manifest.select ~only:c.symbol path in
  let file = Project.name project in
  let sources = Project.sources project in
  let functions = Verdicts.functions (Project.closure project @ [ project ]) in
  let func = match List.find_opt (fun (f : Outline.found) -> f.name = c.symbol) (List.assoc file functions) with
    | Some f -> f
    | None -> fail "no function %s in %s" c.symbol c.source in
  if kind func <> c.kind then fail "%s has a claim of the kind %s, not %s" c.symbol (kind func) c.kind;
  let read () =
    let report, _ = Checked.compile compiler project sources in
    report, Review.describe ~file ~report (Project.unit_name project ^ "." ^ Vox_translate.Text.undotted c.symbol) in
  (* A store of its own, so that both kernels really run. *)
  let prove () =
    Checked.temporary (fun store -> List.map Result.make (Builds.prove { root = Filename.concat store "store"; cases; jobs } [ project ])) in
  let meaning, outcome = match Outcome.run ~jobs read with
    | Done found -> Some found, Outcome.run ~jobs prove
    | (Problems _ | Failed _) as other -> None, other in
  Outcome.answered outcome;
  if Project.sources project <> sources then failwith "a file changed during the check";
  let judged = Verdicts.of_outcome (List.concat_map snd functions) outcome file func in
  let results = match outcome with Done results -> results | _ -> [] in
  let files =
    let of_result (r : Result.t) =
      List.map (fun (name, text) -> String.concat "/" [ c.name; Project.unit_name r.entry.checked.project; name ], text) r.entry.checked.proof.files in
    List.concat_map of_result results in
  let proved = List.concat_map (fun (r : Result.t) -> r.entry.checked.statements) results in
  let inputs = inputs ~root c.source project sources in
  let reason (w : Verdicts.why) : Json.t = `Assoc [ "file", Json.text (beside c.source w.file); "line", `Int w.line; "message", Json.text w.message ] in
  let json : Json.t =
    `Assoc
      ([ "name", Json.text c.name; "kind", Json.text c.kind; "units", Json.texts [ c.unit_name ];
         "statement", Json.text (match meaning with Some (_, rule) -> statement c rule functions sources | None -> unread c func);
         "given", Json.texts (given compiler func);
         "source", `Assoc [ "file", Json.text c.source; "line", `Int (fst func.lines) ];
         "verdict", Json.text (List.assoc judged.verdict Verdicts.named) ]
       @ (match meaning with Some (report, rule) -> ("contract", rule.contract) :: witness c.symbol report outcome | None -> [])
       @ [ "why", `List (List.map reason judged.why);
           "checkers", Json.texts (if results = [] then [] else [ "antt-new"; "antt-proved" ]);
           "antt", `Assoc (List.map (fun (name, text) -> name, Json.text text) proved);
           "inputs", Json.texts (List.map (fun i -> i.path) inputs); "artifacts", Json.texts (List.map fst files) ]) in
  { verdict = judged.verdict; json; inputs; tools = toolchain compiler (List.map fst (Option.to_list meaning)); files }

(* {1 All claims} *)

(* The digest of the compiler covers its whole library and the assembler, also what is not among the inputs.
   [antt] and [antt-core] may run in a container, where nobody else can take their digests. *)
let measured compiler =
  let binaries, library = Vox_kernels.Tools.identity () in
  let binary line : Json.t =
    match String.index_opt line ' ' with
    | Some i -> `Assoc [ "name", Json.text (Filename.basename line); "sha256", Json.text (String.sub line 0 i); "measured_by", Json.text "vox" ]
    | None -> fail "unexpected digest of AnTT" in
  let ocaml : Json.t =
    `Assoc [ "name", Json.text "ocaml"; "version", Json.text Compiler.version; "blake2b256", Json.text (Compiler.identity compiler); "measured_by", Json.text "vox" ] in
  `List (ocaml :: List.map binary binaries @ [ `Assoc [ "name", Json.text "antt-library"; "sha256", Json.text library; "measured_by", Json.text "vox" ] ])

let result_file = "result.json"

(* The folder of the answer. *)
let folder compiler answers =
  let input { path; bytes } : Json.t =
    `Assoc [ "path", Json.text path; (match bytes with Some b -> "sha256", Json.text (Sha256.string b) | None -> "absent", `Bool true) ] in
  let tool root file : Json.t = `Assoc [ "path", Json.text ("toolchain:" ^ file); "sha256", Json.text (Sha256.file (Filename.concat root file)) ] in
  let root = (List.hd answers).tools.root in
  let result : Json.t =
    `Assoc
      [ "format", Json.text "engine-claims-1"; "engine", Json.text "vox"; "version", Json.text Release.version;
        "inputs", `List (List.map input (List.sort_uniq compare (List.concat_map (fun a -> a.inputs) answers))
                         @ List.map (tool root) (List.sort_uniq compare (List.concat_map (fun a -> a.tools.files) answers)));
        "tools", measured compiler; "claims", `List (List.map (fun a -> a.json) answers) ] in
  (result_file, Yojson.Safe.pretty_to_string result ^ "\n") :: List.concat_map (fun a -> a.files) answers

(* 2 if an answer is missing, 1 if there is one other than a proof. *)
let status answers =
  let any test = List.exists (fun a -> test a.verdict) answers in
  if any (( = ) Verdicts.Unknown) then 2 else if any (( <> ) Verdicts.Proved) then 1 else 0

type run = { status : int; toolchain : string; changed : string list }

(* The answer goes to the new folder [out]. For a replay it also has to be the saved one. *)
let run ~jobs ~cases ~out text =
  let { operation; root; target = wanted; claims } = request text in
  if Sys.file_exists out then fail "choose a new folder instead of %s" out;
  let saved = match operation with Check -> None | Replay folder -> Some (Files.tree folder) in
  let compiler = Compiler.find () in
  if target compiler <> wanted then fail "this compiler is for %s, not %s" (target compiler) wanted;
  let answers = List.map (answer ~jobs ~cases ~root compiler) claims in
  let files = folder compiler answers in
  if not (Files.publish_folder out files) then fail "choose a new folder instead of %s" out;
  let differs saved name = List.assoc_opt name saved <> List.assoc_opt name files in
  let changed = match saved with
    | None -> []
    | Some saved -> List.filter (differs saved) (List.sort_uniq compare (List.map fst (saved @ files))) in
  { status = (if changed = [] then status answers else 2); toolchain = (List.hd answers).tools.root; changed }

let json r : Json.t =
  `Assoc [ "format", Json.text "engine-run-1"; "exit", `Int r.status; "roots", `Assoc [ "toolchain:", Json.text r.toolchain ]; "changed", Json.texts r.changed ]
