(* The download page, from a release that was already checked. *)
open Vox_system

let here = "docs/start"
let image = "vox-antt-linux-amd64.tar.gz"
let sources = "vox-antt-debian-sources.tar"

(* The program vox contains GMP, whose license asks for its source beside every release. See THIRD-PARTY.txt. *)
let gmp = "vox-gmp-sources.tar", "cf5985b4ff6e97e696d08e82628d59623e338b88bd4f59cf66a4086a01ed3ff2"
let read = Vox_build.Compiler.read_file
let refuse format = Printf.ksprintf failwith format

(* VS Code's name for each machine *)
let platforms = [ "darwin-arm64"; "darwin-x64"; "linux-x64" ]

let replaced text values =
  let one text (name, value) = String.concat value (Str.split_delim (Str.regexp_string ("@" ^ name ^ "@")) text) in
  List.fold_left one text values

let rendered template values =
  let text = replaced (read (Filename.concat here template)) values in
  match Str.search_forward (Str.regexp "@[A-Z_0-9]+@") text 0 with
  | _ -> refuse "%s has nothing for %s" template (Str.matched_string text)
  | exception Not_found -> text

let member file name =
  match Process.run [ "unzip"; "-p"; file; "extension/" ^ name ] with
  | { status = Exited 0; out; _ } -> out
  | _ -> refuse "%s has no %s" file name

(* The page's own script is TypeScript. The compiler is the one that builds the editor. *)
let script name =
  let compiler = "editors/node_modules/typescript/bin/tsc" in
  if not (Sys.file_exists compiler) then failwith "Run `npm ci` in editors first.";
  let out = Filename.temp_dir "vox-site" "" in
  let file = Filename.concat out (name ^ ".js") in
  Fun.protect ~finally:(fun () -> if Sys.file_exists file then Sys.remove file; Sys.rmdir out) (fun () ->
    match Process.run [ "node"; compiler; "-p"; here; "--outDir"; out ] with
    | { status = Exited 0; _ } -> read file
    | { out; err; _ } -> refuse "%s.ts does not compile\n%s%s" name out err)

let version () =
  let field name json = Yojson.Safe.Util.(to_string (member name json)) in
  let extension = field "version" (Yojson.Safe.from_file "editors/vscode/package.json") in
  let guide = field "value" (Yojson.Safe.Util.member "version" (Yojson.Safe.from_file "book.build.json")) in
  if extension <> guide then refuse "The extension is %s and the Guide is %s" extension guide;
  extension

(* The page's sums, checked against what the release itself published. *)
let published downloads =
  let line text = match String.split_on_char ' ' text with [ sum; ""; name ] -> name, sum | _ -> refuse "unexpected checksum line %s" text in
  let all = List.map line (List.filter (( <> ) "") (String.split_on_char '\n' (read (Filename.concat downloads "SHA256SUMS")))) in
  if List.length (List.sort_uniq compare (List.map fst all)) <> List.length all then failwith "a file has two checksums";
  all

let build ~preview downloads folder =
  let version = version () in
  let pin name =
    let files = Yojson.Safe.Util.(member "files" (Yojson.Safe.from_file "vox/kernels/portable.json")) in
    Yojson.Safe.Util.(to_string (member "sha256" (member name files))) in
  let extension platform =
    let name = Printf.sprintf "vox-%s-%s.vsix" version platform in
    let path = Filename.concat downloads name in
    if preview && not (Sys.file_exists path) then None
    else begin
      let package = Yojson.Safe.from_string (member path "package.json") in
      List.iter (fun (key, value) -> if Yojson.Safe.Util.member key package <> `String value then refuse "%s has another %s" name key)
        [ "name", "vox"; "publisher", "querygraph"; "version", version ];
      if Sha256.string (member path ("tool/" ^ image)) <> pin image then refuse "%s has a checker that nobody reviewed" name;
      List.iter (fun file -> ignore (member path file)) [ "LICENSE.txt"; "NOTICE.txt"; "THIRD-PARTY.txt"; "tool/bin/vox"; "example/volume.ml"; "example/privacy.ml" ];
      Some (platform, name, read path)
    end in
  let extensions = List.filter_map extension platforms in
  if extensions = [] then refuse "%s has no VSIX" downloads;
  let _, first, _ = List.hd extensions in
  let checker = member (Filename.concat downloads first) ("tool/" ^ image) in
  let files = (image, checker) :: List.map (fun (_, name, bytes) -> name, bytes) extensions in
  let sums = List.map (fun (name, bytes) -> name, Sha256.string bytes) files in
  if not preview then begin
    let published = published downloads in
    let same (name, sum) = if List.assoc_opt name published <> Some sum then refuse "the release has another %s" name in
    let beside = [ sources, pin sources; gmp ] in
    List.iter same (beside @ sums);
    List.iter (fun (name, _) -> same (name, Sha256.file (Filename.concat downloads name))) beside
  end;
  let size bytes = Printf.sprintf "%.1f" (float (String.length bytes) /. 1048576.) in
  let slot platform = String.uppercase_ascii (String.map (function '-' -> '_' | c -> c) platform) in
  let about platform = match List.find_opt (fun (p, _, _) -> p = platform) extensions with
    | Some (_, _, bytes) -> [ slot platform ^ "_SHA256", Sha256.string bytes; slot platform ^ "_SIZE", size bytes ]
    | None -> [ slot platform ^ "_SHA256", "none"; slot platform ^ "_SIZE", "?" ] in
  let values = [ "VERSION", version; "IMAGE_SHA256", Sha256.string checker; "IMAGE_SIZE", size checker ] @ List.concat_map about platforms in
  (* The page and the Guide show the same commands. *)
  let guide = read "GUIDE.md" in
  let setup (key, option) =
    let script = replaced (String.trim (read (Filename.concat here "mac-setup.sh.in"))) [ "VERSION", version; "OPTION", option ] in
    if (not preview) && Guide.count ("```sh\n" ^ script ^ "\n```") guide <> 1 then refuse "%s must match the Guide" key;
    key, replaced script [] |> Str.global_replace (Str.regexp "&") "&amp;" |> Str.global_replace (Str.regexp "<") "&lt;" |> Str.global_replace (Str.regexp ">") "&gt;" in
  let scripts = [ "install-cli.sh", rendered "install-cli.sh.in" values; "mac-oxcaml.sh", read (Filename.concat here "mac-oxcaml.sh") ] in
  let sums = List.sort compare (sums @ List.map (fun (name, text) -> name, Sha256.string text) scripts) in
  let list = String.concat "" (List.map (fun (name, sum) -> sum ^ "  " ^ name ^ "\n") sums) in
  let copied = List.map (fun name -> name, read (Filename.concat here name)) [ "style.css"; "vox.svg" ] in
  let copied = ("copy.js", script "copy") :: copied in
  let page = rendered "index.html.in" (values @ List.map setup [ "MAC_SETUP", ""; "TYPESEC_SETUP", " --typesec" ]) in
  if Sys.file_exists folder then refuse "%s exists already" folder;
  List.iter (Vox_build.Files.write folder)
    ([ ".nojekyll", ""; "index.html", page; "SHA256SUMS", list; "vox-headboard.png", read "cover/vox-headboard.png" ]
     @ copied @ files @ scripts @ List.map (fun (name, text) -> version ^ "/" ^ name, text) scripts);
  Printf.printf "Vox %s %s at %s\n%s" version (if preview then "preview" else "release") folder list
