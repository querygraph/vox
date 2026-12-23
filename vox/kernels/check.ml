open Vox_system

exception Refused of string

type controls = { wrong : (string * string) list; core : (string * string) list }

let sources files = List.map (fun (name, text) -> "src/" ^ name, text) files
let send (tools : Tools.t) files = Tar.add tools.library files

(* The script finds these beside the sources. *)
let control_files { wrong; core } =
  let changes = String.concat "" (List.map (fun (claim, change) -> claim ^ " " ^ change ^ "\n") core) in
  List.map (fun (claim, text) -> "reject/" ^ claim ^ ".antt", text) wrong @ if core = [] then [] else [ "reject/decisions", changes ]

let run ?(controls = { wrong = []; core = [] }) ~jobs ~files ~claims () =
  let tools = Tools.find () in
  let show = List.concat_map (fun claim -> [ "--show"; "vox." ^ claim ]) claims in
  let script = [ "sh"; "-c"; Pins.file "antt.sh"; "vox"; tools.elaborator; tools.checker; string_of_int jobs ] in
  let command = Tools.wrap (tools.command @ script @ show) in
  let { Process.status; out; _ } = Process.run ~together:true ~input:(send tools (sources files @ control_files controls)) command in
  if status <> Exited 0 then raise (Refused out);
  (match tools.binaries with
   | Some expected when List.filteri (fun i _ -> i < 2) (String.split_on_char '\n' out) <> expected ->
     Process.unavailable "AnTT replay differs from the bundled tools"
   | _ -> ());
  out, tools.library_digest

let goals_script = {|set -eu
root=$(mktemp -d)
trap 'rm -r -- "$root"' EXIT
cd "$root"
tar xf -
echo '{"name":"vox","mounts":{"std":"antt/lib"}}' >antt-project.json
"$1" check --no-cache --goals -j "$2" src
|}

let goals ~jobs files =
  let tools = Tools.find () in
  let command = Tools.wrap (tools.command @ [ "sh"; "-c"; goals_script; "vox"; tools.elaborator; string_of_int jobs ]) in
  match Process.run ~input:(send tools (sources files)) command with
  | { status = Exited 1; out; _ } -> Some out
  | _ -> None
