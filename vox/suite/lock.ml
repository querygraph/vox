(* What a person reviewed: the exact statements, and the files that give them their meaning. This
   file is part of what one has to trust, and nothing here writes it. *)
open Vox_system
module J = Yojson.Safe.Util

let path = "vox/contracts.lock.json"

(* Everything that says what the proofs are about. The proofs themselves are here too, since a
   statement can only be read with its definitions. *)
let sources root =
  let folder name extension =
    List.filter_map (fun file -> if Filename.check_suffix file extension then Some (name ^ "/" ^ file) else None)
      (List.sort compare (Array.to_list (Sys.readdir (Filename.concat root name)))) in
  [ "aurox/vox.json"; "examples/typesec/policy.json"; "lean-toolchain"; "proofs/Scheduler.lean"; "vox/contracts.json"; "vox/kernels/antt.sh"; "vox/kernels/portable.json";
    "vox/suite/check.lean.in"; "vox/suite/choice.ml"; "vox/suite/contract.ml"; "vox/suite/policy.ml"; "vox/suite/program.ml";
    "vox/suite/run.ml"; "vox/translate/arithmetic.ml"; "vox/translate/scheduler.ml"; "vox/translate/templates/check.antt.in" ]
  @ folder "vox/proofs" ".antt"

type t = { lean : string; lean_axioms : string list; rattle : string; antt_statements : (string * string) list; lean_statements : (string * string) list }

let texts json = List.map (fun (name, value) -> name, J.to_string value) (J.to_assoc json)
let sorted l = List.sort compare l

let read root =
  let json = Yojson.Safe.from_file (Filename.concat root path) in
  let current = List.map (fun file -> file, Sha256.file (Filename.concat root file)) (sources root) in
  let reviewed = texts (J.member "sources" json) in
  if sorted current <> sorted reviewed then begin
    let differ (name, digest) = List.assoc_opt name reviewed <> Some digest in
    let gone (name, _) = not (List.mem_assoc name current) in
    let names = List.sort_uniq compare (List.map fst (List.filter differ current @ List.filter gone reviewed)) in
    failwith (Printf.sprintf "Nobody has reviewed the change of %s. Read it, then update %s." (String.concat ", " names) path)
  end;
  let statements name = texts (J.member name (J.member "statements" json)) in
  { lean = J.to_string (J.member "lean" json); lean_axioms = List.map J.to_string (J.to_list (J.member "leanAxioms" json));
    rattle = J.to_string (J.member "rattle" json); antt_statements = statements "antt"; lean_statements = statements "lean" }

(* The kernels checked these statements. Compare them with the ones that a person read. *)
let same prover ~claims ~reviewed found =
  if sorted (List.map fst found) <> sorted claims then failwith ("incomplete statements from " ^ prover);
  let differ (name, statement) = List.assoc_opt name reviewed <> Some statement in
  match List.find_opt differ found with
  | Some (name, statement) -> failwith (Printf.sprintf "Nobody has reviewed this statement of %s in %s.\n%s" name prover statement)
  | None -> ()
