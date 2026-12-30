(* The whole translation of a module on machine integers. *)
open Program

(* The numbers and the characters that a module mentions, by their names in [Digits]. *)
let mentioned text =
  let name = Str.regexp {|\bDigits\.\(n\|neg\|magnitude\|byte\)\([0-9]+\)\b|} in
  let rec find found from =
    match Str.search_forward name text from with
    | exception Not_found -> found
    | _ ->
      let kind = Str.matched_group 1 text and n = Z.of_string (Str.matched_group 2 text) in
      find ((kind = "byte", if kind = "neg" then Z.neg n else n) :: found) (Str.match_end ()) in
  let bytes, numbers = List.partition fst (find [] 0) in
  let all found = List.sort_uniq Z.compare (List.map snd found) in
  all numbers, List.map Z.to_int (all bytes)

(* Define these numbers and those of the machine, for proofs that add constants. *)
let digits (target : Target.t) (literals, bytes) =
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
  let byte code =
    let short = Str.global_replace (Str.regexp {|Digits\.\|₀|}) "" in
    let value = Term.show (Digits.literal (Z.of_int code)) in
    let value = match code with 0 -> "(pos zero)" | 1 -> "(pos (suc zero))" | _ -> short value in
    Printf.sprintf "pub byte%d : Le (pos zero) %s × Le %s n255\nbyte%d = %s" code value value code (short (Text.write (Digits.byte_proof code))) in
  let radix = String.trim (Library.file "radix") in
  let base = String.concat radix (Str.split_delim (Str.regexp_string "@radix@") (Library.file "digits")) in
  let definitions =
    List.map magnitude (List.sort_uniq Z.compare (List.map Z.abs values))
    @ List.filter_map number values @ List.map limit limits @ List.map byte bytes in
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

(* Equal values have equal parts. *)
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

(* The parts of the library that a module uses, with the lines that import them, and whether it
   does arithmetic with sums. *)
let support ~stored ~checked ~scheduler ~interfaces ~relies ~uses:above (t : Resolve.t) definitions =
  let bodies = List.concat_map (fun (d : Resolved.definition) -> Resolved.parts d.body) definitions in
  let functions = List.map (fun (d : Resolved.definition) -> d.func) definitions in
  let has_node test = List.exists (Resolved.exists (fun e -> test e.Resolved.node)) bodies in
  let ruled = List.filter (fun f -> f.rules <> []) functions in
  let shown test = List.exists test interfaces in
  let contract = relies || ruled <> [] || t.unwraps || has_node (function Assert _ | Unreachable _ -> true | _ -> false) in
  let quotient = shown Surface.quotients || has_node (function Divide _ -> true | _ -> false) in
  let times = shown Surface.times || has_node (function Multiply _ -> true | _ -> false) in
  let optional t = Fragment.exists_type Fragment.option (Fragment.element t) in
  (* A worker that applies a data function never looks inside a type. *)
  let inside (d : Resolved.definition) = match d.body with Map _ -> false | _ -> Layouts.inside t.layouts Fragment.option d.func in
  let choice =
    List.exists (fun f -> List.exists optional f.inputs) functions || List.exists inside definitions
    || shown Surface.options || List.exists Resolved.options bodies in
  let linear = shown Surface.numbers || List.exists (fun (d : Resolved.definition) -> d.linear) definitions in
  let characters (d : Resolved.definition) = Layouts.characters t.layouts d.func in
  let characters =
    List.exists characters definitions || shown (fun (i : Surface.t) -> List.exists characters (i.shown @ i.promises)) in
  let product = linear && (shown Surface.products || has_node (function Scale _ | Multiply _ | Divide _ -> true | _ -> false)) in
  let has test = List.exists (fun (d : Resolved.definition) -> test d.body) definitions in
  let loop test = List.exists (fun f -> match traversal f with Some t -> test t.operation | None -> false) functions in
  let ruled_by kinds = List.exists (fun f -> List.exists (fun kind -> rule kind f <> None) kinds) functions in
  let searches kind = has (function Search { search; _ } -> kind (Search.library search) | _ -> false) in
  let fills = loop (function Fill { ranges = None; _ } -> true | _ -> false) in
  let slices = loop (function Fill { ranges = Some _; _ } -> true | _ -> false) in
  let direct = slices || fills || loop (function Tabulate | Search _ -> true | _ -> false) in
  let iteration = loop (function Fold { counter; _ } -> counter | _ -> false) || ruled_by [ Step ] in
  let guard = List.exists (fun f -> match rule Requires f with Some r -> r.universal | None -> false) functions in
  (* A proof about what a loop makes chains equations, as one about a recursive function does. *)
  let used = has_node (function Call { callee; _ } -> makes callee.func | _ -> false) in
  let recursive = shown Surface.recursive || used || List.exists (fun f -> f.recursive) functions in
  let part condition name lines =
    if not condition then None
    else Some (("pub mod " ^ name) :: lines, ("Code/" ^ name ^ ".antt", Library.file (String.lowercase_ascii name))) in
  let parts =
    [ part contract "Contract" (List.map describe ruled);
      part quotient "Quotient" [];
      part times "Times" [];
      part choice "Choice" [ "from std.Option use Option, none as none₀, some as some₀" ];
      part (shown Surface.tuples || List.exists (Layouts.mentions t.layouts Surface.tuple) functions) "Tuple" [];
      part linear "Linear" [];
      (if linear then Some ([ "pub mod Digits" ], ("", "")) else None);
      part product "Product" [];
      part characters "Characters" [];
      part (has_node (function Join _ | Slice _ -> true | _ -> false)) "Pieces" [];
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
      part relies "Promise" [];
      part recursive "Recursion" (if scheduler = None then [ "from std.Nat use ℕ" ] else []);
      (if ruled_by [ Same_as; First; Test ] then
         Some ([ "pub mod Reference" ], ("Code/Reference.antt", references functions)) else None);
      Option.map (fun source -> [ Parallel.imports ], ("Code/Parallel.antt", source)) scheduler;
      (if linear && scheduler = None then Some ([ "from std.Nat use suc as suc₀" ], ("", "")) else None);
      part (quotient || times || checked) "Checked" [] ] in
  (* The imports for parallel calls name this one already. *)
  let parts =
    if scheduler = None then parts
    else List.map (function lines, (("Code/Checked.antt", _) as file) when lines <> None -> None, file | part -> part)
        (List.map (function Some (lines, file) -> Some lines, file | None -> None, ("", "")) parts)
         |> List.map (fun (lines, file) -> if fst file = "" && lines = None then None else Some (Option.value lines ~default:[], file)) in
  let parts = List.filter_map Fun.id parts in
  let files = List.filter (fun (name, _) -> name <> "") (List.map snd parts) in
  String.concat "\n" (((if stored then header ^ equal_fields else header) :: above) @ List.concat_map fst parts), ("Code/Machine.antt", Library.file "machine") :: files, linear

