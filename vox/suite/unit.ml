(* The compiled units that the proofs are about, in a private copy of the sources. *)
open Vox_system
open Vox_build
module J = Yojson.Safe.Util

(* The source, its objects without an extension, and what the reader should look for in it. *)
type t = { source : string; objects : string; kind : string }

let core name kind = { source = "lib/" ^ String.lowercase_ascii name ^ ".ml"; objects = "lib/.leanox_core.objs/native/leanox_core__" ^ name; kind }
let aurox name = { source = "aurox/" ^ String.lowercase_ascii name ^ ".ml"; objects = "aurox/.aurox.objs/native/aurox__" ^ name; kind = String.lowercase_ascii name }
let interface name kind = { source = "aurox/" ^ String.lowercase_ascii name ^ ".mli"; objects = "aurox/.aurox.objs/byte/aurox__" ^ name; kind }
let typesec name kind =
  { source = "examples/typesec/" ^ String.lowercase_ascii name ^ ".ml"; objects = "examples/typesec/.test_recall.eobjs/native/dune__exe__" ^ name; kind }

let parallel = core "Parallel" "parallel"
let worker = { parallel with kind = "worker" }
let pool = { parallel with kind = "pool" }
let stream = core "Record_stream" "stream"
let caller = { source = "vox/probe/probe.ml"; objects = "vox/probe/.probe.eobjs/native/dune__exe__Probe"; kind = "client" }
let aurox_parallel = { (aurox "Parallel") with kind = "aurox" }
let scheduler = aurox "Scheduler"
let histogram = aurox "Histogram"
let ordered = aurox "Ordered"
let first = aurox "First"
let snapshot = aurox "Snapshot"
let parallel_interface = interface "Parallel" "parallel-interface"
let scheduler_interface = interface "Scheduler" "signature"
let snapshot_interface = interface "Snapshot" "snapshot-interface"
let verified = typesec "Verified" "decisions"
let recall = typesec "Recall" "recall"
let ranked = typesec "Ranked" "ranked"
let queries = typesec "Queries" "queries"

let is_interface unit = Filename.check_suffix unit.source ".mli"
let built root = Filename.concat root "_build/default"
(* The compiler ran there. The folder of an installed library is absolute. *)
let from_build root path = if Filename.is_relative path then Filename.concat (built root) path else path
let annotation unit = unit.objects ^ if is_interface unit then ".cmti" else ".cmt"

let read_as unit ~source ~annotation : Yojson.Safe.t =
  let open Vox_reader in
  let signature name path check = Reading.interface name path check source annotation in
  (match unit.kind with
   | "signature" -> signature "Aurox__Scheduler" unit.source Signatures.scheduler
   | "parallel-interface" -> signature "Aurox__Parallel" unit.source Signatures.parallel
   | "snapshot-interface" -> signature "Aurox__Snapshot" unit.source Signatures.snapshot
   | kind -> Reading.inspect kind source annotation
   :> Yojson.Safe.t)

let read root unit = read_as unit ~source:(Filename.concat root unit.source) ~annotation:(Filename.concat (built root) (annotation unit))

(* {1 The command that compiled it} *)

let arguments root unit = Array.to_list (Cmt_format.read_cmt (Filename.concat (built root) (annotation unit))).cmt_args

let rec pairs = function a :: (b :: _ as rest) -> (a, b) :: pairs rest | _ -> []
let options name args = List.filter_map (fun (flag, value) -> if flag = name then Some value else None) (pairs args)

