(* The arithmetic again, in Lean. *)
open Vox_system
open Vox_build

let claims = [ "count_ok"; "range_ok"; "partition" ]

let run ~folder ~environment command =
  match Process.run ~together:true ~directory:folder ~environment command with
  | { status = Exited 0; out; _ } -> out
  | { out; _ } -> failwith (List.hd command ^ " failed.\n" ^ out)

(* Lean writes a long statement on several lines, all but the first with a space in front. *)
let joined output =
  let add lines line =
    match lines with
    | last :: rest when String.starts_with ~prefix:" " line -> (last ^ " " ^ String.trim line) :: rest
    | _ -> line :: lines in
  List.rev (List.fold_left add [] (String.split_on_char '\n' output))

let matches pattern lines =
  let pattern = Str.regexp pattern in
  List.filter_map (fun line -> if Str.string_match pattern line 0 then Some (Str.matched_group 1 line, Str.matched_group 2 line) else None) lines

let check (lock : Lock.t) ~root ~folder ~jobs text =
  let toolchain = String.trim (Compiler.read_file (Filename.concat root "lean-toolchain")) in
  let mine = [ "ELAN_TOOLCHAIN", toolchain; "LEAN_PATH", folder ] in
  let environment = mine @ List.filter (fun (name, _) -> not (List.mem_assoc name mine)) (Process.environment ()) in
  let run = run ~folder ~environment in
  if not (Vox_translate.Text.contains lock.lean (run [ "lean"; "--version" ])) then failwith ("expected Lean " ^ lock.lean);
  Files.write folder ("Vox.lean", text);
  let output = run [ "lean"; "-j"; string_of_int jobs; "-o"; "Vox.olean"; "Vox.lean" ] in
  if Vox_translate.Text.contains "warning:" output then failwith output;
  let lines = joined output in
  let axioms = matches "^'Vox\\.\\([A-Za-z0-9_]+\\)' depends on axioms: \\[\\([^]]*\\)\\]$" lines in
  if List.sort compare (List.map fst axioms) <> List.sort compare claims then failwith "Lean didn't list the axioms of every claim";
  let allowed (name, used) =
    let other = List.filter (fun axiom -> not (List.mem axiom lock.lean_axioms)) (Str.split (Str.regexp ", ") used) in
    if other <> [] then failwith (Printf.sprintf "%s in Lean rests on %s" name (String.concat ", " other)) in
  List.iter allowed axioms;
  Lock.same "Lean" ~claims ~reviewed:lock.lean_statements (matches "^@?Vox\\.\\([A-Za-z0-9_]+\\) : \\(.*\\)$" lines);
  if not (Vox_translate.Text.contains "replaying Vox" (run [ "leanchecker"; "-v"; "Vox" ])) then failwith "leanchecker didn't replay the proofs"
