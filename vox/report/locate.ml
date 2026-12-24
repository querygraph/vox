(* Find the place in the author's files that AnTT didn't accept. This only reads the output of a
   failed run, so it can never turn a failure into a proof. *)
open Vox_translate
open Vox_build
open Program

type found = { path : string; line : int; column : int; reason : string; more : string }

let before = "----- Vox elaboration -----\n"
let after = "----- Vox elaborated -----"

(* What AnTT said about the modules themselves. The output also has samples that it must refuse. *)
let elaboration output =
  match Str.bounded_split_delim (Str.regexp_string before) output 2 with
  | [ _; text ] when not (Text.contains after text) -> text
  | _ -> ""

let place = Str.regexp "^src/\\([^ \t\n:]+\\.antt\\):\\([0-9]+\\):\\([0-9]+\\): \\(.+\\)$"

(* Every message with a place, and the indented lines below it. *)
let messages text =
  let blank line = line <> "" && (line.[0] = ' ' || line.[0] = '\t') in
  let add found line =
    if Str.string_match place line 0 then begin
      let group n = Str.matched_group n line in
      { path = group 1; line = int_of_string (group 2); column = int_of_string (group 3) - 1; reason = group 4; more = "" } :: found
    end
    else match found with
      | last :: rest when blank line -> { last with more = last.more ^ "\n" ^ line } :: rest
      | _ -> found in
  let found = List.rev (List.fold_left add [] (String.split_on_char '\n' text)) in
  let starts prefix m = String.starts_with ~prefix m.reason in
  List.filter (fun m -> not (starts "note:" m || starts "DependsOnUnadmitted:" m || Text.contains "was not checked" m.reason)) found

(* AnTT counts characters, and an editor needs bytes. *)
let bytes row characters =
  let rec go at left = if left = 0 || at >= String.length row then at else go (at + Uchar.utf_decode_length (String.get_utf_8_uchar row at)) (left - 1) in
  go 0 characters

let span row ~line ~column ~length : Issue.span =
  { first = { line; column = bytes row column }; last = { line; column = bytes row (column + length) } }

