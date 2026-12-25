(* Find problems without AnTT. This is quick enough to do while somebody types. It says what is
   wrong, but never that a program is right.

   An author can also ask to run the compiled functions on a counterexample. Only the command
   line does that, and an editor never does. *)
open Vox_system
open Vox_translate
open Vox_build

type found = { issue : Issue.t; dependency : Issue.t option  (* The problem in another file, if it is there. *) }

let severity (i : Issue.t) = match i.category with "manual" -> 3 | "stale" -> 2 | _ -> 1

(* Compile a small program with the module's own objects, and return what it prints. *)
let execute (compiler : Compiler.t) project report objects code =
  Checked.temporary @@ fun root ->
  let write (name, bytes) = Compiler.write_file (Filename.concat root name) bytes in
  List.iter write objects;
  let taken = List.map (fun (name, _) -> String.lowercase_ascii (Filename.remove_extension name)) objects in
  let rec free name = if List.mem name taken then free (name ^ "_other") else name in
  let name = free "vox_probe" in
  write (name ^ ".ml", Text.dotted code);
  let units = List.map (fun m -> Filename.remove_extension (Project.name m) ^ ".cmx") (Project.closure project @ [ project ]) in
  let run command =
    match Process.run ~directory:root ~environment:(Compiler.environment ()) ~seconds:60. command with
    | { status = Exited 0; out; _ } -> out
    | { err; _ } -> Process.unavailable "the native replay failed. %s" err in
  ignore (run ([ compiler.path; "-O3" ] @ Runtime.linked report @ units @ [ name ^ ".ml"; "-o"; name ^ ".exe" ]));
  String.split_on_char '\n' (String.trim (run [ Filename.concat root (name ^ ".exe") ]))

let program (replay : Issue.replay) (observations : Issue.observation list) =
  let input i x = Printf.sprintf "  let x%d = %s in\n" i x in
  let line (o : Issue.observation) = Printf.sprintf "  print_endline (%s)" o.prints in
  Printf.sprintf "let () =\n%s%s\n" (String.concat "" (List.mapi input replay.inputs)) (String.concat ";\n" (List.map line observations))

let confirm ~most run (i : Issue.t) =
  let say note = { i with message = i.message ^ note } in
  match i.native with
  | Endless -> i
  | Unreachable -> say " Vox can only run a function that another file can call with this value."
  | Replay { elements; _ } when Z.gt elements (Z.of_int most) ->
    say (Printf.sprintf " Native replay needs %s elements. Raise --max-elements to run it." (Z.to_string elements))
  | Replay replay ->
    let observations = replay.observations () in
    let expected = List.map (fun (o : Issue.observation) -> Text.dotted o.expected) observations in
    let found = run (program replay observations) in
    if found <> expected then
      Process.unavailable "the native replay disagrees with the model. Expected %s, got %s" (String.concat ", " expected) (String.concat ", " found);
    say (String.concat "" (List.map (fun (o : Issue.observation) -> o.note) observations))

(* Look for a small input that breaks one of these properties. *)
let search ~file run declarations candidates =
  let calls = Trial.calls ~unit_name:(Compiler.unit_name file) declarations candidates in
  let first (calls : Trial.call list) =
    (* A run that ends with an exception didn't return false. *)
    let line i (c : Trial.call) = Printf.sprintf "let () = if not (try %s with _ -> true) then (print_endline \"%d\"; exit 0)\n" c.test i in
    match run (String.concat "" (List.mapi line calls) ^ "let () = print_endline \"done\"\n") with
    | [ "done" ] -> None
    | [ number ] -> Some (List.nth calls (int_of_string number))
    | _ -> Process.unavailable "unexpected output of a native run" in
  let rec reduce rounds (c : Trial.call) =
    match if rounds = 0 then [] else c.smaller () with
    | [] -> c
    | calls -> Option.fold ~none:c ~some:(reduce (rounds - 1)) (first calls) in
  let found = if calls = [] then None else first calls in
  let issue (c : Trial.call) =
    Issue.make ~file ~code:"V110" ~category:"counterexample" c.at "%s returned false. %s" c.test c.problem in
  Option.map (fun c -> issue (reduce 8 c)) found

(* The model has looked for examples of the functions on machine integers already. *)
let search_data ~file run (contents : Proof.contents) =
  let machine = List.map (fun (d : Resolved.definition) -> d.func.name) contents.machine in
  let data = List.filter (fun (f : Program.func) -> not (List.mem f.name machine)) (Splits.marked contents.client) in
  search ~file run (contents.imported @ contents.client) data

(* The prover for arithmetic can also read many properties of plain data. If one of them is wrong, it
   often finds an example that the runs above miss, such as two equal records. [Checked.run] asks it
   too, once AnTT has refused a proof. *)
let example_of_data ~translate (contents : Proof.contents) =
  let machine = List.map (fun (d : Resolved.definition) -> d.func.name) contents.machine in
  let property (f : Program.func) = f.check <> None && not (List.mem f.name machine) in
  let wrong (f : Program.func) =
    match translate ~moved:[ f.name ] with
    | (_ : Translate.proof) -> None
    | exception Issue.Found ({ code = "V110"; _ } as example) -> Some example
    | exception Issue.Found _ -> None in
  List.find_map wrong (List.filter property (Splits.marked contents.client))

(* Without a proof of one function, nothing is known about the others. A property that a run breaks
   says more than the missing proof. A run without an answer says nothing. *)
let search_all ~file run report =
  match
    let declarations = Translate.declarations ~file (Decode.report report) in
    search ~file run declarations (List.filter (fun (f : Program.func) -> f.check <> None) (Splits.marked declarations))
  with
  | found -> found
  | exception (Issue.Found _ | Process.Unavailable _ | Process.Timeout) -> None

(* The author's proofs wait for the kernels. *)
let pending ~file (contents : Proof.contents) =
  match contents.written with
  | [] -> None
  | (claim, _) :: _ ->
    let name = Str.replace_first (Str.regexp "^proof_") "" claim in
    let f = List.find_opt (fun (f : Program.func) -> f.name = name) (Program.functions contents.client) in
    let span = Option.fold ~none:Messages.start ~some:(fun (f : Program.func) -> f.span) f in
    Some (Issue.make ~file ~code:"V303" ~category:"manual" span "Run vox check %s to check proof_%s with AnTT." file name)

type mode = Read | Run of { most : int }

let diagnose ?(overrides = []) ?runtime ~cases ~mode compiler project =
  let file = Project.name project in
  let sources = Project.sources ~overrides project in
  try
    let report, objects = Checked.compile ?runtime compiler project sources in
    let run = execute compiler project report objects in
    let checked issue = match mode with Run { most } -> confirm ~most run issue | Read -> issue in
    match mode, Checked.translate ~cases project sources report with
    | exception Issue.Found ({ code = "V110"; _ } as issue) -> Some (checked issue)
    | exception (Issue.Found { code = "V302" | "V402"; _ } as missing) when mode <> Read ->
      (match search_all ~file run report with Some issue -> Some issue | None -> raise missing)
    | Run _, { contents; _ } ->
      let translate ~moved = Checked.translate ~moved ~cases project sources report in
      (match search_data ~file run contents with
       | Some issue -> Some issue
       | None ->
         match example_of_data ~translate contents with
         | Some issue -> Some (checked issue)
         | None -> pending ~file contents)
    | Read, { contents; _ } -> pending ~file contents
  with
  | Issue.Found issue -> Some issue
  | Laws.Nothing_to_prove _ -> None

(* Show a problem in a library at the top of the file that uses it. *)
let in_file file (issue : Issue.t) =
  if issue.file = file then { issue; dependency = None }
  else
    let place = Printf.sprintf "%s:%d:%d" issue.file issue.span.first.line (issue.span.first.column + 1) in
    { issue = Issue.make ~file ~code:issue.code ~category:issue.category Messages.start "Cannot check this file while %s fails. %s: %s %s" issue.file place issue.code issue.message;
      dependency = Some issue }

(* {1 For editors} *)

(* An editor counts UTF-16 units from zero, and the compiler counts bytes. *)
let position text ({ line; column } : Issue.position) : Yojson.Safe.t =
  let lines = String.split_on_char '\n' text in
  let line = min (List.length lines) (max 1 line) - 1 in
  let row = List.nth lines line in
  let rec units at count =
    if at >= min column (String.length row) then count
    else
      let c = String.get_utf_8_uchar row at in
      let next = at + Uchar.utf_decode_length c in
      if next > column then count else units next (count + if Uchar.to_int (Uchar.utf_decode_uchar c) > 0xffff then 2 else 1) in
  `Assoc [ "line", `Int line; "character", `Int (units 0 0) ]

let json text { issue; dependency } : Yojson.Safe.t =
  let extra = Option.fold ~none:[] ~some:(fun d -> [ "dependency", Vox_report.Json.issue d ]) dependency in
  `Assoc
    [ "source", `String "vox"; "severity", `Int (severity issue); "code", `String issue.code;
      "range", `Assoc [ "start", position text issue.span.first; "end", position text issue.span.last ];
      "message", `String issue.message; "data", Compiler.set extra (Vox_report.Json.issue issue) ]
