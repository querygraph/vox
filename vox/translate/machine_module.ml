(* The whole translation of a module on machine integers. *)
open Program

(* The numbers of the program and of the machine, for proofs that add constants. *)
let digits (target : Target.t) literals =
  let limits = List.map (fun (name, field) -> field, Target.value target name) Digits.limits in
  let values = List.sort_uniq Z.compare (literals @ List.map snd limits) in
  let magnitude n =
    let bits = Digits.spell ~zero:"zero" ~suc:"suc" ~twice:"twice" n in
    Printf.sprintf "abbrev pub magnitude%s : ℕ\nmagnitude%s = %s" (Z.to_string n) (Z.to_string n) bits in
  let define name value = Printf.sprintf "abbrev pub %s : ℤ\n%s = %s" name name value in
  let short n =
    let base = (Digits.literal n).base in
    let dot = String.index base '.' + 1 in
    String.sub base dot (String.length base - dot) in
  let number n =
    let atom = "pos magnitude" ^ Z.to_string (Z.abs n) in
    if Z.leq (Z.abs n) Z.one then None
    else Some (define (short n) (if Z.sign n > 0 then atom else Printf.sprintf "neg_ℤ (%s)" atom)) in
  let limit (field, n) = define field (if Z.equal n Z.one then "pos (suc zero)" else short n) in
  let radix = String.trim (Library.file "radix") in
  let base = String.concat radix (Str.split_delim (Str.regexp_string "@radix@") (Library.file "digits")) in
  let definitions =
    List.map magnitude (List.sort_uniq Z.compare (List.map Z.abs values))
    @ List.filter_map number values @ List.map limit limits in
  base ^ "\n" ^ String.concat "\n\n" definitions ^ "\n"

let describe f =
  let clause (kind, r) =
    let types = match r.types with None -> "" | Some ts -> " [" ^ String.concat ", " (List.map Interface.display ts) ^ "]" in
    Printf.sprintf "%s %s%s" (List.assoc kind rule_kinds) r.predicate types in
  "-- " ^ String.concat " " (f.name :: List.map clause f.rules)

let header = {|pub mod Machine
from std.Bool use Bool, false, true
from std.Int use ℤ, pos as pos₀, suc_ℤ, pred_ℤ
from std.Nat use zero as zero₀
from std.Path use ◌≡◌, refl|}

(* Equal reads of an array of records have equal fields. *)
let equal_fields = ", ap as ap₀"

(* How to compare with a simpler function. A loop with its own storage needs more, and so does
   a parallel one. *)
let references functions =
  let compared = List.filter (fun f -> rule Same_as f <> None) functions in
  let having kind = List.filter (fun f -> match traversal f with Some t -> kind t.operation | None -> false) compared in
  let workers = having (function Parallel _ -> true | _ -> false) in
  let slices = having (function Fill { ranges = Some _; _ } -> true | _ -> false) in
  let fills = having (function Fill { ranges = None; _ } -> true | _ -> false) in
  let rules name functions =
    let whole = Library.file name in
    if List.exists (fun f -> match schedule f with Some s -> supplied s <> [] | None -> false) functions then whole
    else String.trim (List.hd (Str.split_delim (Str.regexp_string "  -- Caller-supplied job") whole)) ^ "\n" in
  let when_ found part = if found = [] then [] else [ part () ] in
  let imports =
    when_ (workers @ slices) (fun () -> "use vox.Code.Parallel\n") @ when_ workers (fun () -> "from std.Nat use ◌<◌\n")
    @ when_ (fills @ slices) (fun () -> "from std.Int use pred_ℤ\n") @ when_ fills (fun () -> "use vox.Code.Fill\n") in
  let parts =
    [ Library.file "reference" ] @ when_ workers (fun () -> rules "reference_parallel" workers)
    @ when_ fills (fun () -> Library.file "reference_fill") @ when_ slices (fun () -> rules "reference_slices" slices) in
  String.concat "" imports ^ String.concat "\n" parts