(* The names that the generated machine code defines or imports next to plain data. *)
let provided = [ "Machine"; "Parallel"; "Contract"; "Checked"; "Direct"; "Linear"; "Digits"; "Product"; "Times"; "Characters"; "Pieces"; "Recursion"; "Steps"; "Texts"; "Promise"; "Choice"; "Tuple"; "ℤ" ]

(* Resolve the functions of a module. Their names must not meet those of the generated code. *)
let resolve ?libraries ?offers ?(layouts = []) ?(maps = []) ~file target declarations =
  let t = Resolve.make ?libraries ?offers ~file ~layouts ~maps target in
  let functions = functions declarations in
  let reserved = List.filter (fun name -> name <> "some" && name <> "none") Names.reserved in
  let looping = List.filter (fun f -> traversal f <> None) functions in
  let finishing = List.map (fun f -> "finish_" ^ f.name) looping in
  let declare = Names.checker ~file ~taken:(reserved @ List.map Model.claim functions @ finishing) in
  let func d =
    match d with
    | Function_def f -> f
    | Data_type d -> Issue.unsupported ~file d.data_span "expected a nonrecursive machine function with a direct body" in
  List.iter declare declarations;
  (* A group goes where its last function is, after all that the others use. *)
  let functions = List.map func declarations in
  let groups = Blocks.sort ~name:(fun f -> f.name) ~needs:Groups.links functions in
  let last group = List.length functions - Option.get (List.find_index (fun f -> List.memq f group) (List.rev functions)) in
  List.iter (Resolve.add t) (List.sort (fun a b -> compare (last a) (last b)) groups);
  t

let agree caller library =
  if caller <> library then failwith "provider and caller have different native targets"

(* A module of this project, as those that use it see it. *)
let library ~libraries ~file (report : Decode.report) declarations : Resolved.library =
  let hides = Groups.uses_machine ~file declarations in
  let t = resolve ~libraries ~offers:hides ~file (Target.of_report report) declarations in
  List.iter (fun (l : Resolved.library) -> agree t.target l.target) libraries;
  { library = Links.unit_of file; file; target = t.target; definitions = List.rev t.functions; below = libraries; hides }