(* The report of a unit, once it is known that this is what the release compiler made of this source. *)
let capture (compiler : Compiler.t) root unit =
  let report = read root unit and args = arguments root unit in
  let tree = built root in
  let interface = match options "-cmi-file" args with [ path ] -> path | _ -> "" in
  if Unix.realpath (List.hd args) <> compiler.path
     || options "-o" args <> [ unit.objects ^ ".cmx" ]
     || options "-impl" args <> [ unit.source ]
     || List.mem "-stop-after" args
     || (Filename.dirname unit.source <> "vox/probe" && not (List.mem "-O3" args)) then
    failwith ("expected a native release build of " ^ unit.source);
  if Compiler.read_file (Filename.concat tree unit.source) <> Compiler.read_file (Filename.concat root unit.source) then
    failwith ("unexpected preprocessing of " ^ unit.source);
  if (not (Filename.is_relative interface)) || List.mem ".." (String.split_on_char '/' interface)
     || Filename.basename interface <> Filename.basename unit.objects ^ ".cmi" then
    failwith ("unexpected interface for " ^ unit.source);
  let search = List.map (from_build root) (options "-I" args) @ [ compiler.standard_library ] in
  ignore (Compiler.interfaces report ~search ~known:[]);
  report

let imported name report = J.member name (J.member "imports" report)

(* Both units were compiled against the same interface of the first. *)
let same_import base user =
  let name = J.to_string (J.member "unit" base) in
  match imported name base with
  | `String _ as digest when imported name user = digest -> ()
  | _ -> failwith (Printf.sprintf "%s was compiled with another %s" (J.to_string (J.member "unit" user)) name)

(* {1 Edits} *)

let replace_once file text (from, into) =
  match Str.bounded_split_delim (Str.regexp_string from) text 3 with
  | [ before; after ] -> before ^ into ^ after
  | _ -> failwith (Printf.sprintf "%s changed. Review the edit of %S." file from)

let source root unit = Compiler.read_file (Filename.concat root unit.source)
let edited root unit changes = List.fold_left (replace_once unit.source) (source root unit) changes

(* What the reader says about another text of the unit, typed with the same options and against the
   same interfaces. *)
let retype (compiler : Compiler.t) root unit text =
  let folder = Filename.temp_dir "vox-edit-" "" in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; folder ])) @@ fun () ->
  Files.write folder (unit.source, text);
  let absolute = from_build root in
  let explicit = (not (is_interface unit)) && Sys.file_exists (Filename.concat root (unit.source ^ "i")) in
  let rec keep = function
    | "-I" :: path :: rest -> "-I" :: absolute path :: keep rest
    (* Without an interface an edit may change the inferred one. *)
    | "-cmi-file" :: path :: rest when explicit -> "-cmi-file" :: absolute path :: keep rest
    | "-open" :: name :: rest -> "-open" :: name :: keep rest
    | "-no-alias-deps" :: rest -> "-no-alias-deps" :: keep rest
    | _ :: rest -> keep rest
    | [] -> [] in
  let output = Filename.basename unit.objects in
  let kind, extension = if is_interface unit then "-intf", ".cmi" else "-impl", ".cmx" in
  let command =
    [ compiler.path; "-bin-annot"; "-stop-after"; "typing" ] @ keep (arguments root unit) @ [ "-o"; output ^ extension; "-c"; kind; unit.source ] in
  (match Process.run ~directory:folder ~environment:(Compiler.environment ()) command with
   | { status = Exited 0; _ } -> ()
   | { err; _ } -> failwith (Printf.sprintf "an edit of %s has a type error.\n%s" unit.source err));
  let annotation = Filename.concat folder (Filename.basename (annotation unit)) in
  read_as unit ~source:(Filename.concat folder unit.source) ~annotation

(* The reader has to refuse this edit, for this reason. *)
let refuse compiler root unit (edit : Controls.t) =
  match retype compiler root unit (edited root unit edit.changes) with
  | exception Failure message when Vox_translate.Text.contains edit.reason message -> ()
  | exception Failure message -> failwith (Printf.sprintf "%s: %s was refused, but not for %s\n%s" unit.source edit.name edit.reason message)
  | _ -> failwith (Printf.sprintf "%s: the reader accepted %s" unit.source edit.name)
