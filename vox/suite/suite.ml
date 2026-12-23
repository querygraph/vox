(* Check the proofs of the scheduler, Aurox and the TypeSec policy from the sources up. This builds
   everything again, takes the proof input from the compiled programs, and has both kernels and Lean
   check it. It also makes sure that each part refuses what it should. *)
open Vox_system
open Vox_build

let say format = Printf.ksprintf (fun line -> print_endline line; flush stdout) format

(* {1 Edits} *)

(* Every edit is on its own, so they can run at the same time. *)
let edits compiler root program =
  let refuse unit edits = List.map (fun edit () -> Unit.refuse compiler root unit edit) edits in
  let refused =
    List.concat
      [ refuse Unit.parallel Controls.arithmetic; refuse Unit.worker Controls.slots; refuse Unit.caller Controls.client;
        refuse Unit.pool Controls.pool; refuse Unit.stream Controls.reader; refuse Unit.scheduler Controls.scheduler;
        refuse Unit.ordered Controls.ordered; refuse Unit.histogram Controls.histogram; refuse Unit.first Controls.first;
        refuse Unit.snapshot Controls.snapshot; refuse Unit.parallel_interface Controls.parallel_interface;
        refuse Unit.snapshot_interface Controls.snapshot_interface; refuse Unit.verified Controls.verified; refuse Unit.recall Controls.recall;
        refuse Unit.ranked Controls.ranked; refuse Unit.queries Controls.queries ] in
  let choices (choice, _) = List.map (fun role () -> Choice.follow compiler root choice role) choice.Choice.roles in
  let followed =
    List.concat_map choices program.Program.choices
    @ List.map (fun edit () -> Policy.follow_row compiler root edit) Policy.row_edits
    @ List.map (fun edit () -> Policy.follow_exchange compiler root edit) Policy.exchanges in
  refused, followed

(* An annotation belongs to one text of the source. *)
let stale root =
  let folder = Filename.temp_dir "vox-stale-" "" in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; folder ])) @@ fun () ->
  let unit = Unit.parallel in
  Files.write folder (unit.source, Unit.edited root unit [ "1 + (n-1)", "2 + (n-1)" ]);
  let annotation = Filename.concat (Unit.built root) (Unit.annotation unit) in
  match Unit.read_as unit ~source:(Filename.concat folder unit.source) ~annotation with
  | exception Failure message when Vox_translate.Text.contains "stale or mismatched source" message -> ()
  | _ -> failwith "the reader accepted an annotation of another source"

(* A function that never runs its argument must not pass for a pool. *)
let forged_pool (compiler : Compiler.t) root =
  let folder = Filename.temp_dir "vox-pool-" "" in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; folder ])) @@ fun () ->
  Files.write folder ("forge.ml", "let fake _ _ = ()\nlet _ = Aurox.Parallel.init ~pool:fake ~jobs:2 ~grain:1 2 Fun.id\n");
  let interfaces = Filename.concat (Unit.built root) (Filename.dirname Unit.parallel_interface.objects) in
  let command = [ compiler.path; "-I"; interfaces; "-stop-after"; "typing"; "-c"; "forge.ml" ] in
  let { Process.status; err; _ } = Process.run ~directory:folder ~environment:(Compiler.environment ()) command in
  if status <> Exited 2 || not (List.for_all (fun part -> Vox_translate.Text.contains part err) [ "Aurox.Parallel.pool"; "value fake has type" ]) then
    failwith "another module can forge a pool"

(* Here the compiled function has to show the problem too, so build each one. *)
let arithmetic compiler ~jobs sources edit =
  let root = Filename.temp_dir "vox-arithmetic-" "" in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; root ])) @@ fun () ->
  let source = Unit.parallel.source in
  List.iter (Files.write root) ((source, Unit.replace_once source (List.assoc source sources) edit.Run.change) :: List.remove_assoc source sources);
  Tree.build compiler ~jobs root [ Probes.probe ];
  Run.follow (Unit.read root Unit.parallel) (Tree.program root Probes.probe) edit

(* {1 Proofs} *)

let antt (lock : Lock.t) ~jobs ~file ~keep program =
  let text = Program.render ~file program in
  let wrong = List.map (Program.change_first text) (Program.negatives ~file program) in
  let controls = { Vox_kernels.Check.wrong; core = Policy.core_changes } in
  keep ("Lib.antt", text);
  List.iter (fun (claim, text) -> keep ("reject-" ^ claim ^ ".antt", text)) wrong;
  if Lazy.force Vox_kernels.Tools.revision <> lock.rattle then failwith "expected the reviewed revision of AnTT";
  let log, _ = Vox_kernels.Check.run ~controls ~jobs ~files:[ "Lib.antt", text ] ~claims:Contract.claims () in
  keep ("antt.log", log);
  let read = Vox_kernels.Log.read ~wrong:(List.map fst wrong) ~core:(List.map fst Policy.core_changes) ~claims:Contract.claims log in
  Lock.same "AnTT" ~claims:Contract.claims ~reviewed:lock.antt_statements read.statements;
  List.length wrong

