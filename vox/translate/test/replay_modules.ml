(* Translate recorded modules, and compare every generated file byte for byte. *)
open Vox_translate
module J = Yojson.Safe.Util

type outcome = Same | Skipped | Different of string

let first_difference a b =
  let a = String.split_on_char '\n' a and b = String.split_on_char '\n' b in
  let rec go i a b =
    match a, b with
    | x :: a, y :: b when x = y -> go (i + 1) a b
    | x :: _, y :: _ -> Printf.sprintf "line %d\n  expected %s\n  got      %s" i x y
    | x, y -> Printf.sprintf "line %d, %d and %d lines left" i (List.length x) (List.length y) in
  go 1 a b

let compare_module input output =
  let file = J.to_string (J.member "name" input) in
  let sources = J.to_assoc (J.member "sources" input) in
  let laws = Option.map J.to_string (List.assoc_opt ("source/" ^ Filename.remove_extension file ^ ".antt") sources) in
  let cases = Option.value (J.to_int_option (J.member "cases" input)) ~default:4096 in
  let expected = if output = `Null then `Null else J.member "error" output in
  match Data_module.translate ~file ~laws ~cases (Decode.report (J.member "report" input)) with
  | None when output = `Null || J.member "error" output = `Null -> Skipped
  | None -> Different "not translated"
  | _ when output = `Null -> Different "expected no translation"
  | Some _ when expected <> `Null -> Different ("expected " ^ J.to_string (J.member "text" output))
  | Some proof ->
    let files = List.map (fun (name, text) -> name, J.to_string text) (J.to_assoc (J.member "files" output)) in
    let names l = List.sort compare (List.map fst l) in
    if names files <> names proof.files then Different ("files " ^ String.concat " " (names files))
    else
      let differs (name, text) =
        let got = List.assoc name proof.files in
        if got = text then None else Some (name ^ " " ^ first_difference text got) in
      let targets = List.map J.to_string (J.to_list (J.member "targets" output)) in
      (match List.find_map differs files with
       | Some difference -> Different difference
       | None when targets <> List.map fst proof.targets -> Different "targets"
       | None -> Same)
  | exception _ when expected = `String "crash" -> Same
  | exception (Issue.Found _ | Failure _ as error) ->
    let text =
      match error with
      | Issue.Found i ->
        Printf.sprintf "%s:%d:%d: %s %s" i.file i.span.first.line (i.span.first.column + 1) i.code i.message
      | Failure message -> message
      | _ -> assert false in
    (match J.member "text" output with
     | `String expected when expected = text -> Same
     | `String expected -> Different (Printf.sprintf "expected %s\n  got      %s" expected text)
     | _ -> Different ("refused with " ^ text))
  | exception error -> Different ("raised " ^ Printexc.to_string error)

let folder path =
  let file name = Yojson.Safe.from_file (Filename.concat path name) in
  Filename.basename path, file "input.json", file "output.json"

(* Each line has one recorded module. *)
let lines path =
  In_channel.with_open_bin path In_channel.input_all |> String.split_on_char '\n' |> List.filter (( <> ) "")
  |> List.mapi (fun i line ->
    let j = Yojson.Safe.from_string line in
    Printf.sprintf "%s:%d" (Filename.basename path) (i + 1), J.member "input" j, J.member "output" j)

let () =
  let paths = List.tl (Array.to_list Sys.argv) in
  let modules = List.concat_map (fun p -> if Sys.is_directory p then [ folder p ] else lines p) paths in
  let start = Unix.gettimeofday () in
  let results = List.map (fun (name, input, output) -> name, compare_module input output) modules in
  let seconds = Unix.gettimeofday () -. start in
  let count outcome = List.length (List.filter (fun (_, r) -> r = outcome) results) in
  let wrong = List.filter_map (function name, Different why -> Some (name, why) | _ -> None) results in
  List.iteri (fun i (name, why) -> if i < 12 then Printf.printf "%s: %s\n" name why) wrong;
  Printf.printf "%d the same, %d different, %d not translated yet, %.3f s\n" (count Same) (List.length wrong)
    (count Skipped) seconds;
  if wrong <> [] then exit 1
