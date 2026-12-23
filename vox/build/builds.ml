open Vox_system
module Issue = Vox_translate.Issue
module J = Yojson.Safe.Util

type options = { root : string; cases : int; jobs : int }

(* {1 Modules} *)

let distinct modules =
  let add found (m : Project.t) = if List.exists (fun (f : Project.t) -> f.file = m.file) found then found else found @ [ m ] in
  List.fold_left add [] modules

(* The libraries that need a check of their own. *)
let needed (entry : Entry.t) =
  let proved = entry.checked.proof.contents.proved in
  List.filter (fun m -> List.mem (Project.unit_name m) proved) (Project.closure entry.checked.project)

(* Every rule that a caller assumed is the one that its library proved, byte for byte. *)
let agree (entries : Entry.t list) =
  let digest (e : Entry.t) path = Sha256.string (List.assoc path e.checked.proof.files) in
  let offer (e : Entry.t) =
    Option.map (fun path -> Project.unit_name e.checked.project, digest e path) e.checked.proof.contents.offers in
  let offers = List.filter_map offer entries in
  let same (unit_name, digest) =
    if List.assoc unit_name offers <> digest then failwith ("two different interfaces for " ^ unit_name) in
  List.iter same offers;
  let relied (e : Entry.t) (unit_name, path) =
    if List.assoc_opt unit_name offers <> Some (digest e path) then
      failwith (Printf.sprintf "the proof of %s does not establish the interface its callers use" unit_name) in
  List.iter (fun (e : Entry.t) -> List.iter (relied e) e.checked.proof.contents.relies) entries

(* A library with contracts usually needs a check, so start on it before a caller says so. *)
let promising m =
  let own (name, _) = Filename.remove_extension name = Filename.remove_extension (Project.name m) in
  List.exists (fun (_, text) -> Vox_translate.Text.contains "vox.ensures" text) (List.filter own (Project.sources ~partial:true m))

let prove ?(progress = ignore) { root; cases; jobs } modules =
  if jobs < 1 then failwith "expected positive jobs";
  progress "inputs";
  Files.make_folder root;
  let root = Unix.realpath root in
  let compiler = Compiler.find () in
  let tools = Store.tools compiler in
  let last = List.nth modules (List.length modules - 1) in
  let batch modules =
    let keyed = List.map (fun m -> m, Store.key tools ~cases m) modules in
    let fresh = List.length (List.filter (fun (_, key) -> not (Store.mem ~root key)) keyed) in
    let jobs = max 1 (jobs / max 1 fresh) and at_once = min jobs (max 1 fresh) in
    Checked.temporary @@ fun shared ->
    let runtime = Tasks.once (fun () -> Runtime.build compiler ~root:shared) in
    (* Report on the module that was asked for, and not on its libraries. *)
    let one (m, key) =
      let progress = if m == last then progress else ignore in
      Store.obtain ~root tools ~jobs ~cases ~runtime ~progress compiler m key in
    Tasks.map ~at_once one keyed in
  let rec all found modules =
    if modules = [] then found
    else begin
      let found = found @ batch modules in
      let missing m = not (List.exists (fun (e : Entry.t) -> e.checked.project.file = m.Project.file) found) in
      all found (List.filter missing (distinct (List.concat_map needed found)))
    end in
  let libraries = List.filter promising (distinct (List.concat_map Project.closure modules)) in
  let entries = all [] (distinct (libraries @ modules)) in
  agree entries;
  let find m = List.find (fun (e : Entry.t) -> e.checked.project.file = m.Project.file) entries in
  let wanted (e : Entry.t) = List.exists (fun (m : Project.t) -> m.file = e.checked.project.file) modules in
  List.filter (fun e -> not (wanted e)) entries @ List.map find modules

let split entries =
  match List.rev entries with
  | entry :: libraries -> entry, List.rev libraries
  | [] -> invalid_arg "Builds.split"

let library_folder folder m = Filename.concat folder (Filename.concat Store.libraries (Project.unit_name m))

