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

let translate ~cases project sources report = Translate.translate ~cases (input_of project sources report)

let audit project ~sources ~report ~objects (proof : Translate.proof) (log, library) =
  let { Vox_kernels.Log.binaries; statements; dependencies } = Vox_kernels.Log.read ~claims:(List.map fst proof.targets) log in
  proof.audit statements;
  { project; sources; report; objects; proof; statements; dependencies; binaries; library; log }

let run ?runtime ?(progress = ignore) ~cases ~(kernels : kernels) compiler project =
  let sources = Project.sources project in
  progress "compile";
  let report, objects = compile ?runtime compiler project sources in
  let proof = translate ~cases project sources report in
  progress "kernels";
  let output =
    try kernels ~files:proof.files ~claims:(List.map fst proof.targets)
    with Vox_kernels.Check.Refused output -> raise (Failed { project; sources; report; proof; output }) in
  if Project.sources project <> sources then failwith "input source changed during verification";
  audit project ~sources ~report ~objects proof output