(* The parts of the library that a module uses, with the lines that import them. *)
let support ~stored ~checked ~scheduler (t : Resolve.t) definitions =
  let bodies = List.concat_map (fun (d : Resolved.definition) -> Resolved.parts d.body) definitions in
  let functions = List.map (fun (d : Resolved.definition) -> d.func) definitions in
  let uses test = List.exists (Resolved.exists (fun e -> test e.Resolved.node)) bodies in
  let ruled = List.filter (fun f -> f.rules <> []) functions in
  let contract = ruled <> [] || t.unwraps || uses (function Assert _ | Unreachable _ -> true | _ -> false) in
  let quotient = uses (function Divide _ -> true | _ -> false) in
  let optional t = Fragment.option (Fragment.element t) in
  let choice =
    List.exists (fun f -> List.exists optional f.inputs) functions
    || uses (function Optional _ | Match _ -> true | _ -> false) in
  let linear = List.exists (fun (d : Resolved.definition) -> d.linear) definitions in
  let product = linear && uses (function Scale _ -> true | _ -> false) in
  let has test = List.exists (fun (d : Resolved.definition) -> test d.body) definitions in
  let loop test = List.exists (fun f -> match traversal f with Some t -> test t.operation | None -> false) functions in
  let ruled_by kinds = List.exists (fun f -> List.exists (fun kind -> rule kind f <> None) kinds) functions in
  let searches kind = has (function Search { search; _ } -> kind (Search.library search) | _ -> false) in
  let fills = loop (function Fill { ranges = None; _ } -> true | _ -> false) in
  let slices = loop (function Fill { ranges = Some _; _ } -> true | _ -> false) in
  let direct = slices || fills || loop (function Tabulate | Search _ -> true | _ -> false) in
  let iteration = loop (function Fold { counter; _ } -> counter | _ -> false) || ruled_by [ Step ] in
  let guard = List.exists (fun f -> match rule Requires f with Some r -> r.universal | None -> false) functions in
  let part condition name lines =
    if not condition then None
    else Some (("pub mod " ^ name) :: lines, ("Code/" ^ name ^ ".antt", Library.file (String.lowercase_ascii name))) in
  let parts =
    [ part contract "Contract" (List.map describe ruled);
      part quotient "Quotient" [];
      part choice "Choice" [ "from std.Option use Option, none as none₀, some as some₀" ];
      part linear "Linear" [];
      (if linear then Some ([ "pub mod Digits" ], ("Code/Digits.antt", digits t.target t.literals)) else None);
      part product "Product" [];
      part (has (function Fold _ -> true | _ -> false)) "Fold" [];
      part (iteration || fills || slices) "Interval" [];
      part iteration "Iteration" [];
      part direct "Direct" [];
      part fills "Fill" [];
      part (searches (fun _ -> true)) "Search" [];
      part (searches (( = ) "Found")) "Found" [];
      part (searches (( = ) "Decision")) "Decision" [];
      part guard "Guard" [];
      part (has (function Entry _ -> true | _ -> false)) "Entry" [];
      (if ruled_by [ Same_as; First; Test ] then
         Some ([ "pub mod Reference" ], ("Code/Reference.antt", references functions)) else None);
      Option.map (fun source -> [ Parallel.imports ], ("Code/Parallel.antt", source)) scheduler;
      (if linear && scheduler = None then Some ([ "from std.Nat use suc as suc₀" ], ("", "")) else None);
      part (quotient || checked) "Checked" [] ] in
  (* The imports for parallel calls name this one already. *)
  let parts =
    if scheduler = None then parts
    else List.map (function lines, (("Code/Checked.antt", _) as file) when lines <> None -> None, file | part -> part)
        (List.map (function Some (lines, file) -> Some lines, file | None -> None, ("", "")) parts)
         |> List.map (fun (lines, file) -> if fst file = "" && lines = None then None else Some (Option.value lines ~default:[], file)) in
  let parts = List.filter_map Fun.id parts in
  let files = List.filter (fun (name, _) -> name <> "") (List.map snd parts) in
  String.concat "\n" ((if stored then header ^ equal_fields else header) :: List.concat_map fst parts), ("Code/Machine.antt", Library.file "machine") :: files

(* The names that the generated machine code defines or imports next to plain data. *)
let library = [ "Machine"; "Parallel"; "Contract"; "Checked"; "Direct"; "Linear"; "Digits"; "Product"; "Choice"; "ℤ" ]