let keep entries folder =
  let entry, libraries = split entries in
  Store.copy entry folder;
  List.iter (fun (e : Entry.t) -> Store.copy e (library_folder folder e.checked.project)) libraries;
  Unix.realpath folder

let verify_kept folder project =
  let entry = Store.verify folder project in
  let libraries = List.map (fun m -> Store.verify (library_folder folder m) m) (needed entry) in
  let inside = Filename.concat folder Store.libraries in
  let saved = if Sys.file_exists inside then List.sort compare (Array.to_list (Sys.readdir inside)) else [] in
  if saved <> List.sort compare entry.checked.proof.contents.proved then failwith "different set of library proofs";
  agree (libraries @ [ entry ]);
  libraries @ [ entry ]

(* {1 Projects} *)

type project = { report : Yojson.Safe.t; folder : string; entries : Entry.t list }

let format = "vox-project-3"
let record_file = "project.json"
let arguments_file = "link.args0"

let local folder =
  let root = Filename.concat folder "_build/vox" in
  if Files.is_link (Filename.dirname root) || Files.is_link root then failwith "unexpected link in the local project store";
  root

let text s : Yojson.Safe.t = `String s
let digests l : Yojson.Safe.t = `Assoc (List.map (fun (name, bytes) -> name, text (Sha256.string bytes)) l)

(* The compiled unit of a module after those that it needs. Functions outside the proof can also
   need units, so take every one that is linked. *)
let units (e : Entry.t) =
  let object_ m = Filename.remove_extension (Project.name m) ^ ".cmx" in
  Runtime.linked e.checked.report @ List.map object_ (Project.closure e.checked.project @ [ e.checked.project ])

