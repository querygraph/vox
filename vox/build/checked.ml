open Vox_system
open Vox_translate

type refused = {
  project : Project.t; sources : Project.sources; report : Yojson.Safe.t; proof : Translate.proof; output : string;
}

exception Failed of refused

type t = {
  project : Project.t; sources : Project.sources; report : Yojson.Safe.t; objects : (string * string) list;
  proof : Translate.proof; statements : (string * string) list; dependencies : (string * int) list;
  binaries : string list; library : string; log : string;
  moved : string list;
  alone : bool;
}

type kernels = files:(string * string) list -> claims:string list -> string * string

let temporary run =
  let root = Unix.realpath (Filename.temp_dir "vox-" "") in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; root ])) (fun () -> run root)

let compile ?runtime ?helped compiler (project : Project.t) sources =
  temporary @@ fun root ->
  let build = Compile.start ?runtime compiler root in
  let one ?only ?helped m =
    let name = Project.name m in
    Compile.module_ build ?only ?helped ~name ~source:(List.assoc name sources) ~signature:(List.assoc_opt (name ^ "i") sources) () in
  let libraries = List.map one (Project.closure project) in
  let caller = one ?only:project.only ?helped project in
  let report = if libraries = [] then caller else Compiler.set [ "libraries", `List libraries ] caller in
  report, Compile.finish build

let input_of ?(alone = false) (project : Project.t) sources report : Translate.project =
  let uses = List.map (fun (m : Project.t) -> Project.name m, List.map Project.name m.uses) (Project.closure project @ [ project ]) in
  let laws = List.filter (fun (name, _) -> Filename.check_suffix name ".antt") sources in
  { file = Project.name project; report = Decode.report report; uses; laws; offered = project.offered && not alone }

let input compiler project =
  let sources = Project.sources project in
  input_of project sources (fst (compile compiler project sources))

let translate ?alone ?moved ~cases project sources report = Translate.translate ?moved ~cases (input_of ?alone project sources report)

let audit ?(alone = false) ?(moved = []) project ~sources ~report ~objects (proof : Translate.proof) (log, library) =
  let { Vox_kernels.Log.binaries; statements; dependencies } = Vox_kernels.Log.read ~claims:(List.map fst proof.targets) log in
  proof.audit statements;
  { project; sources; report; objects; proof; statements; dependencies; binaries; library; log; moved; alone }

(* The properties whose proofs AnTT refused. *)
let unproved (proof : Translate.proof) output =
  let place = Str.regexp ": in `\\([^`]*\\)`:" in
  let rec find from =
    match Str.search_forward place output from with
    | exception Not_found -> []
    | _ -> let name = Str.matched_group 1 output in name :: find (Str.match_end ()) in
  let claims = find 0 in
  let refused (f : Program.func) = List.exists (Induction.belongs f) claims in
  List.map (fun (f : Program.func) -> f.name) (List.filter refused (Splits.marked proof.contents.client))

(* Nobody links to the proof of such a library, so it can have the one that it has alone: see [Translate.unlinked]. *)
let unlinked (project : Project.t) sources report =
  project.offered && (try Translate.unlinked (input_of project sources report) with Issue.Found _ | Failure _ -> false)

let run ?runtime ?(progress = ignore) ~cases ~(kernels : kernels) compiler project =
  let sources = Project.sources project in
  let compiled ?helped () = progress "compile"; compile ?runtime ?helped compiler project sources in
  let prove ?alone (report, objects) =
    let translate ?moved () = translate ?alone ?moved ~cases project sources report in
    let proof = translate () in
    progress "kernels";
    let check moved (proof : Translate.proof) = moved, proof, kernels ~files:proof.files ~claims:(List.map fst proof.targets) in
    let moved, proof, output =
      try check [] proof
      with Vox_kernels.Check.Refused output ->
        let failed = Failed { project; sources; report; proof; output } in
        match proof.instead, unproved proof output with
        | Some problem, _ -> raise (Issue.Found problem)
        | None, [] -> raise failed
        | None, moved ->
          (* The other prover may know what to do, or find an example of what goes wrong. If it doesn't,
             the first answer says more. *)
          try check moved (translate ~moved ())
          with
          | Issue.Found { code = "V110"; _ } as example -> raise example
          | Vox_kernels.Check.Refused _ | Issue.Found _ -> raise failed in
    if Project.sources project <> sources then failwith "input source changed during verification";
    audit ?alone ~moved project ~sources ~report ~objects proof output in
  let first = compiled () in
  let attempt ?alone () =
    try prove ?alone first with
    | (Issue.Found { code = "V302" | "V402"; _ } | Failed _) as problem when project.only <> None ->
      (* One function without the properties in front of it may lack their help. *)
      let trap = Printexc.get_raw_backtrace () in
      let helped () = let more = compiled ~helped:true () in if fst more = fst first then None else Some (prove ?alone more) in
      match helped () with
      | Some proof -> proof
      | None | exception (Issue.Found _ | Failed _) -> Printexc.raise_with_backtrace problem trap in
  try attempt () with
  | (Issue.Found { code = "V302" | "V402"; _ } | Failed _) as problem when unlinked project sources (fst first) ->
    (* The form that a caller could link to has no proof. The one that the library has alone knows more about
       integers next to a record. An input that it finds against a rule stands. If it has no proof either, the
       first answer says more. *)
    let trap = Printexc.get_raw_backtrace () in
    try attempt ~alone:true () with
    | Issue.Found { code = "V110"; _ } as example -> raise example
    | Issue.Found _ | Failed _ -> Printexc.raise_with_backtrace problem trap
