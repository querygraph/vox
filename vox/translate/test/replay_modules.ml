(* Translate recorded modules, and compare every generated file byte for byte. With --accept,
   print the recorded lines again with what the translator says now. Review the difference. *)
open Vox_translate
module J = Yojson.Safe.Util

type outcome = Same | Different of string

let first_difference a b =
  let a = String.split_on_char '\n' a and b = String.split_on_char '\n' b in
  let rec go i a b =
    match a, b with
    | x :: a, y :: b when x = y -> go (i + 1) a b
    | x :: _, y :: _ -> Printf.sprintf "line %d\n  expected %s\n  got      %s" i x y
    | x, y -> Printf.sprintf "line %d, %d and %d lines left" i (List.length x) (List.length y) in
  go 1 a b

let translate input =
  let file = J.to_string (J.member "name" input) in
  let sources = J.to_assoc (J.member "sources" input) in
  let laws = List.map (fun (path, text) -> Filename.basename path, J.to_string text) sources in
  let cases = Option.value (J.to_int_option (J.member "cases" input)) ~default:4096 in
  let uses = match J.member "uses" input with `Null -> [] | uses -> J.to_assoc uses in
  let uses = List.map (fun (file, below) -> file, List.map J.to_string (J.to_list below)) uses in
  let offered = J.member "offered" input = `Bool true in
  Translate.translate ~cases { file; report = Decode.report (J.member "report" input); uses; offered; laws }

let refusal = function
  | Issue.Found i ->
    Some (Printf.sprintf "%s:%d:%d: %s %s" i.file i.span.first.line (i.span.first.column + 1) i.code i.message)
  | Failure message -> Some message
  | Laws.Nothing_to_prove file -> Some ("mark a Boolean property with [@@vox.check] or write a law in " ^ file)
  | _ -> None

(* The committed cases leave out the texts that only repeat a template. *)
let repeats name text =
  match Library.file (String.lowercase_ascii Filename.(remove_extension (basename name))) with
  | template -> text = template
  | exception _ -> false

let compare_module input output =
  let said name = if output = `Null then `Null else J.member name output in
  let expected = said "error" in
  match translate input with
  | _ when output = `Null -> Different "expected no translation"
  | _ when expected <> `Null -> Different ("expected " ^ J.to_string (said "text"))
  | proof ->
    let files = List.map (fun (name, text) -> name, J.to_string text) (J.to_assoc (said "files")) in
    let names l = List.sort compare (List.map fst l) in
    if names files <> names proof.files then Different ("files " ^ String.concat " " (names files))
    else
      let differs (name, text) =
        let got = List.assoc name proof.files in
        (* They have a digest of the scheduler's proof. *)
        if got = text || text = "md5 " ^ Digest.to_hex (Digest.string got) || (text = "" && repeats name got) then None else Some (name ^ " " ^ first_difference text got) in
      let targets = List.map J.to_string (J.to_list (said "targets")) in
      (match List.find_map differs files with
       | Some difference -> Different difference
       | None when targets <> List.map fst proof.targets -> Different "targets"
       | None -> Same)
  | exception _ when expected = `String "crash" -> Same
  | exception error when refusal error <> None ->
    let text = Option.get (refusal error) in
    (match said "text" with
     | `String expected when expected = text -> Same
     | `String expected -> Different (Printf.sprintf "expected %s\n  got      %s" expected text)
     | _ -> Different ("refused with " ^ text))
  | exception error -> Different ("raised " ^ Printexc.to_string error)

(* What the translator says now, in the form of the recorded output. *)
let accept input output =
  let old = J.to_assoc output in
  let replace name value old = List.map (fun (key, v) -> key, if key = name then value else v) old in
  match translate input with
  | proof ->
    let recorded = match J.member "files" output with `Null -> [] | files -> J.to_assoc files in
    let text (name, got) =
      match List.assoc_opt name recorded with
      | Some (`String "") -> `String ""
      | Some (`String text) when String.starts_with ~prefix:"md5 " text -> `String ("md5 " ^ Digest.to_hex (Digest.string got))
      | _ -> `String (if repeats name got then "" else got) in
    let kept = List.filter_map (fun (name, _) -> Option.map (fun got -> name, got) (List.assoc_opt name proof.Proof.files)) recorded in
    let added = List.filter (fun (name, _) -> not (List.mem_assoc name recorded)) proof.files in
    let files = List.map (fun file -> fst file, text file) (kept @ added) in
    let targets = List.map (fun (claim, _) -> `String claim) proof.targets in
    if recorded = [] then `Assoc [ "files", `Assoc files; "targets", `List targets ] else `Assoc (replace "files" (`Assoc files) (replace "targets" (`List targets) old))
  | exception error when refusal error <> None -> `Assoc (replace "text" (`String (Option.get (refusal error))) old)

let folder path =
  let file name = Yojson.Safe.from_file (Filename.concat path name) in
  Filename.basename path, file "input.json", file "output.json"

(* Each line has one recorded module. They share what the reader found in the scheduler. *)
let lines path =
  let shared = lazy (Yojson.Safe.from_file (Filename.concat (Filename.dirname path) "scheduler.json")) in
  In_channel.with_open_bin path In_channel.input_all |> String.split_on_char '\n' |> List.filter (( <> ) "")
  |> List.mapi (fun i line ->
    let j = Yojson.Safe.from_string line in
    Printf.sprintf "%s:%d" (Filename.basename path) (i + 1), Scheduler_cases.expand shared (J.member "input" j), J.member "output" j)

let corrected path =
  let line text (_, input, output) =
    if compare_module input output = Same then text
    else
      let j = Yojson.Safe.from_string text in
      Yojson.Safe.to_string (`Assoc [ "input", J.member "input" j; "output", accept input output ]) in
  let texts = List.filter (( <> ) "") (String.split_on_char '\n' (In_channel.with_open_bin path In_channel.input_all)) in
  List.iter print_endline (List.map2 line texts (lines path))

let compare_all paths =
  let modules = List.concat_map (fun p -> if Sys.is_directory p then [ folder p ] else lines p) paths in
  let start = Unix.gettimeofday () in
  let results = List.map (fun (name, input, output) -> name, compare_module input output) modules in
  let seconds = Unix.gettimeofday () -. start in
  let wrong = List.filter_map (function name, Different why -> Some (name, why) | _, Same -> None) results in
  List.iteri (fun i (name, why) -> if i < 12 then Printf.printf "%s: %s\n" name why) wrong;
  let same = List.length (List.filter (fun (_, r) -> r = Same) results) in
  Printf.printf "%d the same, %d different, %.3f s\n" same (List.length wrong) seconds;
  if wrong <> [] then exit 1

let () =
  match List.tl (Array.to_list Sys.argv) with
  | [ "--accept"; path ] -> corrected path
  | paths -> compare_all paths