(* The module with rules and laws that Vox found itself, if some help. *)
let with_guesses ?(libraries = []) ?alone ~closing ~file ~authored ~cases:budget (report : Decode.report) declarations =
  let data, maps =
    if libraries <> [] then [], []
    else let g = Groups.split ?alone ~file declarations in g.data, g.maps in
  if maps <> [] then None
  else begin
    let layouts = Layouts.make data and target = Target.of_report report in
    let resolve declarations =
      let declarations = Groups.plain ~file declarations in
      let mine = function
        | Function_def f -> not (List.exists (function Function_def g -> g.name = f.name | Data_type _ -> false) data)
        | Data_type _ -> false in
      resolve ~libraries ~layouts ~file target (List.filter mine declarations) in
    let search ?known ?memory ?first ?patient ~mine ~cases declarations =
      let t = resolve declarations in
      let prover = Theorem.make ~libraries ~closing ~quiet:true ~file ~cases ~layouts t.target t.functions in
      let stops, wrong = Theorem.gaps ?known ?memory ?first ?patient ~mine prover (List.rev_map snd t.functions) in
      stops, wrong, prover.search.cases in
    let gaps ~mine ~patient ~cases declarations =
      let stops, wrong, cases = search ~patient ~mine ~cases declarations in
      List.map snd stops @ wrong, cases in
    let observed declarations = (resolve declarations).functions in
    let ruled = Guesses.find ~libraries ~layouts ~resolve:observed ~gaps target declarations in
    (* The laws below don't change any function. *)
    let memory = Theorem.memory () in
    let holds ~known declarations name =
      let stops, wrong, _ = search ~known ~memory ~mine:(fun (f : func) -> f.name = name) ~cases:Guesses.most_paths declarations in
      stops = [] && wrong = [] in
    let then_ add found = match add (Option.value found ~default:declarations) with Some _ as more -> more | None -> found in
    let moved = then_ (Moves.add ~holds) ruled in
    (* A property or a promise without a proof may need laws about tests, which take more time. The
       whole module has to do with the same [budget] as for its real proof. *)
    let open_ ~skip program =
      let known = List.filter_map (fun (f : func) -> if f.check <> None then Some f.name else None) (functions program) in
      let mine (f : func) = not (List.mem f.name skip) in
      let stops, _, _ = search ~known ~memory ~first:true ~mine ~cases:budget program in
      Option.map fst (List.nth_opt stops 0) in
    then_ (Moves.add ~tests:{ open_; authored } ~holds) moved
  end

(* Read a module. The result proves it. [libraries] are those that it uses itself, and [all] has
   those further down too. Some have laws that their author proved. [maps] are its workers if they all apply functions of
   a library of plain data. *)
let read ?(libraries = []) ?(all = []) ?(proved_by_author = []) ?(offered = false) ?alone ?maps ~file (report : Decode.report) declarations =
  let imported = maps <> None in
  let { Groups.machine = functions; data; maps } =
    match maps with
    | Some maps -> { Groups.machine = functions declarations; data = []; maps }
    (* A module that uses others has no plain data of its own. *)
    | None when libraries <> [] -> { machine = functions declarations; data = []; maps = [] }
    | None -> Groups.split ?alone ~file declarations in
  let allow_empty = offered in
  let offered = offered && data = [] in
  let hides = offered && Groups.uses_machine ~file declarations in
  let layouts = Layouts.make data in
  let data = Data_module.spelled ~file data in
  let target = Target.of_report report in
  let declared = if data = [] then declarations else List.map (fun f -> Function_def f) functions in
  let t = resolve ~libraries ~offers:hides ~layouts ~maps ~file target declared in
  let literals = List.sort_uniq Z.compare t.literals in
  let authored = Authored.make ~file ~layouts declarations t.functions in
  Meaning.check ~file ~libraries ~layouts ~authored ~literals target (List.rev t.functions);
  let looks_inside = List.filter (fun f -> not (List.mem_assoc f.name maps)) functions in
  let definitions = List.rev_map snd t.functions in
  let recursive = List.exists (fun (d : Resolved.definition) -> d.func.recursive) definitions in
  let checked =
    offered || recursive || libraries <> [] || List.exists (fun (d : Resolved.definition) -> Resolved.loops d.body) definitions in
  let interfaces = Surface.closure libraries in
  (* Equal values with parts have equal parts. *)
  let several ty = Layouts.unknown layouts ty || (Fragment.array ty && Layouts.fields layouts (Fragment.element ty) <> None) in
  let stored = List.exists (fun f -> List.exists several (Fragment.types f)) looks_inside in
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
  (* A call can also depend on a rule from further down. *)
  let assumed (l : Resolved.library) =
    let promise (p : Promise.t) = p.unit_name = l.library in
    List.exists (fun (d : Resolved.definition) -> List.exists promise d.context) definitions in
  let direct l = List.memq l libraries in
  let relied = List.filter (fun l -> direct l || assumed l) (Surface.reachable libraries) in
  let uses =
    (if imported then [ "use vox.Provider" ] else [])
    @ List.map (fun (l : Resolved.library) -> "use vox.Interface." ^ Promise.interface l.library) relied in
  let head, files, linear = support ~stored ~checked ~scheduler ~interfaces ~relies:(offered || recursive || libraries <> []) ~uses t definitions in
  let own = List.concat_map (fun f -> [ f.name; Model.claim f; "Goal_" ^ f.name ]) functions @ provided in
  let distinct f =
    let check name =
      if List.mem name own then
        Issue.unsupported ~file f.span "choose a different name for %s, generated proof name in use" name in
    List.iter check [ Splits.claim f; "Goal_" ^ f.name ] in
  List.iter distinct (Splits.marked data);
  let claimed = List.filter (fun (f : func) -> f.owner = None) functions in
  let generated = List.map (fun f -> "Code." ^ Model.claim f, f.name) claimed @ Data_module.generated data in
  List.iter (fun (l : Resolved.library) -> agree target l.target) libraries;
  fun ~laws ~required ~budget ->
  let manual = Laws.manual (Option.value laws ~default:"") in
  let targets = Laws.targets ~allow_empty ~file:(Laws.file file) ~generated ~required laws declarations in
  (* A theorem that the author writes about an element is only complete after this code. The
     theorem about the worker follows it there. *)
  let lifted (claim, name) =
    match List.assoc_opt name maps with
    | Some m when (not imported) && claim = "Code.check_" ^ name && List.mem m.Data_map.func.name manual -> "lifted_" ^ name, name
    | _ -> claim, name in
  let targets = List.map lifted targets in
  (* A worker can have a type, such as a list, that no data function here mentions. *)
  let mapped = List.filter (fun f -> List.mem_assoc f.name maps) functions in
  let types = List.concat_map (fun f -> List.map Spelling.ty (f.inputs @ [ f.output ])) mapped in
  let options = if List.mem_assoc "Code/Choice.antt" files then List.assoc "Option" Spelling.library else [] in
  let eliminators = Eliminators.definitions ~checked ~recursive layouts looks_inside in
  let head =
    if data = [] && eliminators = [] then
      let imports = Spelling.imports ~except:([ "Bool"; "ℤ" ] @ options) (String.concat " " types) in
      String.concat "\n" (List.filter (( <> ) "") [ imports; head ])
    else begin
      let imported =
        [ "Bool"; "true"; "false"; "refl"; "◌≡◌"; "ℤ"; "pos₀"; "zero₀" ]
        @ (if linear then [ "suc₀" ] else []) @ (if recursive then [ "ℕ" ] else [])
        @ (if scheduler = None then [] else [ "[]"; "◌∷◌"; "suc₀"; "ℕ"; "◌+◌" ]) @ options in
      let imports, equations = Data_module.sections ~taken:own ~imported ~file ~budget ~manual data in
      let imports =
        if mapped = [] && eliminators = [] then imports
        else Spelling.imports ~except:imported (String.concat " " ((equations :: types) @ eliminators)) in
      let lines = List.filter (( <> ) "") [ imports; head ] in
      String.concat "\n\n" (List.filter (( <> ) "") (String.concat "\n" lines :: equations :: eliminators))
    end in
  let prover = Theorem.make ~libraries ~closing:(laws = None && not offered) ~authored ~file ~cases:!budget ~layouts t.target t.functions in
  let automatic (d : Resolved.definition) = List.mem_assoc ("Code." ^ Model.claim d.func) targets || (d.func.recursive && d.func.owner <> None) in
  let groups = Resolved.groups definitions in
  let prove group =
    match List.filter automatic group with
    | [] -> None
    | proved when List.compare_lengths proved group < 0 ->
      let d = List.find (fun d -> not (automatic d)) group in
      Issue.unsupported ~file d.func.span "%s needs other functions that need it, so its proof can't be your own yet" (Text.dotted d.func.name)
    | group -> Some (Theorem.prove prover group) in
  let proofs = List.filter_map prove groups in
  let folded = prover.search.folded in
  let proofs = List.map (fun text -> text folded) proofs in
  (* Only a proof that reads the definition of a function that counts its steps needs these. *)
  let head, grown, files =
    match List.filter (fun d -> List.memq d prover.search.opened) definitions with
    | [] -> head, [], files
    | opened ->
      "pub mod Steps\n" ^ head, Eliminators.growth layouts looks_inside @ List.map (Grown.block ~folded) opened, files @ [ "Code/Steps.antt", Library.file "steps" ] in
  let head, files =
    if not (List.exists Exact.has_text prover.search.exact) then head, files
    else "pub mod Texts\n" ^ head, files @ [ "Code/Texts.antt", Library.file "texts" ] in
  let grown = grown @ Looser.blocks layouts prover.search.looser @ Exact.blocks layouts prover.search.exact @ List.map (Exact.taking layouts) prover.search.taken in
  let goal (claim, name) =
    match List.assoc_opt name t.functions with
    | Some d when String.starts_with ~prefix:"proof_" claim ->
      let goal = Goal.make ~layouts t.target t.functions d in
      Some (claim, Goal.manual (if d.linear then Goal.with_limits goal else goal))
    | _ -> None in
  let code = String.concat "\n\n" (head :: List.map (Model.block ~place:(if offered then Library_code else Code) ~folded ~layouts ~checked) groups @ grown) ^ "\n" in
  let lift (claim, name) =
    if String.starts_with ~prefix:"lifted_" claim then
      Some (Theorem.lift prover (List.assoc name t.functions) (List.assoc name maps))
    else None in
  let helpers, wrappers = List.split (List.filter_map lift targets) in
  let goals = List.filter_map goal targets in
  let proofs = String.concat "\n\n" (proofs @ List.map (fun (_, (g : Draft.t)) -> g.statement) goals @ helpers) in
  let main = String.concat "" (Laws.main_module laws :: List.map (Printf.sprintf "\n\n%s\n") wrappers) in
  let shared = if scheduler = None then [] else List.map (fun name -> "Code.Parallel." ^ name, name) (Scheduler.claims (Scheduler.use (Parallel.sites functions))) in
  (* Prove the rules that other modules rely on. *)
  let own : Resolved.library =
    { library = Links.unit_of file; file; target; definitions = List.rev t.functions; below = libraries; hides } in
  let surface = Surface.make own in
  let kept (d : Resolved.definition) =
    let theorem = if List.mem d.func.name manual then None else Some (List.assoc d.func.name prover.proved) in
    "\n\n" ^ Surface.kept surface d theorem ^ "\n" in
  let interfaces = if surface.promises = [] then interfaces else Surface.closure (libraries @ [ own ]) in
  let main = (if interfaces = [] then "" else "mod Interface\n") ^ main ^ String.concat "" (List.map kept surface.promises) in
  let keeps = List.map (fun (d : Resolved.definition) -> "keeps_" ^ d.func.name, d.func.name) surface.promises in
  let about_scheduler = List.map fst shared in
  let about_data (claim, name) =
    List.exists (fun f -> f.name = name) (Program.functions data) && not (List.mem claim about_scheduler) in
  let on_data, on_machine = List.partition about_data targets in
  let checked =
    { Audit.target; layouts; functions = List.rev t.functions; claims = about_scheduler;
      linked = libraries <> [] } in
  let audit statements =
    List.iter (fun (claim, name) -> Audit.kept own (name, claim) statements) keeps;
    Audit.machine checked on_machine statements;
    Audit.data data on_data statements in
  let relied_rules (s : Surface.t) =
    let name = s.library.library in
    if s.promises = [] || name = own.library then None else Some (name, Promise.path name) in
  let needs_proof (l : Resolved.library) =
    let checked (_, (d : Resolved.definition)) = d.func.check <> None in
    if l.hides || List.mem l.file proved_by_author || List.exists checked l.definitions then Some l.library else None in
  let files = ("Code.antt", code ^ "\n" ^ proofs ^ "\n") :: ("Lib.antt", main) :: files @ Surface.files interfaces in
  let numbers = if linear then [ "Code/Digits.antt", digits t.target (mentioned (String.concat "\n" (List.map snd files))) ] else [] in
  { Proof.files = files @ numbers;
    targets = targets @ shared @ keeps; audit; instead = None;
    contents =
      { client = declarations; imported = []; provider = None; machine = definitions; scheduler = about_scheduler; hypotheses = [];
        written = goals @ Data_module.written ~manual data;
        offers = if surface.promises = [] then None else Some (Promise.path own.library);
        relies = List.filter_map relied_rules interfaces;
        proved = List.filter_map needs_proof all } }
