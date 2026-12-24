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
}

type kernels = files:(string * string) list -> claims:string list -> string * string

let temporary run =
  let root = Unix.realpath (Filename.temp_dir "vox-" "") in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; root ])) (fun () -> run root)

let compile ?runtime compiler (project : Project.t) sources =
  temporary @@ fun root ->
  let build = Compile.start ?runtime compiler root in
  let one ?only m =
    let name = Project.name m in
    Compile.module_ build ?only ~name ~source:(List.assoc name sources) ~signature:(List.assoc_opt (name ^ "i") sources) () in
  let libraries = List.map one (Project.closure project) in
  let caller = one ?only:project.only project in
  let report = if libraries = [] then caller else Compiler.set [ "libraries", `List libraries ] caller in
  report, Compile.finish build

let input_of (project : Project.t) sources report : Translate.project =
  let uses = List.map (fun (m : Project.t) -> Project.name m, List.map Project.name m.uses) (Project.closure project @ [ project ]) in
  let laws = List.filter (fun (name, _) -> Filename.check_suffix name ".antt") sources in
  { file = Project.name project; report = Decode.report report; uses; laws; offered = project.offered }

let input compiler project =
  let sources = Project.sources project in
  input_of project sources (fst (compile compiler project sources))

let translate ?moved ~cases project sources report = Translate.translate ?moved ~cases (input_of project sources report)

let audit ?(moved = []) project ~sources ~report ~objects (proof : Translate.proof) (log, library) =
  let { Vox_kernels.Log.binaries; statements; dependencies } = Vox_kernels.Log.read ~claims:(List.map fst proof.targets) log in
  proof.audit statements;
  { project; sources; report; objects; proof; statements; dependencies; binaries; library; log; moved }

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

let run ?runtime ?(progress = ignore) ~cases ~(kernels : kernels) compiler project =
  let sources = Project.sources project in
  progress "compile";
  let report, objects = compile ?runtime compiler project sources in
  let proof = translate ~cases project sources report in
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
        try check moved (translate ~moved ~cases project sources report)
        with
        | Issue.Found { code = "V110"; _ } as example -> raise example
        | Vox_kernels.Check.Refused _ | Issue.Found _ -> raise failed in
  if Project.sources project <> sources then failwith "input source changed during verification";
  audit ~moved project ~sources ~report ~objects proof output
