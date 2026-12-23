(* The cases of the shared editor core for a file of approved rules. *)
open Vox_report
module J = Yojson.Safe.Util

let () =
  let data = Yojson.Safe.from_file Sys.argv.(1) in
  let now = J.to_assoc (J.member "now" data) and other = List.map J.to_string (J.to_list (J.member "other" data)) in
  let one case =
    let field key default = match J.member key case with `Null -> `String default | found -> found in
    let text = Yojson.Safe.to_string (`Assoc [ "format", field "format" "approved-rules-1"; "tool", field "tool" "vox"; "rules", J.member "rules" case ]) in
    let now file subject = Option.map J.to_string (J.to_option Fun.id (J.member subject (List.assoc file now))) in
    let found =
      match Approved.read ~name:"approved.json" text with
      | exception Failure _ -> None
      | rules -> Some (Approved.compare_ rules ~checked:(fun file -> List.mem_assoc file (J.to_assoc (J.member "now" data)))
                         ~exists:(fun file -> List.mem file other) ~now) in
    let expected =
      if J.member "refused" case = `Bool true then None
      else Some (List.map J.to_string (J.to_list (J.member "standings" case))) in
    let standings = Option.map (List.map (fun (t : Approved.t) -> List.assoc t.standing Approved.named)) found in
    if standings <> expected then (Printf.printf "Wrong for %s\n" (J.to_string (J.member "why" case)); exit 1) in
  let cases = J.to_list (J.member "cases" data) in
  List.iter one cases;
  Printf.printf "%d cases of approved rules\n" (List.length cases)
