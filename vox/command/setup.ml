(* Try each tool on something small, with everything that a real check uses. *)
open Vox_build
open Vox_system

let compiler () =
  let compiler = Compiler.find () in
  Checked.temporary @@ fun root ->
  let build = Compile.start compiler root in
  ignore (Compile.module_ build ~name:"setup.ml" ~source:"let same (x : bool) = x\n" ~signature:None ());
  ignore (Compile.finish build);
  Printf.sprintf "%s · %s" Compiler.version compiler.path

let antt () =
  let source = "data Bit : Type 0 where\n  on : Bit\nready : Bit\nready = on\n" in
  let log, _ = Vox_kernels.Check.run ~jobs:2 ~files:[ "Lib.antt", source ] ~claims:[ "ready" ] () in
  if (Vox_kernels.Log.read ~claims:[ "ready" ] log).statements <> [ "ready", "\"vox.Bit\"" ] then
    failwith "unexpected statement in the setup proof";
  "antt and antt-core · both kernels accepted ready · no axioms"

let checks () =
  let one (name, test) =
    match test () with
    | detail -> name, true, detail
    | exception (Failure m | Process.Unavailable m | Vox_kernels.Check.Refused m | Sys_error m) -> name, false, String.trim m
    | exception Vox_translate.Issue.Found i -> name, false, i.message
    | exception Process.Timeout -> name, false, "the setup check took too long" in
  List.map one [ "OxCaml", compiler; "AnTT", antt ]
