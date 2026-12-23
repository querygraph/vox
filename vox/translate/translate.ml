open Program

type proof = Proof.t = {
  files : (string * string) list;
  targets : (string * string) list;
  audit : Audit.statements -> unit;
  contents : Proof.contents;
}

type project = {
  file : string;
  report : Decode.report;
  uses : (string * string list) list;
  offered : bool;
  laws : (string * string) list;
}

(* The laws that the signature promises. *)
let required ~file (report : Decode.report) =
  let interface = Filename.remove_extension file ^ ".mli" in
  let law = function
    | Function_def { name; law = Some span; _ } -> Some ("law_" ^ name, (interface, span))
    | _ -> None in
  match report.signature with None -> [] | Some s -> List.filter_map law s.declarations

(* A library only computes. Its callers have the loops and the parallel calls. *)
let provider ~file (report : Decode.report) =
  let fail message =
    let place = match report.declarations with d :: _ -> Interface.place d | [] -> invalid_arg "Translate.provider" in
    Issue.unsupported ~file place message in
  let loops f = match traversal f with Some { operation = Parallel _; _ } | None -> false | Some _ -> true in
  if List.exists loops (functions report.declarations) then fail "put the immutable array traversal in the client";
  if Yojson.Safe.Util.member "parallel" report.compiled <> `Null then fail "put the parallel entry point in the client"

(* The declarations with their contracts, once settings and pools are out of the way. *)
let declarations ?alone ~file report =
  let prepared = Settings.prepare ~file (Equality.prepare ~file (Interface.visible ~file report)) in
  let machine = Groups.uses_machine ?alone prepared in
  let bound = Interface.bind ~file ~machine prepared in
  if machine then bound else Conditions.prepare ~file bound

(* No other module uses this one, and it uses none. *)
let alone { offered; report; _ } = (not offered) && report.libraries = []

let read ?alone project file report : Data_link.t =
  { file; report; declarations = declarations ?alone ~file report; laws = List.assoc_opt (Laws.file file) project.laws;
    required = required ~file report }

(* Libraries of plain data have a simpler protocol, without machine integers. *)
type protocol = Machine | Abstract | Mapped

let protocol (client : Data_link.t) (libraries : Data_link.t list) =
  let below = List.concat_map (fun (m : Data_link.t) -> m.declarations) libraries in
  let every = client.declarations @ below in
  let parallel = Yojson.Safe.Util.member "parallel" client.report.compiled <> `Null in
  let scalar = function Function_def f -> Fragment.scalar_function f | Data_type _ -> false in
  let data = parallel && not (List.for_all scalar every) in
  if data && not (Groups.uses_machine below) then Mapped
  else if Groups.uses_machine every || List.exists (fun f -> f.rules <> []) (functions every) then Machine
  else if data then Mapped else Abstract

(* Give each module only the libraries that it names itself. *)
let connect ~named (client : Data_link.t) (libraries : Data_link.t list) =
  let below (caller : Data_link.t) found =
    let find name =
      let library = List.find (fun (m : Data_link.t) -> m.file = name) libraries in
      ignore (Links.operations ~file:caller.file ~whole:(Links.whole ~file:caller.file) caller.report library.report);
      List.assoc name found in
    List.map find (named caller.file) in
  let add found (m : Data_link.t) =
    (m.file, Machine_module.library ~libraries:(below m found) ~file:m.file m.report m.declarations) :: found in
  let made = List.fold_left add [] libraries in
  below client made, List.rev_map snd made

let translate ~cases ({ file; report; offered; uses; _ } as project) =
  let budget = ref cases in
  let source (library : Decode.report) =
    String.uncapitalize_ascii Yojson.Safe.Util.(to_string (member "unit" library.compiled)) ^ ".ml" in
  List.iter (fun library -> provider ~file:(source library) library) report.libraries;
  let alone = alone project in
  let client = read ~alone project file report in
  let libraries = List.map (fun library -> read project (source library) library) report.libraries in
  let named file = Option.value (List.assoc_opt file uses) ~default:[] in
  let { Data_link.declarations; laws; required; _ } = client in
  if libraries <> [] then begin
    List.iter (fun (m : Data_link.t) -> Links.undeclared ~file:m.file m.report (named m.file)) (libraries @ [ client ]);
    match protocol client libraries, libraries with
    | Machine, _ ->
      let own, all = connect ~named client libraries in
      let with_laws (m : Data_link.t) = if m.laws = None then None else Some m.file in
      let proved_by_author = List.filter_map with_laws libraries in
      Machine_module.read ~libraries:own ~all ~proved_by_author ~offered ~file report declarations ~laws ~required ~budget
    | Abstract, [ library ] -> Data_link.abstract ~budget client library
    | Mapped, [ library ] -> Data_link.mapped ~budget client library
    | (Abstract | Mapped), _ ->
      Issue.unsupported ~file (Interface.place (List.hd declarations)) "use one library of data types at a time"
  end
  else if Groups.uses_machine ~alone declarations then begin
    if offered then provider ~file report;
    Machine_module.read ~offered ~alone ~file report declarations ~laws ~required ~budget
  end
  else Data_module.translate ~file ~laws ~budget ~required declarations

(* Translate as if the author proved everything. This works for a program that Vox cannot prove. *)
let open_ ~cases ({ file; report; laws; _ } as project) =
  let alone = alone project in
  let declarations = declarations ~alone ~file report in
  let machine =
    if report.libraries <> [] then functions declarations
    else if Groups.uses_machine ~alone declarations then (Groups.split ~alone ~file declarations).machine
    else [] in
  let wanted f = f.public && (List.exists (fun (m : func) -> m.name = f.name) machine || List.memq f (Splits.marked declarations)) in
  let proofs = List.map (fun f -> "proof_" ^ f.name) (List.filter wanted (functions declarations)) in
  let promised = List.map fst (required ~file report) in
  let text = String.concat "" (List.map (Printf.sprintf "%s : ?\n") (proofs @ promised)) in
  let laws = if text = "" then laws else (Laws.file file, text) :: List.remove_assoc (Laws.file file) laws in
  proofs, translate ~cases { project with laws }

let drafts ~cases project =
  let proofs, { contents; _ } = open_ ~cases project in
  let own (claim, goal) = if List.mem claim proofs then Some (Audit.without "proof_" claim, goal) else None in
  List.filter_map own contents.written

let outline ~cases project = List.assoc "Code.antt" (snd (open_ ~cases project)).files

let split ~cases ({ file; report; _ } as project) name =
  let alone = alone project in
  let declarations = declarations ~alone ~file report in
  match List.find_opt (fun f -> f.name = name) (Splits.marked declarations) with
  | Some f when not (Groups.uses_machine ~alone declarations) -> Data_module.split ~file ~budget:(ref cases) declarations f
  | _ -> failwith "use --split with a property of plain data in one module"
