(* The command line. Each command reads its files from where the caller is. *)
open Cmdliner
open Cmdliner.Term.Syntax
open Vox_build
open Vox_report

(* A name inside a submodule has another dot in the program. An author of a proof needs that one. *)
let shown line = if Vox_translate.Text.contains ".antt:" line then line else Vox_translate.Text.dotted line
let print = List.iter (fun line -> print_endline (shown line))
let complain = List.iter (fun line -> prerr_endline (shown line))

(* Print a result as lines or as one JSON value, and give the exit code. *)
let finish ~command ~as_json ?(hint = fun _ -> []) ~to_json ~to_text outcome =
  if as_json then print [ Yojson.Safe.to_string (Outcome.json ~command to_json outcome) ]
  else begin
    match outcome with
    | Outcome.Done result -> to_text result
    | Problems issues -> complain (List.map Outcome.issue_line issues @ hint (List.hd issues))
    | Failed { code; message; _ } -> complain [ Printf.sprintf "%s Vox %s failed. %s" code command message ]
  end;
  Outcome.status outcome

(* {1 Arguments} *)

let as_json = Arg.(value & flag & info [ "json" ] ~doc:"Print one JSON value for other programs.")
let jobs = Arg.(value & opt int 8 & info [ "j"; "jobs" ] ~doc:"How many processes to use." ~docv:"N")
let cases =
  Arg.(value & opt int 4096 & info [ "cases" ] ~docv:"N" ~doc:"How many cases and paths each proof may use before Vox gives up.")
let using =
  Arg.(value & opt_all file [] & info [ "using" ] ~docv:"LIBRARY.ml"
         ~doc:"Check calls against this library, which has its own .mli. Repeat for several.")
let only = Arg.(value & opt (some string) None & info [ "only" ] ~docv:"FUNCTION" ~doc:"Check one function and what it needs.")
let target ~doc = Arg.(required & pos 0 (some file) None & info [] ~docv:"FILE.ml|DIR" ~doc)

let local = Filename.concat "_build" "vox"

let select ?only ~using path =
  if not (Filename.check_suffix path ".ml") then failwith "provide a .ml file or a directory containing vox.project.json";
  Manifest.select ~using ?only path

let whole_project ~using ~only path =
  let project = Sys.is_directory path in
  if project && using <> [] then failwith "list each library in vox.project.json for a project";
  if project && only <> None then failwith "--only requires one .ml file";
  project

(* {1 Commands} *)

(* Suggest what to do next. Vox never runs a program that it could not prove. *)
let next_step path ~using (i : Vox_translate.Issue.t) =
  let retry () =
    let same = Filename.basename i.file = Filename.basename path in
    let word w = if String.starts_with ~prefix:"-" w then Filename.quote ("./" ^ w) else if Str.string_match (Str.regexp "^[A-Za-z0-9_./-]+$") w 0 then w else Filename.quote w in
    if not same then ""
    else
      " To test trusted code locally, run\n  "
      ^ String.concat " " ([ "vox diagnose"; word path ] @ List.concat_map (fun l -> [ "--using"; word l ]) using @ [ "--run" ]) in
  match i.code with
  | "V201" -> [ "Vox cannot check this construct yet. No proof was issued." ]
  | "V402" -> [ "The proof budget ran out. The result is inconclusive." ]
  | "V110" when i.native = Endless -> [ "The model found a counterexample." ]
  | "V110" -> [ "The model found a counterexample." ^ retry () ]
  | "V302" when Filename.check_suffix i.file ".antt" -> [ "This proof is incomplete. Check the obligation and the proposed proof." ]
  | "V302" -> [ "The proof is incomplete. A small input may help explain why." ^ retry () ]
  | _ -> []

