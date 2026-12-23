open Vox_system
open Compiler

type t = {
  compiler : Compiler.t;
  folder : string;
  aurox : (Yojson.Safe.t * (string * string) list) Lazy.t;
  mutable uses_aurox : bool;
  mutable resolved : (string * string) list;  (* The interface file of each unit before. *)
  mutable files : (string * string) list;
}

let start ?runtime compiler root =
  let folder = Filename.concat root "client" in
  Sys.mkdir folder 0o755;
  let aurox = match runtime with Some get -> Lazy.from_fun get | None -> lazy (Runtime.build compiler ~root) in
  { compiler; folder; aurox; uses_aurox = false; resolved = []; files = [] }

let add t (name, bytes) = t.files <- (name, bytes) :: List.remove_assoc name t.files
let path t name = Filename.concat t.folder name
let of_module name extension = Filename.remove_extension name ^ extension

(* Aurox has to be beside the module before the compiler can find it. Whether a call really is
   the one from Aurox is decided later, by the identity of its declaration. *)
let supply t name =
  let taken = List.map String.lowercase_ascii Runtime.units in
  if List.exists (fun unit -> List.mem (String.lowercase_ascii unit) taken) (Filename.remove_extension name :: List.map fst t.resolved) then
    failwith "choose unit names distinct from Aurox and its scheduler";
  t.uses_aurox <- true;
  List.iter (fun (name, bytes) -> write_file (path t name) bytes; add t (name, bytes)) (snd (Lazy.force t.aurox))

let compile t name text =
  write_file (path t name) text;
  let command = [ t.compiler.path; "-O3"; "-bin-annot"; "-c"; name ] in
  let once () = Process.run ~directory:t.folder ~environment:(environment ()) command in
  let result = once () in
  let result =
    if result.status <> Exited 0 && (not t.uses_aurox) && Vox_translate.Text.contains "Unbound module Aurox" result.err then begin
      supply t name;
      once ()
    end
    else result in
  if result.status <> Exited 0 then Messages.typing name result.err;
  command

(* Tie the report to the invocation and to each interface that it used. *)
let bind t ~name ~text ~command report =
  if get "argv" report <> `List (List.map (fun a -> `String a) command) || read_file (path t name) <> text then
    failwith "changed compiler invocation or source";
  let own = Compiler.unit_name name, path t (of_module name ".cmi") in
  let search = (if t.uses_aurox then [ t.folder ] else []) @ [ t.compiler.standard_library ] in
  set [ "interfaces", interfaces report ~search ~known:(own :: t.resolved) ] report

let module_ t ?only ~name ~source ~signature () =
  if t.resolved <> [] && Sys.file_exists (path t (of_module name ".cmi")) then
    failwith "each compilation unit needs its own name";
  let interface = of_module name ".mli" in
  let public_command = Option.map (compile t interface) signature in
  let command = compile t name source in
  let read : Yojson.Safe.t =
    let files = Option.map (fun _ -> path t interface, path t (of_module name ".cmti")) signature in
    try
      (Vox_reader.Reading.inspect ~providers:(List.rev_map fst t.resolved) ?signature:files ?request:only "module"
        (path t name) (path t (of_module name ".cmt")) :> Yojson.Safe.t)
    with Failure message ->
      let in_interface = signature <> None && String.starts_with ~prefix:(interface ^ ":") message in
      Messages.unsupported (if in_interface then interface else name) message in
  let read =
    match signature, public_command with
    | Some text, Some command -> set [ "signature", bind t ~name:interface ~text ~command (get "signature" read) ] read
    | _ -> read in
  let read =
    if t.uses_aurox then begin
      let report, unused = Runtime.selected (fst (Lazy.force t.aurox)) read in
      t.files <- List.filter (fun (name, _) -> not (List.mem name unused)) t.files;
      set [ "parallel", report ] read
    end
    else read in
  let report = bind t ~name ~text:source ~command read in
  let extensions = [ ".cmi"; ".cmx"; ".o"; ".cmt" ] @ if signature = None then [] else [ ".cmti" ] in
  let made = List.map (fun extension -> let file = of_module name extension in file, read_file (path t file)) extensions in
  List.iter (add t) made;
  if get "intBits" report <> `Int t.compiler.int_size then failwith "native compiler and reader disagree on integer width";
  let unit = Compiler.unit_name name in
  if signature <> None then begin
    let public = get "signature" report and cmi = `String (Sha256.string (List.assoc (of_module name ".cmi") made)) in
    let agrees json = get unit (get "imports" json) = get "digest" public && get unit (get "interfaces" json) = cmi in
    if not (get "unit" report = get "unit" public && agrees report && agrees public) then
      failwith "typed signature, implementation and native interface disagree";
    t.resolved <- (unit, path t (of_module name ".cmi")) :: t.resolved
  end;
  set [ "compiler", `Assoc [ "version", `String Compiler.version; "blake256", `String t.compiler.digest ] ] report

let finish t =
  Compiler.unchanged t.compiler;
  if List.exists (fun (file, bytes) -> read_file (path t file) <> bytes) t.files then
    failwith "changed object during the build";
  List.rev t.files