let translate ~file ~cases ~laws ~required (report : Decode.report) declarations =
  let declarations = Interface.bind ~file ~machine:true declarations in
  let { Groups.machine = functions; data; maps } = Groups.split ~file declarations in
  let records = Records.layouts data in
  let t = Resolve.make ~file ~records ~maps (Target.of_report report) in
  let reserved = List.filter (fun name -> name <> "some" && name <> "none") Names.reserved in
  let looks_inside = List.filter (fun f -> not (List.mem_assoc f.name maps)) functions in
  let looping = List.filter (fun f -> traversal f <> None) functions in
  let finishing = List.map (fun f -> "finish_" ^ f.name) looping in
  let declare = Names.checker ~file ~taken:(reserved @ List.map Model.claim functions @ finishing) in
  List.iter (fun f -> declare (Function_def f); Resolve.add t f) functions;
  let definitions = List.rev_map snd t.functions in
  let checked = List.exists (fun (d : Resolved.definition) -> Resolved.loops d.body) definitions in
  let stored ty = Fragment.array ty && Records.find records (Fragment.element ty) <> None in
  let stored = List.exists (fun f -> List.exists stored f.inputs) looks_inside in
  let admits (d : Resolved.definition) =
    match d.body with Entry { worker; _ } -> schedule worker.func <> None | _ -> false in
  let scheduler =
    if List.exists (fun f -> schedule f <> None) functions then
      let admissions = List.exists admits definitions in
      Some (Parallel.library ~file ~report:report.compiled ~admissions ~mapped:(maps <> []) functions)
    else begin
      let part name json = match json with `Assoc _ -> Yojson.Safe.Util.member name json | _ -> `Null in
      if part "parallel" report.compiled <> `Null && part "outside" (part "selection" report.compiled) = `Null then
        failwith "the imported scheduler has no checked call";
      None
    end in
  let head, files = support ~stored ~checked ~scheduler t definitions in
  let own = List.concat_map (fun f -> [ f.name; Model.claim f; "Goal_" ^ f.name ]) functions @ library in
  let distinct f =
    let check name =
      if List.mem name own then
        Issue.unsupported ~file f.span "choose a different name for %s, generated proof name in use" name in
    List.iter check [ Splits.claim f; "Goal_" ^ f.name ] in
  List.iter distinct (Splits.marked data);
  let generated = List.map (fun f -> "Code." ^ Model.claim f, f.name) functions @ Data_module.generated data in
  let manual = Laws.manual (Option.value laws ~default:"") in
  let law_file = Filename.remove_extension file ^ ".antt" in
  let targets = Laws.targets ~file:law_file ~generated ~required laws declarations in
  (* A theorem that the author writes about an element is only complete after this code. The
     theorem about the worker follows it there. *)
  let lifted (claim, name) =
    match List.assoc_opt name maps with
    | Some m when claim = "Code.check_" ^ name && List.mem m.Data_map.func.name manual -> "lifted_" ^ name, name
    | _ -> claim, name in
  let targets = List.map lifted targets in
  let linear = List.exists (fun (d : Resolved.definition) -> d.linear) definitions in
  (* Both parts of the module draw on the same cases. *)
  let budget = ref cases in
  let head =
    if data = [] then head
    else begin
      let options = List.mem_assoc "Code/Choice.antt" files in
      let imported =
        [ "Bool"; "true"; "false"; "refl"; "◌≡◌"; "ℤ"; "pos₀"; "zero₀" ]
        @ (if linear then [ "suc₀" ] else [])
        @ (if scheduler = None then [] else [ "[]"; "◌∷◌"; "suc₀"; "ℕ"; "◌+◌" ]) @ (if options then List.assoc "Option" Spelling.library else []) in
      let imports, equations = Data_module.sections ~taken:own ~imported ~file ~budget ~manual data in
      (* A worker can have a type, such as a list, that the data functions don't mention. *)
      let mapped = List.filter (fun f -> List.mem_assoc f.name maps) functions in
      let types = List.concat_map (fun f -> List.map Spelling.ty (f.inputs @ [ f.output ])) mapped in
      let imports =
        if mapped = [] then imports else Spelling.imports ~except:imported (String.concat " " (equations :: types)) in
      let lines = List.filter (( <> ) "") [ imports; head ] in
      String.concat "\n\n" (String.concat "\n" lines :: equations :: Records.definitions records looks_inside)
    end in
  let prover = Theorem.make ~file ~cases:!budget ~records t.target t.functions in
  let automatic (d : Resolved.definition) = List.mem_assoc ("Code." ^ Model.claim d.func) targets in
  let proofs = List.map (Theorem.prove prover) (List.filter automatic definitions) in
  let goal (claim, name) =
    match List.assoc_opt name t.functions with
    | Some d when String.starts_with ~prefix:"proof_" claim ->
      let goal = Goal.make ~records t.target t.functions d in
      let fixed (limit, _) = List.mem_assoc limit goal.anchors in
      if d.linear then List.iter (fun (limit, _) -> ignore (Goal.limit goal limit)) (List.filter fixed Digits.limits);
      Some (Goal.manual goal)
    | _ -> None in
  let code = String.concat "\n\n" (head :: List.map (Model.func ~checked) definitions) ^ "\n" in
  let lift (claim, name) =
    if String.starts_with ~prefix:"lifted_" claim then
      Some (Theorem.lift prover (List.assoc name t.functions) (List.assoc name maps))
    else None in
  let helpers, wrappers = List.split (List.filter_map lift targets) in
  let proofs = String.concat "\n\n" (proofs @ List.filter_map goal targets @ helpers) in
  let main = String.concat "" (Laws.main_module laws :: List.map (Printf.sprintf "\n\n%s\n") wrappers) in
  let shared = if scheduler = None then [] else List.map (fun name -> "Code.Parallel." ^ name, name) (Scheduler.claims (Scheduler.use (Parallel.sites functions))) in
  ("Code.antt", code ^ "\n" ^ proofs ^ "\n") :: ("Lib.antt", main) :: files, targets @ shared