let describe (plan : Manifest.t) ~cases (entries : Entry.t list) =
  let position (e : Entry.t) =
    let same (m : Project.t) = m.file = e.checked.project.file in
    Option.get (List.find_index same (Manifest.modules plan)) in
  let entries = List.sort (fun a b -> compare (position a) (position b)) entries in
  let add found x = if List.mem x found then found else found @ [ x ] in
  let link = List.fold_left (fun found e -> List.fold_left add found (units e)) [] entries in
  let folded = List.sort_uniq compare (List.map String.lowercase_ascii link) in
  if List.compare_lengths folded link <> 0 then failwith "ambiguous native unit names";
  let object_ found (e : Entry.t) unit_name =
    let one found extension =
      let name = Filename.remove_extension unit_name ^ extension in
      let bytes = List.assoc name e.checked.objects in
      match List.assoc_opt name found with
      | Some other when other <> bytes -> failwith ("conflicting native versions of " ^ name)
      | Some _ -> found
      | None -> found @ [ name, bytes ] in
    List.fold_left one found [ ".cmi"; ".cmx"; ".o" ] in
  let objects = List.fold_left (fun found e -> List.fold_left (fun found u -> object_ found e u) found (units e)) [] entries in
  let one (e : Entry.t) : string * Yojson.Safe.t =
    let project = e.checked.project in
    Project.name project,
    `Assoc
      [ "key", text e.key; "using", `List (List.map (fun m -> text (Project.name m)) project.uses);
        "sources", digests e.checked.sources; "claims", `List (List.map (fun (claim, _) -> text claim) e.checked.proof.targets) ] in
  let report : Yojson.Safe.t =
    `Assoc
      [ "format", text format; "manifest", text plan.digest; "cases", `Int cases; "modules", `Assoc (List.map one entries);
        "native", digests objects; "link", `List (List.map text link) ] in
  report, objects

(* Arguments for the compiler, each ending with a zero, so that a path can contain anything. *)
let arguments folder report =
  let files = List.map J.to_string (J.to_list (J.member "link" report)) in
  String.concat "" (List.map (fun a -> a ^ "\000") ([ "-I"; folder ] @ List.map (Filename.concat folder) files))

let contents folder report objects =
  (record_file, Yojson.Safe.to_string report ^ "\n") :: (arguments_file, arguments folder report) :: objects

let check_folder folder report objects =
  if Files.is_link folder || List.sort compare (Files.tree folder) <> List.sort compare (contents (Unix.realpath folder) report objects) then
    failwith ("different project contents in " ^ folder)

(* Projects can share a store, so the last build of each has its own file. *)
let last ~root folder =
  Filename.concat root (Printf.sprintf "projects/last-%s.json" (Sha256.string (Unix.realpath folder)))

let project ?root ~cases ~jobs folder =
  let plan = Manifest.read folder in
  let snapshot = Manifest.snapshot plan in
  let root = match root with Some root -> root | None -> local folder in
  let entries = prove { root; cases; jobs } plan.targets in
  let root = Unix.realpath root in
  let report, objects = describe plan ~cases entries in
  Manifest.validate plan snapshot;
  let key = Canonical.digest report in
  let dest = Filename.concat root (Filename.concat "projects" key) in
  if not (Sys.file_exists dest) then ignore (Files.publish_folder dest (contents dest report objects));
  check_folder dest report objects;
  Manifest.validate plan snapshot;
  Files.publish (last ~root folder) (Printf.sprintf "%S\n" key);
  { report; folder = dest; entries }

let last_saved folder =
  let file = last ~root:(local folder) folder in
  if Files.is_link file || Files.is_link (Filename.dirname file) then failwith "unexpected link in the local project store";
  if Sys.file_exists file then
    Some (Filename.concat (Filename.dirname file) (J.to_string (Yojson.Safe.from_file file)))
  else None

(* The files of a target that differ from those in the record of a build. *)
let changed_since record (plan : Manifest.t) project sources =
  if J.member "format" record <> text format then []
  else if J.member "manifest" record <> text plan.digest then [ Manifest.file ]
  else
    match J.member (Project.name project) (J.member "modules" record) with
    | `Null -> []
    | item ->
      let saved = J.to_assoc (J.member "sources" item) and now = J.to_assoc (digests sources) in
      let names = List.sort_uniq compare (List.map fst (saved @ now)) in
      List.filter (fun name -> List.assoc_opt name saved <> List.assoc_opt name now) names

(* A project that changed after its last build still links the old objects. *)
let changes record plan project sources =
  match changed_since record plan project sources with
  | [] -> None
  | names ->
    Some (Issue.make ~file:(Project.name project) ~code:"V304" ~category:"stale" Messages.start
            "Rebuild with vox build . after changes to %s." (String.concat ", " names))

let read_record folder = Yojson.Safe.from_file (Filename.concat folder record_file)

let stale (plan : Manifest.t) project sources =
  Option.bind (last_saved plan.folder) (fun folder -> changes (read_record folder) plan project sources)

let verify ?saved folder =
  let plan = Manifest.read folder in
  let dest =
    match saved with
    | Some dest -> dest
    | None ->
      match last_saved folder with Some dest -> dest | None -> failwith "no local project result, run vox build first" in
  if Files.is_link dest || not (Sys.file_exists (Filename.concat dest record_file)) then failwith "missing or linked project directory";
  let record = read_record dest in
  let check_target m =
    Option.iter (fun issue -> raise (Issue.Found issue)) (changes record plan m (Project.sources ~partial:true m)) in
  List.iter check_target plan.targets;
  let modules = J.to_assoc (J.member "modules" record) in
  let root = Filename.dirname (Filename.dirname (Unix.realpath dest)) in
  let one (name, item) =
    match List.find_opt (fun m -> Project.name m = name) (Manifest.modules plan) with
    | None -> failwith "different modules in the project record"
    | Some m -> Store.find ~root m (J.to_string (J.member "key" item)) in
  let entries = List.map one modules in
  let covered (m : Project.t) = List.mem_assoc (Project.name m) modules in
  if not (List.for_all covered (plan.targets @ List.concat_map needed entries)) then failwith "missing the proof of a module";
  agree entries;
  let report, objects = describe plan ~cases:(J.to_int (J.member "cases" record)) entries in
  if Canonical.digest report <> Filename.basename (Unix.realpath dest) then failwith "changed project record";
  check_folder dest report objects;
  { report; folder = Unix.realpath dest; entries }
