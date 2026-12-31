open Vox_system

type tools = (string * Yojson.Safe.t) list

let text s : Yojson.Safe.t = `String s
let texts l : Yojson.Safe.t = `List (List.map text l)
let digests files : Yojson.Safe.t = `Assoc (List.map (fun (name, bytes) -> name, text (Sha256.string bytes)) files)

let tools compiler =
  let binaries, library = Vox_kernels.Tools.identity () in
  [ "vox", text (Compiler.digest_of Sys.executable_name); "compiler", text (Compiler.identity compiler);
    "binaries", texts binaries; "library", text library ]

let format = "vox-build-3"

(* What the result of a check depends on. *)
let inputs tools ~cases (project : Project.t) : Yojson.Safe.t =
  let uses (m : Project.t) = if m.uses = [] then None else Some (Project.name m, texts (List.map Project.name m.uses)) in
  `Assoc
    ([ "format", text format; "module", text (Project.name project); "offered", `Bool project.offered; "cases", `Int cases;
       "using", `Assoc (List.filter_map uses (Project.closure project @ [ project ])); "tools", `Assoc tools;
       "sources", digests (Project.sources project) ]
     @ match project.only with None -> [] | Some name -> [ "only", text name ])

let key_of tools ~cases project = Canonical.digest (inputs tools ~cases project)
let key = key_of

let line json = Yojson.Safe.to_string json ^ "\n"

(* What a person or another program can look at. The rest of the folder has everything that this
   follows from. *)