(* An author's file, and how many lines Vox put before it. *)
type authored = { file : string; added : int }

let modules = Str.regexp "\\(\\(pub \\)?mod \\(Provider\\|Interface\\|Code\\)\n\\)*"

let authored (r : Checked.refused) path =
  let client = Laws.file (Project.name r.project) in
  let provider = match Project.closure r.project with m :: _ -> Laws.file (Project.name m) | [] -> client in
  let file = match path with
    | "Lib.antt" | "Proof.antt" -> Some client
    | "Provider.antt" | "Link/Provider.antt" -> Some provider
    | _ -> None in
  let added text =
    ignore (Str.string_match modules text 0);
    List.length (String.split_on_char '\n' (Str.matched_string text)) - 1 in
  match file, List.assoc_opt path r.proof.files with
  | Some file, Some text when List.mem_assoc file r.sources -> Some { file; added = (if path = "Proof.antt" then 0 else added text) }
  | _ -> None

let row (r : Checked.refused) path line =
  match List.assoc_opt path r.proof.files with
  | Some text -> Option.value (List.nth_opt (String.split_on_char '\n' text) (line - 1)) ~default:""
  | None -> ""


(* What rewriting could not finish, as in [... and `a ≡ b` is none]. A case that uses no smaller one
   starts with a search, which has nothing to say. *)
let left_over m =
  if Text.contains "`search`: no proof of" m.reason then "This case doesn't compute to true, and no property before it helps." else
  let rest = Str.regexp ", and `\\([^`]*\\)` is none" in
  match Str.search_forward rest m.more 0 with
  | exception Not_found -> m.reason
  | _ ->
    let rest = Str.matched_group 1 m.more in
    let side name word = if Text.contains (name ^ "₀") rest then [ Printf.sprintf "%s₀ is the %s side" name word ] else [] in
    let sides = side "left" "left" @ side "right" "right" in
    Printf.sprintf "What is left to show is %s.%s" rest (if sides = [] then "" else " Here " ^ String.concat " and " sides ^ ".")

(* A line of generated code that proves one case of a property. *)
let case (r : Checked.refused) ~file ~standalone declarations m =
  let text = String.trim (row r m.path m.line) in
  let head = List.hd (Str.split_delim (Str.regexp " = Prim\\.\\(simp\\|search\\|first_of\\) ") text) in
  let without_types = Str.global_replace (Str.regexp " {A[^ }]* = A[^ }]*}") "" in
  let one f =
    let claim = List.hd (String.split_on_char ' ' text) in
    if not (Induction.belongs f claim && (String.ends_with ~suffix:" = refl" text || head <> text)) then None
    else
      let arguments = Str.global_replace (Str.regexp " = refl$") "" (Str.string_after head (String.length claim)) in
      let hypotheses = Str.global_replace (Str.regexp "\\( h[₀₁₂₃₄₅₆₇₈₉]+\\)+$") "" in
      let arguments = [ String.trim (hypotheses (without_types arguments)) ] in
      let goal = match Induction.inner f claim with
        | Some name -> String.concat " " (name :: arguments)
        | None -> Splits.application f ~head:(fun ?types:_ name -> name) arguments in
      let calls = List.sort_uniq compare (List.map (fun s -> Printf.sprintf "%s requires %s" s.callee s.needs) f.sites) in
      let calls = if calls = [] then "" else Printf.sprintf " Check calls where %s." (String.concat ", " calls) in
      let model = if standalone then Printf.sprintf " Run vox model %s --goal %s for the full goal." file f.name else "" in
      let file, span = Splits.marker ~file f in
      Some (Issue.make ~file ~code:"V302" ~category:"proof" span "AnTT could not prove %s ≡ true. %s%s%s" goal (left_over m) calls model) in
  List.find_map one (Splits.marked declarations)

let about (r : Checked.refused) m =
  let contents = r.proof.contents in
  let client = Project.name r.project in
  match authored r m.path with
  | Some { file; added } when m.line > added ->
    let text = row r m.path m.line in
    let says = Str.regexp_case_fold "type ?mismatch\\|unsolved\\|⊢" in
    let message = m.reason ^ m.more in
    let message =
      match Str.search_forward says message 0 with
      | _ -> "AnTT could not discharge this obligation.\n" ^ message
      | exception Not_found -> message in
    Some (Issue.make ~file ~code:"V302" ~category:"proof" (span text ~line:(m.line - added) ~column:m.column ~length:1) "%s" message)
  | _ ->
    let provider = Option.value contents.provider ~default:[] in
    let library = match Project.closure r.project with l :: _ -> Project.name l | [] -> client in
    let found = match m.path with
      | "Code.antt" -> case r ~file:client ~standalone:(contents.provider = None) contents.client m
      | "Provider/Code.antt" | "Link/Provider/Code.antt" -> case r ~file:library ~standalone:false provider m
      | "Link.antt" ->
        let name = List.hd (String.split_on_char ' ' (row r m.path m.line)) in
        let subject = Option.map (Str.global_replace (Str.regexp_string "Client.") "") (List.assoc_opt ("Link." ^ name) r.proof.targets) in
        let same (f : func) = Some f.name = subject in
        let at f = if String.starts_with ~prefix:"check_" name then Splits.marker ~file:client f else client, f.span in
        Option.map
          (fun f ->
             let file, span = at f in
             Issue.make ~file ~code:"V302" ~category:"proof" span "could not apply the client proof to the provider. %s" m.reason)
          (List.find_opt same (functions contents.client))
      | _ -> None in
    match found with
    | Some _ -> found
    | None ->
      Some (Issue.make ~file:client ~code:"V501" ~category:"tool" Messages.start "AnTT rejected generated code at %s:%d:%d. %s" m.path m.line (m.column + 1) m.reason)

(* The author can leave [?] in a proof. Ask AnTT in a new run what is missing there. *)
let holes (r : Checked.refused) ~jobs text =
  let unfinished = Str.regexp "^src/[^ \n]+\\.antt: .* [1-9][0-9]* with holes" in
  match Str.search_forward unfinished text 0 with
  | exception Not_found -> []
  | _ ->
    let goal m =
      match authored r m.path with
      | Some { file; added } when m.line > added && String.starts_with ~prefix:"goal " m.reason ->
        let at = span (row r m.path m.line) ~line:(m.line - added) ~column:m.column ~length:1 in
        Some (Issue.make ~file ~code:"V302" ~category:"proof" at "Unfinished AnTT %s%s" m.reason m.more)
      | _ -> None in
    List.filter_map goal (messages (Option.value (Vox_kernels.Check.goals ~jobs r.proof.files) ~default:""))

let axiom (r : Checked.refused) text =
  let rejected = Str.regexp "^antt-project\\.json: axiom: vox\\.\\([^ \n]+\\)$" in
  match Str.search_forward rejected text 0 with
  | exception Not_found -> []
  | _ ->
    let parts = String.split_on_char '.' (Str.matched_group 1 text) in
    let name = List.nth parts (List.length parts - 1) in
    let owner = List.filteri (fun i _ -> i < List.length parts - 1) parts in
    let path = if owner = [] then "Lib.antt" else String.concat "/" owner ^ ".antt" in
    match authored r path with
    | None -> []
    | Some { file; added } ->
      let lines = String.split_on_char '\n' (List.assoc path r.proof.files) in
      let declaration = Str.regexp ("^[ \t]*\\(pub +\\)?axiom +\\(" ^ Str.quote name ^ "\\)[ \t]*:") in
      let at i line =
        if Str.string_match declaration line 0 then begin
          let start = Str.group_beginning 2 in
          Some { Issue.first = { line = i + 1 - added; column = start }; last = { line = i + 1 - added; column = start + String.length name } }
        end
        else None in
      let span = Option.value (List.find_map Fun.id (List.mapi at lines)) ~default:Messages.start in
      [ Issue.make ~file ~code:"V301" ~category:"contract" span "Vox requires a proof of %s and rejects axioms" name ]

(* The problems, the most useful one first. *)
let issues ~jobs (r : Checked.refused) =
  let text = elaboration r.output in
  let found = List.filter_map (about r) (messages text) in
  let broken, ours = List.partition (fun (i : Issue.t) -> i.code <> "V501") found in
  let support = List.filter (fun m -> String.starts_with ~prefix:"Code/" m.path) (messages text) in
  match support, broken, holes r ~jobs text, axiom r text, ours with
  | _ :: _, _, _, _, _ :: _ -> ours
  | _, (_ :: _ as l), _, _, _ | _, [], (_ :: _ as l), _, _ | _, [], [], (_ :: _ as l), _ | _, [], [], [], (_ :: _ as l) -> l
  | _, [], [], [], [] ->
    let length = String.length r.output and long = 1000 in
    let last = if length > long then String.sub r.output (length - long) long else r.output in
    [ Issue.make ~file:(Project.name r.project) ~code:"V501" ~category:"tool" Messages.start "AnTT did not finish the check. %s" last ]
