(* Make the Docker image that has both AnTT kernels, from pinned parts. It never builds a
   compiler or a kernel: tools/portable/inputs.json has the digest of everything that goes in. *)
open Vox_system
open Vox_kernels

let read = Vox_build.Compiler.read_file
let refuse format = Printf.ksprintf failwith format
let pins = lazy (Yojson.Safe.from_file "tools/portable/inputs.json")
let field name = Yojson.Safe.Util.member name (Lazy.force pins)
let text name = Yojson.Safe.Util.to_string (field name)
let digests name = List.map (fun (key, value) -> key, Yojson.Safe.Util.to_string value) (Yojson.Safe.Util.to_assoc (field name))

let pinned path sum = let bytes = read path in if Sha256.string bytes <> sum then refuse "wrong SHA-256 for %s" path else bytes

let output ?input command = match Process.run ?input command with
  | { status = Exited 0; out; _ } -> out
  | { err; _ } -> refuse "%s failed. %s" (String.concat " " command) err

let git rattle words = output ([ "git"; "-C"; rattle ] @ words)
let shown rattle path = git rattle [ "show"; text "rattle" ^ ":" ^ path ]
let below folder url = Filename.concat folder (Filename.basename url)

(* The packages of AnTT's Cargo.lock that come from crates.io: name, version and digest *)
let crates lock =
  let value key block =
    if Str.string_match (Str.regexp ("\\(.*\n\\)*" ^ key ^ " = \"\\([^\"]*\\)\"")) block 0 then Some (Str.matched_group 2 block) else None in
  let one block = match value "name" block, value "version" block, value "checksum" block with
    | Some name, Some version, Some sum -> Some (name, version, sum)
    | _ -> None in
  List.filter_map one (List.tl (Str.split_delim (Str.regexp_string "[[package]]\n") lock))

let crate_file inputs name version = Printf.sprintf "%s/cargo/registry/%s-%s.crate" inputs name version

(* Where the Debian image has each licence text *)
let notice name = if name = "gcc-14-copyright" then "doc/gcc-14-base/copyright" else "common-licenses/" ^ name

let fetch ~inputs ~rattle =
  Words.check (shown rattle);
  let get path url sum =
    if not (Sys.file_exists path) then begin
      Vox_build.Files.make_folder (Filename.dirname path);
      Printf.printf "Fetching %s\n%!" (Filename.basename path);
      let part = path ^ ".part" in
      ignore (output [ "curl"; "--fail"; "--location"; "--retry"; "2"; "--proto"; "=https"; "--silent"; "--show-error"; "--output"; part; url ]);
      ignore (pinned part sum);
      Sys.rename part path
    end;
    ignore (pinned path sum) in
  let debian = Filename.concat inputs "deb-13" in
  List.iter (fun (url, sum) -> get (below debian url) url sum) (digests "debian");
  List.iter (fun (url, sum) -> get (below inputs url) url sum) (digests "musl");
  List.iter (fun (name, version, sum) ->
      get (crate_file inputs name version) (Printf.sprintf "https://static.crates.io/crates/%s/%s-%s.crate" name name version) sum)
    (crates (shown rattle "antt/Cargo.lock"));
  let licenses = Filename.concat debian "licenses" in
  Vox_build.Files.make_folder licenses;
  let file name = Filename.concat licenses name in
  if not (List.for_all (fun (name, _) -> Sys.file_exists (file name)) (digests "debianNotices")) then begin
    let container = String.trim (output [ "docker"; "create"; "--platform"; "linux/amd64"; "--network"; "none"; text "debianImage"; "true" ]) in
    Fun.protect ~finally:(fun () -> ignore (output [ "docker"; "rm"; container ])) (fun () ->
        List.iter (fun (name, _) -> ignore (output [ "docker"; "cp"; container ^ ":/usr/share/" ^ notice name; file name ])) (digests "debianNotices"))
  end;
  List.iter (fun (name, sum) -> ignore (pinned (file name) sum)) (digests "debianNotices")

(* Files in the order of their names, then the links *)
let archive entries =
  let is_link = function _, Tar.Link _ -> true | _ -> false in
  let links, files = List.partition is_link (List.sort (fun (a, _) (b, _) -> compare a b) entries) in
  Tar.create (files @ links)

(* Each system's gzip puts its own number into the tenth byte. 255 is for an unknown one. *)
let compressed bytes =
  let result = Bytes.of_string (output ~input:bytes [ "gzip"; "-n"; "-6" ]) in
  Bytes.set result 9 '\255';
  Bytes.to_string result

let kernels ~inputs ~rattle ~binaries ~rust =
  let doc name bytes = "usr/share/doc/vox-antt/" ^ name, Tar.File bytes in
  let library = git rattle [ "archive"; text "rattle"; "antt/lib"; "antt/third_party" ] in
  if Sha256.string library <> text "library" then failwith "different AnTT library archive";
  let programs = List.map (fun (name, sum) -> "antt/bin/" ^ name, Tar.Program (pinned (Filename.concat binaries name) sum)) (digests "executables") in
  let own name = doc name (shown rattle name) in
  let is_notice name =
    let leaf = String.uppercase_ascii (Filename.basename name) in
    List.exists (fun prefix -> String.starts_with ~prefix leaf) [ "LICENSE"; "COPYRIGHT"; "AUTHORS"; "NOTICE" ] in
  let crate (name, version, sum) =
    let bytes = output ~input:(pinned (crate_file inputs name version) sum) [ "gzip"; "-dc" ] in
    let kept = Tar.all (fun path -> is_notice path || Filename.basename path = "Cargo.toml") bytes in
    if not (List.exists (fun (path, _) -> is_notice path) kept) then refuse "missing notices for %s" name;
    List.map (fun (path, bytes) -> doc ("crates/" ^ path) bytes) kept in
  let licenses = List.filter (fun n -> Filename.check_suffix n ".txt") (Array.to_list (Sys.readdir (Filename.concat rust "licenses"))) in
  let of_rust name = doc ("rust/" ^ name) (read (Filename.concat rust name)) in
  let musl = List.map (fun (url, sum) ->
      let tar = output ~input:(pinned (below inputs url) sum) [ "gzip"; "-dc" ] in
      match Tar.all (( = ) "musl-1.2.5/COPYRIGHT") tar with
      | [ _, bytes ] -> doc "musl/COPYRIGHT" bytes
      | _ -> failwith "musl has no notice") (digests "musl") in
  (("antt/library.tar", Tar.File library) :: programs)
  @ List.map own [ "NOTICE"; "antt/LICENSE"; "antt/NOTICE.md"; "antt/rust-toolchain.toml"; "antt/Cargo.toml"; "antt/Cargo.lock" ]
  @ List.concat_map crate (crates (shown rattle "antt/Cargo.lock"))
  @ (of_rust "COPYRIGHT-library.html" :: List.map (fun n -> of_rust ("licenses/" ^ n)) licenses)
  @ musl

let applets = [ "awk"; "basename"; "cat"; "cp"; "grep"; "mkdir"; "mktemp"; "mv"; "rm"; "sed"; "sh"; "sha256sum"; "sleep"; "tar"; "uname" ]

(* Only the parts of Debian that the kernels need to run. No script of a package runs. *)
let system inputs =
  let folder = Filename.concat inputs "deb-13" in
  let library = "usr/lib/x86_64-linux-gnu/" in
  let programs =
    [ "usr/bin/busybox", "bin/busybox"; library ^ "ld-linux-x86-64.so.2", "lib64/ld-linux-x86-64.so.2" ]
    @ List.map (fun n -> library ^ n, "lib/x86_64-linux-gnu/" ^ n) [ "libc.so.6"; "libm.so.6"; "libresolv.so.2"; "libgcc_s.so.1" ] in
  let notices = List.map (fun n -> let path = "usr/share/doc/" ^ n ^ "/copyright" in path, path) [ "busybox"; "libc6" ] in
  let wanted = programs @ notices in
  let packages, sources = List.partition (fun (url, _) -> Filename.check_suffix url ".deb") (digests "debian") in
  let plain path = if String.starts_with ~prefix:"./" path then String.sub path 2 (String.length path - 2) else path in
  let package (url, sum) =
    let path = below folder url in
    ignore (pinned path sum);
    let tar = output ~input:(output [ "ar"; "p"; path; "data.tar.xz" ]) [ "xz"; "-dc" ] in
    let entry (path, bytes) = List.assoc (plain path) wanted, if List.mem_assoc (plain path) programs then Tar.Program bytes else File bytes in
    List.map entry (Tar.all (fun path -> List.mem_assoc (plain path) wanted) tar) in
  let files = List.concat_map package packages in
  if List.length files <> List.length wanted then failwith "Debian runtime is incomplete";
  let licence (name, sum) = "usr/share/" ^ notice name, Tar.File (pinned (Filename.concat folder ("licenses/" ^ name)) sum) in
  let links = List.map (fun name -> "bin/" ^ name, Tar.Link "bin/busybox") applets in
  let source (url, sum) = Filename.basename url, Tar.File (pinned (below folder url) sum) in
  files @ List.map licence (digests "debianNotices") @ links, List.map source sources

let build ~inputs ~rattle ~binaries ~rust folder =
  Words.check (shown rattle);
  let runtime, sources = system inputs in
  let layer = archive (kernels ~inputs ~rattle ~binaries ~rust @ runtime) in
  let diff = Sha256.string layer in
  let strings values = `List (List.map (fun s -> `String s) values) in
  let config = Yojson.Safe.to_string (Yojson.Safe.sort (`Assoc [
      "architecture", `String "amd64"; "os", `String "linux";
      "rootfs", `Assoc [ "type", `String "layers"; "diff_ids", strings [ "sha256:" ^ diff ] ];
      "history", `List [ `Assoc [ "created_by", `String "Vox portable AnTT" ] ];
      "config", `Assoc [
        "User", `String "10001:10001"; "WorkingDir", `String "/tmp"; "Cmd", strings [ "antt"; "--help" ];
        "Env", strings [ "PATH=/antt/bin:/bin"; "HOME=/tmp" ];
        "Labels", `Assoc [
          "org.opencontainers.image.source", `String "https://github.com/querygraph/vox";
          "org.opencontainers.image.title", `String "AnTT for Vox"; "org.vox.rattle", `String (text "rattle") ] ] ])) in
  let name = Sha256.string config ^ ".json" and tag = "vox-antt:" ^ String.sub diff 0 20 in
  let manifest = Yojson.Safe.to_string (`List [ `Assoc [
      "Config", `String name; "Layers", strings [ diff ^ "/layer.tar" ]; "RepoTags", strings [ tag ] ] ]) in
  let image = compressed (archive [ name, Tar.File config; "manifest.json", Tar.File manifest; diff ^ "/layer.tar", Tar.File layer ]) in
  Printf.printf "tag %s\nlayer %s\n" tag diff;
  let one (name, bytes) =
    Vox_build.Files.write folder (name, bytes);
    Printf.printf "%s  %s, %d bytes\n" (Sha256.string bytes) name (String.length bytes) in
  List.iter one [ Site.image, image; Site.sources, archive sources ]
