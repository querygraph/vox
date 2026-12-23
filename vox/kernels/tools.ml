open Vox_system
module J = Yojson.Safe.Util

type t = {
  command : string list; elaborator : string; checker : string;
  library : string; library_digest : string; binaries : string list option;
}

let fail = Process.unavailable
let in_environment name = match Sys.getenv_opt name with Some "" | None -> None | found -> found
let places = [ "ANTT"; "ANTT_CORE"; "ANTT_BIN"; "ANTT_CONTAINER"; "ANTT_SSH" ]

(* The user's own file with local tools. The environment comes first, and the two never mix. A file
   that names another host is for the editor, where a person can see the host. *)
let on_file = lazy (
  let path = Filename.concat (Option.value (Sys.getenv_opt "HOME") ~default:"") ".config/vox/tools.json" in
  if List.exists (fun name -> in_environment name <> None) places || not (Sys.file_exists path) then []
  else
    match Yojson.Safe.from_file path with
    | `Assoc settings when (match List.assoc_opt "ANTT_SSH" settings with Some (`String s) -> s = "" | found -> found = None) ->
      let text (name, value) =
        match value with
        | `String value -> Some (name, value)
        | _ when name = "RATTLE" || List.mem name places -> fail "expected a string for %s in %s" name path
        | _ -> None in
      List.filter_map text settings
    | `Assoc _ -> []
    | _ | exception Yojson.Json_error _ -> fail "expected an object in %s" path)

let setting name =
  match in_environment name with
  | None when name = "RATTLE" || List.mem name places -> List.assoc_opt name (Lazy.force on_file)
  | found -> found

(* {1 The release} *)

let pin = lazy (Yojson.Safe.from_string (Pins.file "portable.json"))
let revision = lazy (J.to_string (J.member "rattle" (Yojson.Safe.from_string (Pins.file "contracts.lock.json"))))
let pinned path = List.fold_left (fun json name -> J.member name json) (Lazy.force pin) path
let pinned_text path = J.to_string (pinned path)
let archive = "vox-antt-linux-amd64.tar.gz"
let layer = lazy (pinned_text [ "layer" ])
let tag = lazy ("vox-antt:" ^ String.sub (Lazy.force layer) 0 20)

(* The bytes that were checked are the ones that are used. *)
let image path =
  if Filename.is_relative path then fail "VOX_ANTT_IMAGE must name an absolute path to %s" archive;
  if pinned_text [ "rattle" ] <> Lazy.force revision || (Unix.stat path).st_size <> J.to_int (pinned [ "files"; archive; "size" ]) then
    fail "wrong AnTT bundle version or size";
  let bytes = In_channel.with_open_bin path In_channel.input_all in
  if Sha256.string bytes <> pinned_text [ "files"; archive; "sha256" ] then fail "wrong SHA-256 for the AnTT image";
  bytes

let library_of image =
  let unpacked =
    match Process.run ~input:image [ "gzip"; "-dc" ] with
    | { status = Exited 0; out; _ } -> out
    | { err; _ } -> fail "%s" err in
  let layer = Tar.find (( = ) (Lazy.force layer ^ "/layer.tar")) unpacked in
  match Option.bind layer (Tar.find (( = ) "antt/library.tar")) with
  | None -> fail "missing AnTT standard library in %s" archive
  | Some library ->
    if Sha256.string library <> pinned_text [ "library" ] then fail "wrong AnTT library digest";
    library

(* {2 Docker} *)

(* A dead socket can accept a connection and then never answer. Only the setup is limited, since
   the time of a proof depends on the claim. *)
let ask ?input ~seconds command =
  try Process.run ?input ~seconds command
  with Process.Timeout ->
    fail "Docker did not respond within %.0f seconds. Check 'docker version' and wait for the local engine to be ready." seconds

(* Find the local socket once, even if the current context changes later. *)
let docker () =
  match Process.find "docker" with
  | None -> fail "Install Docker Desktop or Docker Engine and start it to verify with Vox."
  | Some docker ->
    let host =
      match setting "DOCKER_HOST", setting "DOCKER_CONTEXT" with
      | Some host, None -> host
      | _ ->
        match ask ~seconds:20. [ docker; "context"; "inspect"; "--format"; "{{.Endpoints.docker.Host}}" ] with
        | { status = Exited 0; out; _ } -> String.trim out
        | { err; _ } -> fail "Choose a local Docker context. %s" (String.trim err) in
    if not (String.starts_with ~prefix:"unix:///" host) then
      fail "Vox needs a local Docker socket. Choose a local context or configure a proof host explicitly.";
    [ docker; "--host"; host ]

let contains part whole =
  match Str.search_forward (Str.regexp_string part) whole 0 with _ -> true | exception Not_found -> false

