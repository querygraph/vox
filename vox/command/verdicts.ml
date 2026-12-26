(* One verdict on every function, in the format that Vox shares with Rox. COMMON.md in the grotto
   repository describes it. When a problem stops the check, each function still says what it waits for. *)
open Vox_translate
open Vox_build
open Vox_report

type verdict = Proved | Partial | Refuted | Open | Unknown

let named = [ Proved, "proved"; Partial, "partial"; Refuted, "refuted"; Open, "open"; Unknown, "unknown" ]

type why = { cause : string; message : string; file : string; line : int }
type judged = { file : string; func : Outline.found; verdict : verdict; why : why list }

(* {1 Problems} *)

(* What a problem says of the function that it is in, and its name without anything from this code. *)
let meaning = function
  | "V110" -> Refuted, Some "a counterexample"
  | "V302" -> Open, Some "needs a proof"
  | "V303" -> Open, Some "needs a written proof"
  | "V402" -> Open, Some "the proof budget ran out"
  | "V202" -> Unknown, Some "does not compile"
  | "V304" -> Unknown, Some "the proof is out of date"
  | "V401" -> Unknown, Some "a program took too long"
  | "V501" -> Unknown, Some "a tool failed"
  | _ -> Unknown, None

(* The first sentence, with [..] for each function of these files. *)
let unnamed functions message =
  let first = List.hd (Str.split (Str.regexp "\\. ") message) in
  let word = function
    | Str.Text name when List.exists (fun (f : Outline.found) -> f.name = name) functions -> ".."
    | Text other | Delim other -> other in
  String.concat "" (List.map word (Str.full_split (Str.regexp "[^A-Za-z0-9_'.]+") first))

let why functions ~file ~line code message =
  { cause = Option.value (snd (meaning code)) ~default:(unnamed functions message); message = Vox_translate.Text.dotted message; file; line }

(* {1 Verdicts} *)

let stopped files (issues : Issue.t list) =
  let all = List.concat_map snd files in
  let reason (i : Issue.t) = i, why all ~file:i.file ~line:i.span.first.line i.code i.message in
  let reasons = List.map reason issues in
  let judge file (func : Outline.found) =
    let first, last = func.lines in
    let here ((i : Issue.t), _) = i.file = file && first <= i.span.first.line && i.span.first.line <= last in
    match List.filter here reasons with
    | [] -> { file; func; verdict = Unknown; why = List.map snd reasons }
    | (worst, _) :: _ as own -> { file; func; verdict = fst (meaning worst.code); why = List.map snd own } in
  List.concat_map (fun (file, functions) -> List.map (judge file) functions) files

let proved files results =
  let judge file (func : Outline.found) =
    let of_unit (u : Functions.unit_) =
      if u.file <> file then None else List.find_opt (fun (r : Functions.row) -> Vox_translate.Text.dotted r.func = func.name) u.rows in
    let because verdict cause = { file; func; verdict; why = [ { cause; message = func.name ^ " has " ^ cause; file; line = fst func.lines } ] } in
    match List.find_map of_unit (List.concat_map (fun (r : Result.t) -> r.units) results) with
    | None | Some { outside = true; _ } -> because Unknown "no place in the proof"
    | Some row when Functions.direct row = [] -> because Partial "no claim of its own"
    | Some _ -> { file; func; verdict = Proved; why = [] } in
  List.concat_map (fun (file, functions) -> List.map (judge file) functions) files

let judge files = function
  | Outcome.Done results -> proved files results
  | Problems issues -> stopped files issues
  | Failed { code; message; _ } ->
    let judge file func = { file; func; verdict = Unknown; why = [ why (List.concat_map snd files) ~file ~line:(fst func.Outline.lines) code message ] } in
    List.concat_map (fun (file, functions) -> List.map (judge file) functions) files

(* {1 The report} *)

(* What a caller has to see to, and what is to be proved. A step only says how a loop goes on. *)
let sorted rules =
  let rules = List.filter (fun (key, _) -> key <> "step") rules in
  List.partition (fun (key, _) -> key = "requires") rules

let json judged : Json.t =
  let text (key, name) = String.concat " " (key :: Option.to_list name) in
  let one { file; func; verdict = verdict_; why } : Json.t =
    let given, rules = sorted func.rules in
    let asked = if verdict_ = Partial then [] else "safe" :: List.map text rules in
    (* A problem doesn't say which of several things it is about. *)
    let each = match verdict_, asked with Proved, _ | _, [ _ ] -> verdict_ | _ -> Unknown in
    let verdict v = Json.text (List.assoc v named) in
    let question text : Json.t = `Assoc [ "text", Json.text text; "verdict", verdict each ] in
    let reason { cause; message; file; line } : Json.t =
      `Assoc [ "cause", Json.text cause; "message", Json.text message; "file", Json.text file; "line", `Int line ] in
    `Assoc
      [ "file", Json.text file; "function", Json.text func.name; "line", `Int (fst func.lines); "verdict", verdict verdict_;
        "given", Json.texts (List.map text given); "asked", `List (List.map question asked); "why", `List (List.map reason why) ] in
  `Assoc [ "format", Json.text "verdicts-1"; "tool", Json.text "vox"; "functions", `List (List.map one judged) ]

(* The functions of these modules, with the rules of their interfaces. *)
let functions modules =
  let one m =
    let sources = Project.sources { m with Project.uses = [] } in
    let name = Project.name m in
    name, Outline.read ~file:name ?interface:(List.assoc_opt (name ^ "i") sources) (List.assoc name sources) in
  List.map one modules