let policy_origin root =
  let origin = Yojson.Safe.from_file (Filename.concat root "examples/typesec/policy.json") in
  if Yojson.Safe.Util.member "sha256" origin <> `String (Sha256.file (Filename.concat root Unit.verified.source)) then
    failwith "the policy tables are not those that TypeSec generated"

let check ~jobs ~folder =
  let compiler = Compiler.find () in
  let root = Filename.concat folder "source" in
  let sources = Tree.copy ~into:root in
  let lock = Lock.read root in
  policy_origin root;
  Tree.build compiler ~jobs root Probes.targets;
  let program = Program.capture compiler root in
  Option.iter (fun problem -> raise (Vox_translate.Issue.Found problem)) (Program.problem program);
  let run = Run.program program.scheduler in
  if Z.gt (Z.mul (Z.of_int 2) run.limit) run.maximum then failwith "no room to count past the last chunk";
  if Z.lt run.limit (Z.of_int 256) then failwith "no room for a histogram of bytes";
  say "Built the sources and read %d functions" (List.length program.parts + 2);
  let file name =
    let path = match name with
      | "Scheduler" -> "proofs/Scheduler.lean"
      | "check.lean" -> "vox/suite/check.lean.in"
      | "check.antt" -> "vox/translate/templates/check.antt.in"
      | name -> "vox/proofs/" ^ name ^ ".antt" in
    List.assoc path sources in
  let refused, followed = edits compiler root program in
  let part f () = say "%s" (f ()) in
  let checks =
    [ part (fun () -> Printf.sprintf "AnTT proved %d claims and refused %d changed programs" (List.length Contract.claims)
               (antt lock ~jobs:(max 1 (jobs / 2)) ~file ~keep:(Files.write folder) program));
      part (fun () ->
        Lean.check lock ~root ~folder ~jobs:1 (Program.render_lean ~file program);
        Printf.sprintf "Lean proved %d claims" (List.length Lean.claims));
      part (fun () -> Printf.sprintf "%d calls of the compiled scheduler agree" (Run.compare_with run (Tree.program root Probes.probe)));
      part (fun () -> let s = Schedules.check run in Printf.sprintf "%d small calls have no wrong schedule among %d states" s.cases s.states);
      (fun () -> stale root);
      (fun () -> forged_pool compiler root) ]
    @ List.map (fun edit () -> arithmetic compiler ~jobs:2 sources edit) Run.edits in
  ignore (Tasks.map ~at_once:jobs (fun f -> f ()) (checks @ refused @ followed));
  say "The reader refused %d edits, and followed %d edits to the problem that they cause" (List.length refused) (List.length followed + List.length Run.edits);
  (* These measure what threads do, so nothing else runs beside them. *)
  let domains = Probes.run compiler ~jobs root in
  say "The compiled programs gave the expected answers on %d domains" domains;
  if List.exists (fun (path, text) -> Compiler.read_file path <> text) sources then failwith "the sources changed during the check"

let () =
  let jobs = ref (min 8 (Domain.recommended_domain_count ())) and out = ref "_build/suite" in
  Arg.parse [ "-j", Set_int jobs, "N  how many programs run at once"; "--out", Set_string out, "DIR  where to keep the proofs and the logs" ]
    (fun _ -> raise (Arg.Bad "unexpected argument")) "suite [-j N] [--out DIR]";
  if !jobs < 1 then (prerr_endline "expected a positive number of jobs"; exit 2);
  Files.make_folder !out;
  let folder = Filename.temp_dir ~temp_dir:(Unix.realpath !out) "check-" "" in
  say "Checking in %s" folder;
  let started = Unix.gettimeofday () in
  match check ~jobs:!jobs ~folder with
  | () -> say "Everything is as reviewed. This took %.0f s." (Unix.gettimeofday () -. started)
  | exception Vox_translate.Issue.Found problem -> prerr_endline (Problem.show problem); exit 1
  | exception Failure message -> prerr_endline message; exit 1
  | exception Vox_kernels.Check.Refused log -> prerr_endline log; exit 1
  | exception (Process.Unavailable message | Sys_error message) -> prerr_endline message; exit 2
  | exception Process.Timeout -> prerr_endline "a program didn't finish in time"; exit 2
