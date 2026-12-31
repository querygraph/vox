open Program

type proof = Proof.t = {
  files : (string * string) list;
  targets : (string * string) list;
  audit : Audit.statements -> unit;
  contents : Proof.contents;
  instead : Issue.t option;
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

(* The file of a library. *)
let source (library : Decode.report) =
  String.uncapitalize_ascii Yojson.Safe.Util.(to_string (member "unit" library.compiled)) ^ ".ml"

(* The new string of [a ^ b] needs memory for all of its characters, so the two lengths together stay below
   [max_int] if integers have 63 bits: see [Pieces]. With fewer, the compiled program can stop here with an
   exception. *)
let joins_fit ~file (report : Decode.report) =
  let joins (e : expr) = match e.term with Primitive { name = "^"; _ } -> true | _ -> false in
  match report.target with
  | Some { int_bits; _ } when int_bits <> 63 ->
    let found = List.find_opt joins (List.concat_map expressions (functions report.declarations)) in
    Option.iter (fun (e : expr) -> Issue.unsupported ~file e.span "join strings only where integers have 63 bits") found
  | _ -> ()

let visible ~file report =
  let of_library (library : Decode.report) : Imported.library =
    let file = source library in
    let declarations = Interface.visible ~file library in
    { unit_name = Links.unit_of file; declarations;
      interface = match library.signature with Some s -> s.declarations | None -> [] } in
  Interface.visible ~file report, List.map of_library report.libraries

(* A module that only maps functions of its library over arrays leaves the types there. *)
let maps ~file declarations =
  let maps f = Data_map.candidate ~imported:true f <> None in
  functions declarations <> [] && List.for_all maps (functions (Settings.prepare ~file declarations))

(* Does the module, or a library below it, use a type of another one? *)
let shares ~file (own, libraries) =
  let mentions (l : Imported.library) = Imported.mentions l.declarations || Standard.mentions l.declarations in
  (Imported.mentions own && not (maps ~file own)) || List.exists mentions libraries

(* The declarations with their contracts, once settings and pools are out of the way. With [merge]
   they include copies of what the module uses from its libraries. *)
let prepare ?alone ~merge ~file (own, libraries) =
  let own = Standard.declare (if merge then Imported.merge ~libraries own else own) in
  let prepared = Settings.prepare ~file (Equality.prepare ~file own) in
  let machine = Groups.uses_machine ?alone ~file prepared in
  let bound = Interface.bind ~file prepared in
  if machine then bound else Conditions.prepare ~file bound

let declarations ~file report =
  let modules = visible ~file report in
  prepare ~merge:(shares ~file modules) ~file modules

let read project file report : Data_link.t =
  { file; report; declarations = prepare ~merge:false ~file (visible ~file report);
    laws = List.assoc_opt (Laws.file file) project.laws; required = required ~file report }

(* Libraries of plain data have a simpler protocol, without machine integers. *)
type protocol = Machine | Abstract | Mapped

let protocol (client : Data_link.t) (libraries : Data_link.t list) =
  let below = List.concat_map (fun (m : Data_link.t) -> m.declarations) libraries in
  let every = client.declarations @ below in
  let parallel = Yojson.Safe.Util.member "parallel" client.report.compiled <> `Null in
  let scalar = function Function_def f -> Fragment.scalar_function f | Data_type _ -> false in
  let data = parallel && not (List.for_all scalar every) in
  if data && not (Groups.uses_machine ~file:client.file below) then Mapped
  else if Groups.uses_machine ~file:client.file every || List.exists (fun f -> f.rules <> []) (functions every) then Machine
  else if data then Mapped else Abstract

type connection =
  | Alone  (* There are no libraries, or this module has copies of what it uses. *)
  | Linked of { protocol : protocol; client : Data_link.t; libraries : Data_link.t list }

(* Every module with its report, and the client first. *)
let modules ({ file; report; _ } : project) = (file, report) :: List.map (fun library -> source library, library) report.libraries

(* Does a module call no function of a library that it names? It may use only a constant of it. *)
let idle project =
  let without_call (file, (caller : Decode.report)) =
    let called = List.map (fun (c : Links.call) -> c.unit_name) (Links.calls caller.declarations) in
    List.exists (fun name -> not (List.mem (Links.unit_of name) called)) (Option.value (List.assoc_opt file project.uses) ~default:[]) in
  List.exists without_call (modules project)

(* Does a module have a type of its own, or a list? *)
let typed (m : Data_link.t) =
  let list = function Data ("list", _) -> true | _ -> false in
  data_types m.declarations <> [] || List.exists (Fragment.mentions list) (functions m.declarations)

(* A caller normally sees what a library offers, and no more. That doesn't work when they share a
   type, when either has lists or types of its own next to machine code, without a call, or for several
   libraries of plain data. Then the caller's proof has copies of the types and functions that it uses. *)
let connection ({ file; report; _ } as project) =
  if report.libraries = [] || idle project || shares ~file (visible ~file report) then Alone
  else begin
    let client = read project file report in
    let libraries = List.map (fun library -> read project (source library) library) report.libraries in
    let protocol = protocol client libraries in
    let typed = List.exists typed (client :: libraries) in
    match protocol, libraries with
    | Machine, _ when typed -> Alone
    | Abstract, _ :: _ :: _ -> Alone
    | _ -> Linked { protocol; client; libraries }
  end

(* No caller links to the proof of a library with a type of its own or a list. Each caller has copies of what
   it uses, or the library's part in its own run. So if such a library has no proof in the form that a caller
   could link to, it can have the proof that it has alone. *)
let unlinked ({ file; report; offered; _ } as project) = offered && typed (read project file report)

(* The declarations of a module that is checked by itself, and what the prover for arithmetic may
   take if nobody depends on it. A proof by hand is about the goals of the prover for data, where
   there is a choice. *)
let standalone ?(kept = []) ?(moved = []) ({ file; report; offered; laws; _ } : project) =
  let prepare alone = prepare ?alone ~merge:(report.libraries <> []) ~file (visible ~file report) in
  if offered then None, prepare None
  else begin
    let every = Some { Groups.kept = []; moved = [] } in
    let kept =
      if List.mem_assoc (Laws.file file) laws then
        let declarations = prepare every in
        List.concat_map (fun (f : func) -> Groups.either declarations f.name) (functions declarations)
      else kept in
    let alone = Some { Groups.kept; moved } in
    alone, prepare alone
  end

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

(* Copies are only as good as the interfaces that the compiler used. *)
let check_links project =
  let named file = Option.value (List.assoc_opt file project.uses) ~default:[] in
  let modules = modules project in
  let check (file, (caller : Decode.report)) =
    Links.undeclared ~file caller (named file);
    let used name = Links.operations ~idle:true ~file ~whole:(fun _ _ -> ()) caller (List.assoc name modules) in
    List.iter (fun name -> ignore (used name)) (named file) in
  List.iter check modules

(* The libraries with claims of their own, which need a check of their own. *)
let with_claims project =
  let claims (l : Imported.library) =
    let file = String.uncapitalize_ascii l.unit_name ^ ".ml" in
    let own = l.declarations in
    if List.mem_assoc (Laws.file file) project.laws || Splits.marked own <> [] || Groups.uses_machine ~file own then Some l.unit_name
    else None in
  List.filter_map claims (snd (visible ~file:project.file project.report))

(* Let the prover for arithmetic try first. Without a proof, the other one gets the functions that
   it can take. A counterexample stands. If neither has a proof, the first problem is the one to know. *)
let rec attempt ?(moved = []) kept (project : project) prove =
  let alone, declarations = standalone ~kept ~moved project in
  try prove (alone, declarations) with
  | Issue.Found ({ code = "V201" | "V302" | "V402" as code; span; _ } as missed) as problem when alone <> None && moved = [] && not (List.mem_assoc (Laws.file project.file) project.laws) ->
    let trap = Printexc.get_raw_backtrace () in
    let inside (f : func) = f.owner = None && f.span.first <= span.first && span.last <= f.span.last in
    let mine : func list = List.filter inside (functions declarations) in
    let more = List.filter (fun name -> not (List.mem name kept)) (List.concat_map (fun (f : func) -> Groups.either declarations f.name) mine) in
    if more = [] then Printexc.raise_with_backtrace problem trap
    else
      (* If the kernels refuse this one, the first problem says more, except that Vox can't read something. *)
      try { (attempt (more @ kept) project prove) with instead = (if code = "V201" then None else Some missed) } with
      | Issue.Found { code = "V302" | "V402"; _ } -> Printexc.raise_with_backtrace problem trap

(* If a proof fails, see if Vox finds what is missing about the functions inside others. *)
let guessing ~guess declarations prove =
  try prove declarations with
  | Issue.Found { code = "V302"; _ } as problem ->
    let trap = Printexc.get_raw_backtrace () in
    match Option.map prove (guess declarations) with
    | Some proof -> proof
    | None | exception Issue.Found { code = "V301" | "V402"; _ } -> Printexc.raise_with_backtrace problem trap

(* Each use of [List.mem] is a copy with the same meaning, so one will do. A function that computes
   with integers can need a different rule at each place, which Vox finds later. *)
let with_shared_copies ?laws ~moved (project : project) =
  let may (f : func) =
    Shared.is_safe f || (from_list f && f.output <> int && not (Fragment.needs_machine f)) in
  let { declarations; libraries; _ } : Decode.report = project.report in
  (* A proof by hand names the author's functions, and so does a caller in another module. *)
  let alone = libraries = [] && project.laws = [] && not project.offered in
  let declarations = if not alone then declarations
    else
      (* One [@] on any list, for lists of integers too, so that a property about it is about all of them. *)
      let declarations = if laws = None then declarations else Shared.declarations ~types:true ~may declarations in
      let declarations = Specialize.declarations ?laws declarations in Callbacks.declarations ~wanted:(Groups.computes ~moved declarations) declarations in
  { project with report = { project.report with declarations = Shared.declarations ~may declarations } }

(* What goes to the prover for arithmetic along with these properties. *)
let with_all_they_need (project : project) names =
  let file = project.file in
  match standalone project with
  | Some _, declarations when not (List.mem_assoc (Laws.file file) project.laws) ->
    (match List.sort_uniq compare (List.concat_map (Groups.movable ~file declarations) names) with
     | [] -> Issue.unsupported ~file (Interface.place (List.hd declarations)) "the prover for arithmetic can't read this program"
     | all -> all)
  | _, declarations -> Issue.unsupported ~file (Interface.place (List.hd declarations)) "the prover for arithmetic needs a module without other proofs"

let translated ~moved ~cases ({ file; report; offered; uses; _ } as project) =
  let budget = ref cases in
  List.iter (fun library -> provider ~file:(source library) library) report.libraries;
  List.iter (fun (file, report) -> joins_fit ~file report) (modules project);
  match connection project with
  | Linked { protocol; client; libraries } ->
    let named file = Option.value (List.assoc_opt file uses) ~default:[] in
    let { Data_link.declarations; laws; required; _ } = client in
    List.iter (fun (m : Data_link.t) -> Links.undeclared ~file:m.file m.report (named m.file)) (libraries @ [ client ]);
    (match protocol, libraries with
     | Machine, _ ->
       let own, all = connect ~named client libraries in
       let with_laws (m : Data_link.t) = if m.laws = None then None else Some m.file in
       let proved_by_author = List.filter_map with_laws libraries in
       guessing ~guess:(Machine_module.with_guesses ~libraries:own ~closing:(laws = None && not offered) ~file ~authored:(laws <> None) ~cases report) declarations (fun declarations ->
         Machine_module.read ~libraries:own ~all ~proved_by_author ~offered ~file report declarations ~laws ~required ~budget)
     | Abstract, [ library ] -> Data_link.abstract ~budget client library
     | Mapped, [ library ] -> Data_link.mapped ~budget client library
     | (Abstract | Mapped), _ ->
       Issue.unsupported ~file (Interface.place (List.hd declarations)) "use one library of data types at a time")
  | Alone ->
    let copies = report.libraries <> [] in
    if copies then check_links project;
    let moved = if moved = [] then [] else with_all_they_need project moved in
    attempt ~moved [] project @@ fun (alone, declarations) ->
    let client, imported = List.partition (fun d -> owner d = None) declarations in
    Imported.explained imported @@ fun () ->
    let budget = ref cases in
    let laws = List.assoc_opt (Laws.file file) project.laws and required = required ~file report in
    let proof =
      if Groups.uses_machine ?alone ~file declarations then begin
        if offered then provider ~file report;
        guessing ~guess:(Machine_module.with_guesses ?alone ~closing:(laws = None && not offered) ~file ~authored:(laws <> None) ~cases report) declarations (fun declarations ->
          Machine_module.read ~offered ?alone ~file report declarations ~laws ~required ~budget)
      end
      else Data_module.translate ~allow_empty:offered ~file ~laws ~budget ~required declarations in
    if not copies then proof
    else begin
      let machine = List.filter (fun (d : Resolved.definition) -> d.func.owner = None) proof.contents.machine in
      { proof with contents = { proof.contents with client; imported; machine; proved = with_claims project } }
    end

(* If a property about plain data has no proof next to integer arithmetic, set it [Apart], and those
   that fail after it. The first problem stands if that doesn't help. *)
let rec with_apart names ({ report; _ } as project : project) prove =
  let separated () =
    if names = [] then project
    else { project with report = { report with declarations = Apart.declarations ~file:project.file ~names report.declarations } } in
  try prove (separated ()) with
  | Issue.Found ({ code = "V302" | "V402"; span; _ } as missed) as problem when report.libraries = [] && project.laws = [] && not project.offered ->
    let trap = Printexc.get_raw_backtrace () in
    let functions = functions report.declarations in
    let here (f : func) = f.span.first <= span.first && span.last <= f.span.last && not (List.mem f.name names) in
    match List.find_opt (fun f -> here f && Apart.possible functions f) functions with
    | None -> Printexc.raise_with_backtrace problem trap
    | Some f ->
      (* If the kernels refuse this one, the first problem says more. *)
      try { (with_apart (f.name :: names) project prove) with instead = Some missed } with
      | Issue.Found { code = "V201" | "V301" | "V302" | "V402"; _ } -> Printexc.raise_with_backtrace problem trap

(* A property about any list says nothing yet about a copy of its functions for lists of integers. If a
   proof is missing, it is copied too. *)
let translate ?(moved = []) ~cases project =
  let shared = with_shared_copies ~moved project in
  let more shared =
    let more = with_shared_copies ~laws:true ~moved project in
    if more = shared then None else Some more in
  guessing ~guess:more shared (fun project -> with_apart [] project (translated ~moved ~cases))

(* Translate as if the author proved everything. This works for a program that Vox cannot prove. *)
let open_ ~cases ({ file; report; laws; _ } as project) =
  let declarations, machine =
    match connection project with
    | Linked { client; _ } -> client.declarations, functions client.declarations
    | Alone ->
      let alone, declarations = standalone project in
      declarations, if Groups.uses_machine ?alone ~file declarations then (Groups.split ?alone ~file declarations).machine else [] in
  let wanted (f : func) =
    f.owner = None && f.public
    && (List.exists (fun (m : func) -> m.name = f.name) machine || List.memq f (Splits.marked declarations)) in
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

let split ~cases ({ file; _ } as project) name =
  let marked =
    match connection project with
    | Linked _ -> None
    | Alone ->
      let alone, declarations = standalone project in
      let found = List.find_opt (fun f -> f.name = name) (Splits.marked declarations) in
      if Groups.uses_machine ?alone ~file declarations then None else Option.map (fun f -> declarations, f) found in
  match marked with
  | Some (declarations, f) -> Data_module.split ~file ~budget:(ref cases) declarations f
  | None -> failwith "use --split with a property of plain data in one module"
