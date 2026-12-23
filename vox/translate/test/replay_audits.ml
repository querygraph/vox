(* Audit recorded statements of the kernels, some of them altered, and compare each verdict. *)
open Vox_translate
module J = Yojson.Safe.Util

let laws input = List.map (fun (path, text) -> Filename.basename path, J.to_string text) (J.to_assoc (J.member "sources" input))
let uses input =
  match J.member "uses" input with
  | `Null -> []
  | uses -> List.map (fun (file, below) -> file, List.map J.to_string (J.to_list below)) (J.to_assoc uses)

let () =
  let path = Sys.argv.(1) in
  let shared = lazy (Yojson.Safe.from_file (Filename.concat (Filename.dirname path) "scheduler.json")) in
  let wrong = ref 0 and same = ref 0 in
  let modules line =
    let j = Yojson.Safe.from_string line in
    let input = Scheduler_cases.expand shared (J.member "input" j) in
    let file = J.to_string (J.member "name" input) in
    let project = { Translate.file; report = Decode.report (J.member "report" input); uses = uses input; laws = laws input;
                    offered = J.member "offered" input = `Bool true } in
    let proof =
      try Translate.translate ~cases:4096 project
      with Issue.Found issue -> failwith (Printf.sprintf "%s: %s" file issue.message) in
    let statements = List.map (fun (claim, s) -> claim, J.to_string s) (J.to_assoc (J.member "statements" j)) in
    let check case =
      (* Each case changes a few statements, and has what Python said about them. *)
      let changed = J.to_assoc (J.member "changed" case) in
      let statement (claim, s) = claim, Option.fold ~none:s ~some:J.to_string (List.assoc_opt claim changed) in
      let got = match proof.audit (List.map statement statements) with () -> "accepted" | exception Failure message -> message in
      let expected = J.to_string (J.member "verdict" case) in
      if got = expected then incr same
      else begin
        incr wrong;
        if Array.length Sys.argv > 2 then
          print_endline (Yojson.Safe.to_string (`Assoc [ "name", `String file; "changed", `Assoc changed; "expected", `String expected; "got", `String got ]))
        else if !wrong < 12 then Printf.printf "%s %s\n  expected %s\n  got      %s\n" file (String.concat " " (List.map fst changed)) expected got
      end in
    List.iter check (J.to_list (J.member "cases" j)) in
  List.iter modules (List.filter (( <> ) "") (String.split_on_char '\n' (In_channel.with_open_bin path In_channel.input_all)));
  Printf.printf "%d audits the same, %d different\n" !same !wrong;
  if !wrong > 0 then exit 1
