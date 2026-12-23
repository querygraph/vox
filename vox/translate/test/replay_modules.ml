(* Translate recorded modules, and compare every generated file byte for byte. *)
open Vox_translate
module J = Yojson.Safe.Util

(* A skipped module needs a part that isn't in OxCaml yet. Keep what Python said about it. *)
type outcome = Same | Skipped of string | Different of string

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
  let said name = if output = `Null then `Null else J.member name output in
  let expected = said "error" in
  let uses = match J.member "uses" input with `Null -> [] | uses -> J.to_assoc uses in
  let uses = List.map (fun (file, below) -> file, List.map J.to_string (J.to_list below)) uses in
  let offered = J.member "offered" input = `Bool true in
  match
    Translate.translate ~cases { file; report = Decode.report (J.member "report" input); uses; offered; laws }
  with
  | None ->
    let words = String.split_on_char ' ' (Option.value (J.to_string_option (said "text")) ~default:"") in
    let code word = String.length word = 4 && word.[0] = 'V' in
    Skipped (if output = `Null || expected = `Null then "accepted" else Option.value (List.find_opt code words) ~default:"other")
  | _ when output = `Null -> Different "expected no translation"
  | Some _ when expected <> `Null -> Different ("expected " ^ J.to_string (said "text"))
  | Some proof ->
    let files = List.map (fun (name, text) -> name, J.to_string text) (J.to_assoc (said "files")) in
    let names l = List.sort compare (List.map fst l) in
    if names files <> names proof.files then Different ("files " ^ String.concat " " (names files))
    else
      let differs (name, text) =
        let got = List.assoc name proof.files in
        (* The committed cases leave out the texts that only repeat vox/*.in. They have a digest of
           the scheduler's proof. *)
        if got = text || text = "md5 " ^ Digest.to_hex (Digest.string got) || (text = "" && got = Library.file (String.lowercase_ascii Filename.(remove_extension (basename name))))
        then None else Some (name ^ " " ^ first_difference text got) in
      let targets = List.map J.to_string (J.to_list (said "targets")) in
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
    (match said "text" with
     | `String expected when expected = text -> Same
     | `String expected -> Different (Printf.sprintf "expected %s\n  got      %s" expected text)
     | _ -> Different ("refused with " ^ text))
  | exception error -> Different ("raised " ^ Printexc.to_string error)

let folder path =
  let file name = Yojson.Safe.from_file (Filename.concat path name) in
  Filename.basename path, file "input.json", file "output.json"

(* Each line has one recorded module. They share what the reader found in the scheduler. *)
let lines path =
  let shared = lazy (Yojson.Safe.from_file (Filename.concat (Filename.dirname path) "scheduler.json")) in
  let rec expand : Yojson.Safe.t -> Yojson.Safe.t = function
    | `Assoc fields ->
      let field = function
        | "parallel", `String name -> "parallel", J.member name (Lazy.force shared)
        | key, value -> key, (match key with "report" -> expand value | _ -> value) in
      `Assoc (List.map field fields)
    | json -> json in
  In_channel.with_open_bin path In_channel.input_all |> String.split_on_char '\n' |> List.filter (( <> ) "")
  |> List.mapi (fun i line ->
    let j = Yojson.Safe.from_string line in
    Printf.sprintf "%s:%d" (Filename.basename path) (i + 1), expand (J.member "input" j), J.member "output" j)

let () =
  let paths = List.tl (Array.to_list Sys.argv) in
  let modules = List.concat_map (fun p -> if Sys.is_directory p then [ folder p ] else lines p) paths in
  let start = Unix.gettimeofday () in
  let results = List.map (fun (name, input, output) -> name, compare_module input output) modules in
  let seconds = Unix.gettimeofday () -. start in
  let wrong = List.filter_map (function name, Different why -> Some (name, why) | _ -> None) results in
  List.iteri (fun i (name, why) -> if i < 12 then Printf.printf "%s: %s\n" name why) wrong;
  let same = List.length (List.filter (fun (_, r) -> r = Same) results) in
  Printf.printf "%d the same, %d different, %.3f s\n" same (List.length wrong) seconds;
  if Sys.getenv_opt "SKIPPED" <> None then List.iter (function name, Skipped why -> prerr_endline (name ^ " " ^ why) | _ -> ()) results;
  let skipped = List.filter_map (function _, Skipped why -> Some why | _ -> None) results in
  let count why = Printf.sprintf "%s %d" why (List.length (List.filter (( = ) why) skipped)) in
  if skipped <> [] then
    Printf.printf "%d not translated yet. Python: %s\n" (List.length skipped)
      (String.concat ", " (List.map count (List.sort_uniq compare skipped)));
  if wrong <> [] then exit 1
