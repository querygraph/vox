(* A copy of the sources that nobody else can change, built with the release options. *)
open Vox_system
open Vox_build

(* What the build and the proofs read. The rest of the repository stays out. *)
let folders = [ "lib"; "aurox"; "examples/typesec"; "proofs"; "vox/probe"; "vox/proofs"; "vox/suite"; "vox/kernels"; "vox/translate/templates" ]
let files = [ "dune-project"; "lean-toolchain"; "test/reader_test.ml"; "vox/contracts.json"; "vox/contracts.lock.json"; "vox/translate/arithmetic.ml"; "vox/translate/scheduler.ml" ]

(* These belong to other programs, which the build must not see. *)
let skipped = [ "vox/suite/dune"; "vox/kernels/dune" ]

let copy ~into =
  let listed = Process.run ([ "git"; "ls-files"; "-z"; "--cached"; "--others"; "--exclude-standard"; "--" ] @ folders @ files) in
  if listed.status <> Exited 0 then failwith listed.err;
  let present path = path <> "" && (not (List.mem path skipped)) && Sys.file_exists path in
  let paths = List.filter present (String.split_on_char '\000' listed.out) in
  let read path = path, Compiler.read_file path in
  let texts = List.map read paths in
  List.iter (Files.write into) texts;
  texts

let environment jobs = [ "LEANOX_VOX", "1"; "OCAMLPARAM", "_,bin-annot=1"; "LEANOX_MAX_DOMAINS", string_of_int jobs ]

(* Dune runs the compiler that it finds first, so put the checked one there. *)
let program_environment (compiler : Compiler.t) jobs =
  let mine = environment jobs @ [ "PATH", Filename.dirname compiler.path ^ ":" ^ Option.value (Sys.getenv_opt "PATH") ~default:"" ] in
  mine @ List.filter (fun (name, _) -> not (List.mem_assoc name mine)) (Process.environment ())

let build compiler ~jobs root targets =
  let command =
    [ "dune"; "build"; "--root"; "."; "-j"; string_of_int jobs; "--profile=release"; "--cache=disabled"; "--sandbox=none" ] @ targets in
  match Process.run ~directory:root ~environment:(program_environment compiler jobs) command with
  | { status = Exited 0; _ } -> ()
  | { err; _ } -> failwith ("the build failed.\n" ^ err)

let program root name = Filename.concat root ("_build/default/" ^ name)

let output ?(arguments = []) compiler ~jobs root name =
  match Process.run ~environment:(program_environment compiler jobs) ~seconds:180. (program root name :: arguments) with
  | { status = Exited 0; out; _ } -> String.trim out
  | { out; err; _ } -> failwith (Printf.sprintf "%s failed.\n%s%s" name out err)