(* The image that Docker has, if it is exactly the released one. *)
let loaded docker =
  match ask ~seconds:20. (docker @ [ "image"; "inspect"; Lazy.force tag ]) with
  | { status = Exited 0; out; _ } ->
    let image = match Yojson.Safe.from_string out with `List [ image ] -> image | _ -> `Null in
    let config = J.member "Config" image and id = J.to_string (J.member "Id" image) in
    let empty name = match J.member name config with `Null | `List [] | `Assoc [] -> true | _ -> false in
    let texts l = `List (List.map (fun s -> `String s) l) in
    if J.member "Os" image <> `String "linux" || J.member "Architecture" image <> `String "amd64"
       || J.member "Layers" (J.member "RootFS" image) <> texts [ "sha256:" ^ Lazy.force layer ]
       || not (Str.string_match (Str.regexp "^sha256:[0-9a-f]+$") id 0 && String.length id = 71)
       || not (empty "Entrypoint" && empty "Volumes")
       || J.member "Env" config <> texts [ "PATH=/antt/bin:/bin"; "HOME=/tmp" ]
       || J.member "WorkingDir" config <> `String "/tmp" then
      fail "unexpected existing Docker image %s. Check its identity before retrying." (Lazy.force tag);
    Some id
  | { err; _ } ->
    if contains "No such image" err || contains "No such object" err then None
    else fail "Start Docker and check the current local context. %s" (String.trim err)

let release path =
  let bytes = image path in
  let docker = docker () in
  let id =
    match loaded docker with
    | Some id -> id
    | None ->
      (match ask ~input:bytes ~seconds:120. (docker @ [ "image"; "load"; "--quiet" ]) with
       | { status = Exited 0; _ } -> ()
       | { err; _ } -> fail "Could not load the Vox checker. %s" (err));
      match loaded docker with Some id -> id | None -> fail "Docker did not load %s" (Lazy.force tag) in
  let isolated =
    [ "run"; "--rm"; "-i"; "--platform"; "linux/amd64"; "--pull=never"; "--user"; "10001:10001"; "--init";
      "--network"; "none"; "--read-only"; "--security-opt"; "no-new-privileges"; "--cap-drop"; "ALL";
      "--tmpfs"; "/tmp:rw,nosuid,nodev,mode=1777"; id ] in
  bytes, docker @ isolated

let programs = [ "/antt/bin/antt"; "/antt/bin/antt-core" ]
let released_binaries () =
  List.map (fun path -> Printf.sprintf "%s  %s" (pinned_text [ "executables"; Filename.basename path ]) path) programs

(* {1 A developer's own} *)

let library_at checkout =
  match Process.run [ "git"; "-C"; checkout; "archive"; Lazy.force revision; "antt/lib"; "antt/third_party" ] with
  | { status = Exited 0; out; _ } -> out
  | { err; _ } -> fail "%s" err

(* The shell on the other side sees one line, so quote each word of the command. *)
let quote word = "'" ^ String.concat "'\"'\"'" (String.split_on_char '\'' word) ^ "'"

let over_ssh host =
  if not (Str.string_match (Str.regexp "^[A-Za-z0-9_][A-Za-z0-9_.@-]*$") host 0) then
    fail "ANTT_SSH must name a host or SSH alias";
  [ "ssh"; "-T"; "-o"; "BatchMode=yes"; "-o"; "StrictHostKeyChecking=yes"; "-o"; "ConnectTimeout=10";
    "-o"; "ServerAliveInterval=20"; host ]

let own () =
  let default name value = Option.value (setting name) ~default:value in
  let checkout = default "RATTLE" (Filename.concat (Sys.getenv "HOME") "src/rattle") in
  let binaries = default "ANTT_BIN" (Filename.concat checkout "antt/target/release") in
  let command =
    match setting "ANTT_CONTAINER" with
    | Some container -> [ default "ANTT_DOCKER" "docker"; "exec"; "-i"; container; "nice"; "-n"; "15" ]
    | None -> [] in
  let library = library_at checkout in
  { command; elaborator = default "ANTT" (binaries ^ "/antt"); checker = default "ANTT_CORE" (binaries ^ "/antt-core");
    library; library_digest = Sha256.string library; binaries = None }

(* The released checker is beside the program in an installed Vox. A developer's settings come
   before that one, but not before one that the caller names. *)
let released () =
  match setting "VOX_ANTT_IMAGE" with
  | Some path -> Some path
  | None ->
    let own = List.exists (fun name -> setting name <> None) places in
    let beside = Filename.concat (Filename.dirname (Filename.dirname (Unix.realpath Sys.executable_name))) archive in
    if (not own) && Sys.file_exists beside then Some beside else None

let find () =
  match released () with
  | Some path ->
    let bytes, command = release path in
    { command; elaborator = List.nth programs 0; checker = List.nth programs 1; library = library_of bytes;
      library_digest = pinned_text [ "library" ]; binaries = Some (released_binaries ()) }
  | None -> own ()

(* Only an explicit setting of the user sends the program to another host. *)
let wrap command =
  match setting "ANTT_SSH" with
  | Some host -> over_ssh host @ [ String.concat " " (List.map quote command) ]
  | None -> command

let identity () =
  match released () with
  | Some path -> ignore (image path); released_binaries (), pinned_text [ "library" ]
  | None ->
    let t = own () in
    match Process.run (wrap (t.command @ [ "sha256sum"; "--"; t.elaborator; t.checker ])) with
    | { status = Exited 0; out; _ } ->
      (match String.split_on_char '\n' (String.trim out) with
       | [ _; _ ] as lines when List.for_all (fun l -> Str.string_match (Str.regexp "^[0-9a-f]+  .+") l 0 && Str.match_end () > 66) lines ->
         lines, t.library_digest
       | _ -> fail "could not identify both AnTT tools")
    | { err; _ } -> fail "%s" err
