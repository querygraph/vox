(* Checks for one editor. Each line of the input asks about one function, and each gets one line
   back, perhaps after others that say what the check is doing. *)
open Vox_build
open Vox_report
module J = Yojson.Safe.Util

(* Add the rule of a public function, so that a person can approve it. A rule that Vox cannot
   describe leaves the proof alone. *)
let describe results (main : Result.t) json name =
  let client = Result.client main in
  match List.find_opt (fun (r : Functions.row) -> r.func = name) client.rows with
  | Some { public = true; promise = Some _; _ } ->
    (match Result.review ~source:client.file results [ client.unit_name ^ "." ^ name, None ] with
     | reviews -> Compiler.set [ "reviews", `List (List.map Result.review_json reviews) ] json
     | exception Vox_translate.Issue.Found i -> Compiler.set [ "unreviewed", `String i.message ] json)
  | _ -> json

let check ~origin ~progress request =
  let fields = List.sort compare (List.map fst (J.to_assoc request)) in
  if fields <> [ "file"; "jobs"; "only" ] then failwith "expected a file, one function and a job count";
  let file = J.to_string (J.member "file" request) in
  let path = Unix.realpath (if Filename.is_relative file then Filename.concat origin file else file) in
  if not (String.starts_with ~prefix:(origin ^ "/") path && Filename.check_suffix path ".ml") then
    failwith "expected an OxCaml file in the editor snapshot";
  let only = J.to_string (J.member "only" request) and jobs = J.to_int (J.member "jobs" request) in
  let options = { Builds.root = Filename.concat origin "_build/vox"; cases = 4096; jobs } in
  let run () =
    let entries = Builds.prove ~progress options [ Manifest.select ~only path ] in
    let results = List.map Result.make entries in
    let main, libraries = Builds.split results in
    let json = describe results main (Result.json main) only in
    if libraries = [] then json else Compiler.set [ "libraries", `List (List.map Result.json libraries) ] json in
  Outcome.json ~command:"check" Fun.id (Outcome.run ~jobs run)

let serve ~progress =
  let origin = Unix.realpath (Sys.getcwd ()) in
  let send json = print_endline (Vox_translate.Text.dotted (Yojson.Safe.to_string json)) in
  let phase name = if progress then send (`Assoc [ "phase", `String name ]) in
  let answer line =
    let result =
      Outcome.run ~jobs:1 (fun () -> check ~origin ~progress:phase (Yojson.Safe.from_string line)) in
    send (Outcome.json ~command:"check" Fun.id result) in
  let rec go () = match In_channel.input_line stdin with None -> () | Some line -> answer line; go () in
  go ()