let project_json (p : Builds.project) : Json.t =
  let named test = Json.texts (List.map Entry.name (List.filter test p.entries)) in
  match p.report with
  | `Assoc fields ->
    `Assoc
      (fields
       @ [ "directory", Json.text p.folder; "built", named (fun e -> e.fresh); "recompiled", named (fun e -> e.fresh && e.replay <> None);
           "reused", named (fun e -> not e.fresh) ])
  | _ -> assert false

type checked = {
  results : Result.t list;
  project : Builds.project option;
  expected : Result.expected list;
  reviews : Result.review list;
  approved : Result.approvals option;
}

let check =
  let doc = "Check an OxCaml file or project, and show the claims about each function." in
  let summary = Arg.(value & flag & info [ "summary" ] ~doc:"Show how many functions have a claim.") in
  let expect =
    Arg.(value & opt_all string [] & info [ "expect" ] ~docv:"RULE"
           ~doc:"Require a public promise, for example 'Dial.limit ensures correct'. Repeat for more.") in
  let review =
    Arg.(value & opt_all string [] & info [ "review" ] ~docv:"UNIT.NAME[=SHA256]"
           ~doc:"Describe a public rule, or require the digest that somebody approved.") in
  let approved =
    Arg.(value & opt (some file) None & info [ "approved" ] ~docv:"FILE"
           ~doc:"Require every rule in a file that the editor exported to be the one that was approved. The report names the rules that the file doesn't have.") in
  let strict =
    Arg.(value & flag & info [ "strict" ]
           ~doc:"With --approved, also require the file to have every rule that the check finds, and a project to check every file that it names.") in
  Cmd.v (Cmd.info "check" ~doc)
  @@
  let+ path = target ~doc:"An implementation, or a folder with vox.project.json." and+ as_json and+ jobs and+ cases and+ using and+ only
  and+ summary and+ expect and+ review and+ approved and+ strict in
  let run () =
    if cases < 0 then failwith "expected a nonnegative case budget";
    if strict && approved = None then failwith "use --strict with --approved FILE";
    let expect = Result.parse_expected expect and review = Result.parse_reviews review in
    let project, entries =
      if whole_project ~using ~only path then
        let p = Builds.project ~cases ~jobs path in
        Some p, p.entries
      else None, Builds.prove { root = local; cases; jobs } [ select ?only ~using path ] in
    let results = List.map Result.make entries in
    let source = if project = None then Filename.basename path else Manifest.file in
    { results; project; expected = Result.confirm ~source results expect; reviews = Result.review ~source results review;
      approved =
        Option.map
          (fun approvals ->
            let folder = if project = None then Filename.dirname path else path in
            Result.approved ~strict ~whole:(project <> None) ~folder ~approvals (In_channel.with_open_bin approvals In_channel.input_all) results)
          approved } in
  let to_json c : Json.t =
    let extra =
      Json.nonempty "expectations" (fun l -> `List (List.map Result.expected_json l)) c.expected
      @ Json.nonempty "reviews" (fun l -> `List (List.map Result.review_json l)) c.reviews
      @ Option.fold ~none:[] ~some:Result.approvals_json c.approved in
    let main : Json.t =
      match c.project with
      | _ when summary -> Result.summary_json c.results
      | Some p ->
        `Assoc [ "format", Json.text "vox-project-check-1"; "proof", `Bool true; "project", project_json p; "checks", `List (List.map Result.json c.results) ]
      | None ->
        let module_, libraries = Builds.split c.results in
        Compiler.set (Json.nonempty "libraries" (fun l -> `List (List.map Result.json l)) libraries) (Result.json module_) in
    Compiler.set extra main in
  let to_text c =
    (match summary, c.project with
     | true, _ -> print (Text.summary c.results)
     | false, None -> List.iter (fun r -> print (Text.full r)) c.results
     | false, Some p ->
       List.iter (fun (r : Result.t) -> print (("Target " ^ Entry.name r.entry) :: Text.full r)) c.results;
       print [ "Link directory " ^ p.folder ]);
    print (List.map Text.expected c.expected @ List.concat_map Text.review c.reviews @ Option.fold ~none:[] ~some:Text.approved c.approved) in
  finish ~command:"check" ~as_json ~hint:(next_step path ~using) ~to_json ~to_text (Outcome.run ~jobs run)