let result (c : Checked.t) : Yojson.Safe.t =
  `Assoc
    ([ "format", text "vox-result-1"; "module", text (Project.name c.project); "kernels", texts [ "new"; "proved" ]; "axioms", `List [];
      "claims", texts (List.map fst c.proof.targets); "targets", `Assoc (List.map (fun (claim, name) -> claim, text name) c.proof.targets);
      "statements", `Assoc (List.map (fun (claim, s) -> claim, text s) c.statements);
      "dependencies", `Assoc (List.map (fun (claim, n) -> claim, `Int n) c.dependencies);
      "binaries", texts c.binaries; "library", text c.library; "objects", digests c.objects ]
     @ (if c.moved = [] then [] else [ "moved", texts c.moved ])
     @ if c.alone then [ "alone", `Bool true ] else [])

(* {1 Kernel runs}

   The same AnTT gets the same answer from the same kernels. The log is saved apart from the check,
   and whoever uses it audits it like a new one. *)

let replay_file ~root tools files claims =
  let request = `Assoc [ "format", text "vox-replay-2"; "tools", `Assoc tools; "files", digests files; "claims", texts claims ] in
  Filename.concat root (Filename.concat "replays" (Canonical.digest request ^ ".json"))

let saved_replay path =
  if Files.is_link path || Files.is_link (Filename.dirname path) then failwith "unexpected link in the local replay store";
  if not (Sys.file_exists path) then None
  else
    let json = Yojson.Safe.from_file path in
    let field name = Yojson.Safe.Util.(to_string (member name json)) in
    let output = field "output" in
    if Sha256.string output <> field "log" then failwith "changed record in the local replay store";
    Some (field "origin", output, field "library")

let save_replay path ~origin (output, library) =
  let record = `Assoc [ "origin", text origin; "log", text (Sha256.string output); "library", text library; "output", text output ] in
  Files.make_folder (Filename.dirname path);
  Files.publish path (line record)

(* {1 Checks} *)

let folder ~root key = Filename.concat root key
let mem ~root key = Sys.file_exists (folder ~root key)

(* A proof that somebody keeps has those of its libraries inside. *)
let libraries = "libraries"

(* The complete contents of the folder of a check. *)
let contents inputs (c : Checked.t) =
  let sources = List.map (fun (name, bytes) -> "source/" ^ name, bytes) c.sources in
  sources @ c.proof.files @ c.objects
  @ [ "inputs.json", line inputs; "native.json", line c.report; "log", c.log; "result.json", line (result c) ]

(* Do everything again except the runs of other programs, and expect the same folder. [made] is the check that
   has just written it. Its proof is as good as a new one if it is for the same sources, compiler report and
   settings, and saves a second search. Everything in the folder is still compared with it. *)
let audit ?made folder (project : Project.t) =
  if Files.is_link folder || not (Sys.file_exists (Filename.concat folder "inputs.json")) then
    failwith "changed build record or incomplete local build";
  let inside (name, _) = not (String.starts_with ~prefix:(libraries ^ "/") name) in
  let saved = List.filter inside (Files.tree folder) in
  let file name = match List.assoc_opt name saved with Some bytes -> bytes | None -> failwith ("missing " ^ name ^ " in " ^ folder) in
  let inputs = Yojson.Safe.from_string (file "inputs.json") in
  let open Yojson.Safe.Util in
  let tools = to_assoc (member "tools" inputs) and cases = to_int (member "cases" inputs) in
  let sources = Project.sources project in
  let key = Canonical.digest inputs in
  if key_of tools ~cases project <> key then failwith "edited source or different build inputs since this proof";
  let report = Yojson.Safe.from_string (file "native.json") in
  let result = Yojson.Safe.from_string (file "result.json") in
  let moved = match member "moved" result with `Null -> [] | names -> List.map to_string (to_list names) in
  let alone = member "alone" result = `Bool true in
  let proof =
    match made with
    | Some (made : Checked.t) when made.moved = moved && made.alone = alone && made.sources = sources && made.report = report -> made.proof
    | _ -> Checked.translate ~alone ~moved ~cases project sources report in
  let names = List.map fst (to_assoc (member "objects" result)) in
  let objects = List.map (fun name -> name, file ("" ^ name)) names in
  let library = to_string (List.assoc "library" tools) in
  let checked = Checked.audit ~alone ~moved project ~sources ~report ~objects proof (file "log", library) in
  if `List (List.map text checked.binaries) <> List.assoc "binaries" tools then failwith "the proof used other kernels than its inputs say";
  if List.sort compare (contents inputs checked) <> List.sort compare saved then failwith ("edited files in " ^ folder);
  key, checked

let known directory (key, checked) : Entry.t = { checked; key; directory; fresh = false; replay = None }

let audited ?made folder project = known (Unix.realpath folder) (audit ?made folder project)
let verify folder project = audited folder project

let find_after ?made ~root project key =
  let found = audited ?made (folder ~root key) project in
  if found.key <> key then failwith "changed build record or incomplete local build";
  found

let find ~root project key = find_after ~root project key

(* Check a module, perhaps with the kernel run of another one. *)
let check ~root tools ~jobs ~cases ?runtime ?(progress = ignore) compiler (project : Project.t) key =
  let replay = ref None and made = ref ignore in
  let kernels ~files ~claims =
    let path = replay_file ~root tools files claims in
    match saved_replay path with
    (* A check that lost its own folder needs a new run. *)
    | Some (origin, output, library) when origin <> key ->
      replay := Some origin;
      progress "reuse";
      output, library
    | _ ->
      let found = Vox_kernels.Check.run ~jobs ~files ~claims () in
      made := (fun () -> save_replay path ~origin:key found);
      found in
  let checked = Checked.run ?runtime ~progress ~cases ~kernels compiler project in
  Compiler.unchanged compiler;
  let inputs = inputs tools ~cases project in
  if Canonical.digest inputs <> key then failwith "build tools or inputs changed while proving";
  (* Others can only use a run that passed its own audit. *)
  !made ();
  checked, contents inputs checked, !replay

let obtain ~root tools ~jobs ~cases ?runtime ?(progress = ignore) compiler project key =
  let made =
    if mem ~root key then None
    else
      let checked, files, replay = check ~root tools ~jobs ~cases ?runtime ~progress compiler project key in
      if Files.publish_folder (folder ~root key) files then Some (checked, replay) else None in
  progress "audit";
  let entry = find_after ?made:(Option.map fst made) ~root project key in
  match made with None -> entry | Some (_, replay) -> { entry with fresh = true; replay }

let copy (entry : Entry.t) folder =
  if not (Files.publish_folder folder (Files.tree entry.directory)) then failwith ("choose a new folder instead of " ^ folder)