let build =
  let doc = "Check a module or a project, and print the folder with its verified objects." in
  let out = Arg.(value & opt (some string) None & info [ "out" ] ~docv:"DIR" ~doc:"The local store. The default is _build/vox.") in
  Cmd.v (Cmd.info "build" ~doc)
  @@
  let+ path = target ~doc:"An implementation, or a folder with vox.project.json." and+ as_json and+ jobs and+ cases and+ using and+ out in
  let run () =
    if whole_project ~using ~only:None path then
      let p = Builds.project ?root:out ~cases ~jobs path in
      p.folder, project_json p, p.entries
    else
      let entries = Builds.prove { root = Option.value out ~default:local; cases; jobs } [ select ~using path ] in
      let entry, _ = Builds.split entries in
      let json : Json.t =
        `Assoc
          ([ "directory", Json.text entry.directory; "key", Json.text entry.key; "reused", `Bool (not entry.fresh);
             "claims", Json.texts (List.map fst entry.checked.proof.targets) ]
           @ Result.(facts (make entry))) in
      entry.directory, json, entries in
  let to_text (folder, _, entries) =
    (* Scripts use the one line on the standard output. *)
    List.iter (fun e -> complain (Text.dependencies (Result.make e))) entries;
    print [ folder ] in
  finish ~command:"build" ~as_json ~hint:(next_step path ~using) ~to_json:(fun (_, json, _) -> json) ~to_text (Outcome.run ~jobs run)

let prove =
  let doc = "Check one file, show every statement, and keep the proof in a folder of its own." in
  let out = Arg.(value & opt (some string) None & info [ "out" ] ~docv:"DIR" ~doc:"A new folder for the proof.") in
  Cmd.v (Cmd.info "prove" ~doc)
  @@
  let+ path = target ~doc:"An implementation, with an optional .mli and .antt beside it." and+ as_json and+ jobs and+ cases and+ using and+ out in
  let run () =
    let entries = Builds.prove { root = local; cases; jobs } [ select ~using path ] in
    let entry, _ = Builds.split entries in
    let directory = match out with Some folder -> Builds.keep entries folder | None -> entry.directory in
    Result.make { entry with directory } in
  let to_json (r : Result.t) = match Result.evidence r with
    | `Assoc fields -> `Assoc (("reused", `Bool (not r.entry.fresh)) :: fields)
    | other -> other in
  finish ~command:"prove" ~as_json ~hint:(next_step path ~using) ~to_json ~to_text:(fun r -> print (Text.statements r))
    (Outcome.run ~jobs run)

let verify =
  let doc = "Check a saved proof against the current sources, without the compiler or AnTT." in
  let saved = Arg.(value & pos 0 (some dir) None & info [] ~docv:"FOLDER" ~doc:"The proof, or the link folder of a project.") in
  let module_ = Arg.(value & opt (some file) None & info [ "module" ] ~docv:"FILE.ml" ~doc:"The module that the proof is about.") in
  let project = Arg.(value & opt (some dir) None & info [ "project" ] ~docv:"DIR" ~doc:"The project. The default folder is that of its last build.") in
  Cmd.v (Cmd.info "verify" ~doc)
  @@
  let+ saved and+ module_ and+ project and+ as_json and+ using and+ only in
  let run () =
    match module_, project, saved with
    | Some path, None, Some folder ->
      let entry, _ = Builds.split (Builds.verify_kept folder (select ?only ~using path)) in
      let r = Result.make entry in
      Result.evidence r, Printf.sprintf "Consistent with %s and its proof inputs." path :: Text.dependencies r
    | None, Some folder, _ ->
      let p = Builds.verify ?saved folder in
      project_json p, ("Consistent project " ^ p.folder) :: List.concat_map (fun e -> Text.dependencies (Result.make e)) p.entries
    | _ -> failwith "use verify FOLDER --module FILE.ml, or verify --project DIR" in
  finish ~command:"verify" ~as_json ~to_json:fst ~to_text:(fun (_, lines) -> print lines) (Outcome.run ~jobs:1 run)

let functions =
  let doc = "List the functions of a file without running it." in
  let stdin = Arg.(value & flag & info [ "stdin" ] ~doc:"Read the text of an editor instead of the file.") in
  let path = Arg.(required & pos 0 (some string) None & info [] ~docv:"FILE.ml" ~doc:"An implementation.") in
  Cmd.v (Cmd.info "functions" ~doc)
  @@
  let+ path and+ as_json and+ stdin in
  let file = Filename.basename path in
  let run () =
    if not (Filename.check_suffix file ".ml") then failwith "provide an OxCaml .ml file";
    let text = if stdin then In_channel.input_all In_channel.stdin else Compiler.read_file path in
    Outline.json ~path ~file text in
  let to_text json =
    let open Yojson.Safe.Util in
    print (List.map (fun f -> to_string (member "name" f)) (to_list (member "functions" json))) in
  finish ~command:"functions" ~as_json ~to_json:Fun.id ~to_text (Outcome.run ~jobs:1 run)

let verdicts =
  let doc = "Check a file or a project, and give other programs one verdict on every function." in
  Cmd.v (Cmd.info "verdicts" ~doc)
  @@
  let+ path = target ~doc:"An implementation, or a folder with vox.project.json." and+ jobs and+ cases and+ using in
  let folder = whole_project ~using ~only:None path in
  let modules () = if folder then Manifest.(modules (read path)) else let one = select ~using path in Project.closure one @ [ one ] in
  let check () =
    List.map Result.make (if folder then (Builds.project ~cases ~jobs path).entries else Builds.prove { root = local; cases; jobs } [ select ~using path ]) in
  match Outcome.run ~jobs (fun () -> Verdicts.functions (modules ())) with
  | (Problems _ | Failed _) as none -> finish ~command:"verdicts" ~as_json:false ~to_json:(fun _ -> `Null) ~to_text:ignore none
  | Done files ->
    let outcome = Outcome.run ~jobs check in
    let alone file (func : Outline.found) =
      let one (m : Project.t) = Project.name m = file in
      let m = List.find one (modules ()) in
      Outcome.run ~jobs:1 (fun () ->
        match Builds.prove { root = local; cases; jobs = 1 } [ Project.make ~only:func.name ~offered:m.offered m.file m.uses ] with
        | entries -> List.map Result.make entries
        | exception Vox_translate.Laws.Nothing_to_prove _ -> []) in
    let judged = Verdicts.judge ~jobs ~alone files outcome in
    let same () = if Verdicts.functions (modules ()) <> files then failwith "a file changed during the check" in
    match Outcome.run ~jobs same with
    | Done () -> print [ Yojson.Safe.to_string (Verdicts.json judged) ]; Outcome.status outcome
    | changed -> finish ~command:"verdicts" ~as_json:false ~to_json:(fun _ -> `Null) ~to_text:ignore changed

let claims =
  let doc = "Answer a request of Rat for named claims, in a new folder that depends only on what Vox read." in
  let request = Arg.(required & pos 0 (some file) None & info [] ~docv:"REQUEST.json" ~doc:"The functions, and what to prove about them.") in
  let out = Arg.(required & opt (some string) None & info [ "out" ] ~docv:"DIR" ~doc:"A new folder for the answer.") in
  Cmd.v (Cmd.info "claims" ~doc)
  @@
  let+ request and+ out and+ jobs and+ cases in
  let outcome = Outcome.run ~jobs (fun () -> Claims.run ~jobs ~cases ~out (Compiler.read_file request)) in
  let code = finish ~command:"claims" ~as_json:false ~to_json:Claims.json ~to_text:(fun r -> print [ Yojson.Safe.to_string (Claims.json r) ]) outcome in
  (* Without an answer it is never 1, which means that Vox could not prove a claim. *)
  match outcome with Done r -> r.status | _ -> max code 2

let explain =
  let doc = "Read a reviewed contract of the scheduler or of Aurox, or the exact statement of a claim." in
  let contract = Arg.(value & pos 0 (some string) None & info [] ~docv:"NAME" ~doc:"A binding or a claim. Without one, list every contract.") in
  Cmd.v (Cmd.info "explain" ~doc)
  @@
  let+ name = contract and+ as_json in
  let run () = match name with None -> Explain.all () | Some name -> Explain.one name in
  finish ~command:"explain" ~as_json ~to_json:fst ~to_text:(fun (_, lines) -> print lines) (Outcome.run ~jobs:1 run)

let doctor =
  let doc = "Compile a small file and check a small proof, to see whether Vox can work here." in
  let editor = Arg.(value & flag & info [ "editor" ] ~doc:"The same. The editor asks for it by this name.") in
  Cmd.v (Cmd.info "doctor" ~doc)
  @@
  let+ as_json and+ _ = editor in
  let checks = Setup.checks () in
  if as_json then
    print_endline (Yojson.Safe.to_string (Json.object_ (fun (name, ok, detail) -> name, `Assoc [ "ok", `Bool ok; "detail", Json.text detail ]) checks))
  else print (List.map (fun (name, ok, detail) -> Printf.sprintf "%s %s %s" (if ok then "ok " else "ERR") name detail) checks);
  if List.for_all (fun (_, ok, _) -> ok) checks then 0 else 2

let diagnose =
  let doc = "Look for problems in one file without AnTT. This cannot prove anything." in
  let path = Arg.(value & pos 0 (some string) None & info [] ~docv:"FILE.ml" ~doc:"An implementation.") in
  let module_ = Arg.(value & opt (some string) None & info [ "module" ] ~docv:"FILE.ml" ~doc:"The same as $(i,FILE.ml).") in
  let stdin = Arg.(value & flag & info [ "stdin" ] ~doc:"Read the text of an editor instead of the file.") in
  let run = Arg.(value & flag & info [ "run" ] ~doc:"Compile and run the functions on a counterexample. Only do this with code that you trust.") in
  let most =
    Arg.(value & opt int 1_048_576 & info [ "max-elements" ] ~docv:"N" ~doc:"How many array elements a run may need.") in
  Cmd.v (Cmd.info "diagnose" ~doc)
  @@
  let+ path and+ module_ and+ as_json and+ using and+ cases and+ stdin and+ run and+ most in
  let look () =
    if most < 0 then failwith "expected a nonnegative --max-elements budget";
    let path = match path, module_ with
      | Some path, None | None, Some path -> path
      | _ -> failwith "name one .ml file" in
    let project = select ~using path in
    let file = Project.name project in
    let text = if stdin then In_channel.input_all In_channel.stdin else Compiler.read_file path in
    let mode = if run then Diagnose.Run { most } else Read in
    let issue = Diagnose.diagnose ~overrides:[ file, text ] ~cases ~mode (Compiler.find ()) project in
    path, text, Option.map (Diagnose.in_file file) issue in
  let outcome = Outcome.run ~jobs:1 look in
  let to_json (path, text, found) : Json.t =
    `Assoc [ "file", Json.text path; "proof", `Bool false; "diagnostics", `List (List.map (Diagnose.json text) (Option.to_list found)) ] in
  let to_text (path, _, found) =
    match found with
    | Some { Diagnose.issue; _ } -> complain [ Outcome.issue_line issue ]
    | None -> print [ Printf.sprintf "No problem found in %s. Run vox check for a proof." path ] in
  let code = finish ~command:"diagnose" ~as_json ~to_json ~to_text outcome in
  match outcome with Done (_, _, Some { issue; _ }) when issue.category <> "manual" -> 1 | _ -> code

let model =
  let doc = "Print the AnTT for a file, or what is left to prove about one function." in
  let path = Arg.(required & pos 0 (some file) None & info [] ~docv:"FILE.ml" ~doc:"An implementation.") in
  let goal = Arg.(value & opt (some string) None & info [ "goal" ] ~docv:"FUNCTION" ~doc:"Print the goal and the start of a proof for this function.") in
  let by_cases = Arg.(value & flag & info [ "split" ] ~doc:"Start a proof by cases, for a function on plain data.") in
  Cmd.v (Cmd.info "model" ~doc)
  @@
  let+ path and+ as_json and+ using and+ cases and+ goal and+ split = by_cases in
  let run () =
    let project = select ~using path in
    let input = Checked.input (Compiler.find ()) project in
    match Option.map Vox_translate.Text.undotted goal with
    | None ->
      if split then failwith "--split requires --goal FUNCTION";
      [ "code", Model.code ~cases input ]
    | Some name ->
      match List.assoc_opt name (Vox_translate.Translate.drafts ~cases input) with
      | None -> failwith (Printf.sprintf "expected a generated obligation on an exported function, got %s" name)
      | Some { statement; template } ->
        [ "goal", statement; "template", if split then Vox_translate.Translate.split ~cases input name else template ] in
  let to_json parts : Json.t = `Assoc (("proof", `Bool false) :: List.map (fun (name, text) -> name, Json.text text) parts) in
  let to_text = function
    | [ "goal", statement; _, template ] ->
      print (List.map (( ^ ) "-- ") (String.split_on_char '\n' statement));
      print_string template
    | parts -> List.iter (fun (_, text) -> print_string text) parts in
  finish ~command:"model" ~as_json ~to_json ~to_text (Outcome.run ~jobs:1 run)

let editor =
  let doc = "Check selected functions for an editor, with one request on each line." in
  let progress = Arg.(value & flag & info [ "progress" ] ~doc:"Say what each check is doing.") in
  Cmd.v (Cmd.info "editor" ~doc) @@
  let+ progress in
  Editor.serve ~progress;
  0

let lsp =
  let doc = "Show problems in an editor while somebody types, over the language server protocol." in
  Cmd.v (Cmd.info "lsp" ~doc) Term.(const Language_server.serve $ const ())

exception Interrupted of int

let version = "vox " ^ Release.version ^ if Release.commit = "" then "" else " (" ^ Release.commit ^ ")"

let commands = Cmd.group (Cmd.info "vox" ~version ~doc:"Verify parallel OxCaml programs.") [ check; build; prove; verify; diagnose; model; functions; verdicts; claims; explain; doctor; editor; lsp ]

let () =
  (* Unwind, so that private folders go away and no compiler or prover stays behind. *)
  let stop = Sys.Signal_handle (fun signal -> raise (Interrupted signal)) in
  Sys.Safe.set_signal Sys.sigint stop;
  Sys.Safe.set_signal Sys.sigterm stop;
  let run () =
    let code = Cmd.eval' ~catch:false commands in
    flush stdout;
    code in
  match run () with
  (* Cmdliner has codes of its own for a wrong use of the command. *)
  | code when code = Cmd.Exit.cli_error || code = Cmd.Exit.internal_error -> exit 2
  | code -> exit code
  (* Nobody reads the rest, as in [vox explain | head]. This is no answer, and must not look like one. *)
  | exception Sys_error reason when reason = Unix.error_message EPIPE ->
    let nowhere = Unix.openfile "/dev/null" [ O_WRONLY ] 0 in
    Unix.dup2 nowhere Unix.stdout;
    exit 141
  | exception Interrupted signal ->
    prerr_endline "Vox interrupted. Check inconclusive.";
    exit (if signal = Sys.sigint then 130 else 143)
