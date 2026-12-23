(* The policy of TypeSec: three finite tables, and the function that uses them for one row. *)
module J = Yojson.Safe.Util

let bits = [ "false"; "true" ]
let levels = [ "Public"; "Internal"; "Sensitive"; "Secret" ]
let reasons = [ "Outside"; "Quarantined"; "Invalid"; "Expired"; "Denied"; "Visible" ]
let actions = [ "Suppress"; "Redact"; "Reveal" ]

let rec product = function [] -> [ [] ] | xs :: rest -> List.concat_map (fun x -> List.map (List.cons x) (product rest)) xs
let position x xs = Option.get (List.find_index (( = ) x) xs)
let texts json = List.map J.to_string (J.to_list json)

(* The names that a term may have come from here, whatever the reader prints. *)
let term atom =
  if List.mem atom bits then atom
  else if List.mem atom (levels @ reasons @ actions) then "ts" ^ atom
  else failwith ("unknown constructor " ^ atom)

(* {1 The tables} *)

type table = { name : string; inputs : string list list; outputs : string list list; specified : string list -> string list }

let labels = function
  | [ a; b ] -> let within = position a levels <= position b levels in [ string_of_bool within; (if within then b else a) ]
  | _ -> invalid_arg "labels"

(* The first fact that speaks against the row. *)
let verdict facts =
  let good = [ "true"; "true"; "true"; "false"; "true" ] in
  let rec go = function
    | reason :: _, fact :: _, good :: _ when fact <> good -> reason
    | _ :: reasons, _ :: facts, _ :: good -> go (reasons, facts, good)
    | _ -> "Visible" in
  [ go (reasons, facts, good) ]

let disclosure = function
  | [ within; report ] -> [ (if within = "true" then "Reveal" else if report = "true" then "Redact" else "Suppress") ]
  | _ -> invalid_arg "disclosure"

let tables =
  [ { name = "labels"; inputs = [ levels; levels ]; outputs = [ bits; levels ]; specified = labels };
    { name = "verdict"; inputs = [ bits; bits; bits; bits; bits ]; outputs = [ reasons ]; specified = verdict };
    { name = "disclosure"; inputs = [ bits; bits ]; outputs = [ actions ]; specified = disclosure } ]

type row = { arguments : string list; answers : string list; span : Vox_translate.Issue.span }

let rows report table =
  let read arguments json =
    let row = { arguments; answers = texts (J.member "outputs" json); span = Problem.place json } in
    if texts (J.member "inputs" json) <> arguments then failwith ("unexpected inputs in " ^ table.name);
    if List.compare_lengths row.answers table.outputs <> 0 || not (List.for_all2 (fun x l -> List.mem x l) row.answers table.outputs) then
      failwith ("unexpected answer in " ^ table.name);
    row in
  let found = J.to_list (J.member "rows" (J.member table.name (J.member "tables" report))) in
  let expected = product table.inputs in
  if List.compare_lengths expected found <> 0 then failwith ("wrong number of rows in " ^ table.name);
  List.map2 read expected found

let table_problem report =
  let wrong table row =
    let wanted = table.specified row.arguments in
    if row.answers = wanted then None
    else
      Some (Problem.at ~file:Unit.verified.source ~code:"V103" row.span "%s(%s) returned %s. Expected %s." table.name
              (String.concat ", " row.arguments) (String.concat ", " row.answers) (String.concat ", " wanted)) in
  List.find_map (fun table -> List.find_map (wrong table) (rows report table)) tables

let equation name arguments answers =
  let answer = String.concat ", " (List.map term answers) in
  let answer = if List.length answers > 1 then "(" ^ answer ^ ")" else answer in
  Printf.sprintf "%sTable %s = %s" name (String.concat " " (List.map term arguments)) answer

(* A wrong answer makes [refl] fail in the kernel, since each case only computes. *)
let table_slots report =
  let slots table =
    let rows = rows report table and slot = String.uppercase_ascii table.name in
    let lines f = String.concat "\n" (List.map f rows) in
    [ "@" ^ slot ^ "@", lines (fun r -> equation table.name r.arguments r.answers);
      "@" ^ slot ^ "_PROOF@", lines (fun r -> Printf.sprintf "%s_ok %s = refl" table.name (String.concat " " (List.map term r.arguments))) ] in
  List.concat_map slots tables

(* One wrong answer for each table. *)
type row_edit = { claim : string; table : table; at : string list; answer : string list; mistake : string list }

let row_edits =
  let edit claim name at mistake =
    let table = List.find (fun t -> t.name = name) tables in
    { claim; table; at; answer = table.specified at; mistake } in
  [ edit "labels_ok" "labels" [ "Secret"; "Public" ] [ "true"; "Secret" ];
    edit "verdict_ok" "verdict" [ "true"; "false"; "true"; "false"; "true" ] [ "Visible" ];
    edit "disclosure_ok" "disclosure" [ "false"; "false" ] [ "Redact" ] ]

let table_negatives = List.map (fun e -> e.claim, equation e.table.name e.at e.answer, equation e.table.name e.at e.mistake) row_edits

let follow_row compiler root e =
  let output = function [ one ] -> one | many -> "(" ^ String.concat ", " many ^ ")" in
  let line answer = Printf.sprintf "| %s -> %s" (String.concat ", " e.at) (output answer) in
  let report = Unit.(retype compiler root verified (edited root verified [ line e.answer, line e.mistake ])) in
  let expected table arguments = if table.name = e.table.name && arguments = e.at then e.mistake else table.specified arguments in
  let as_expected table = List.for_all (fun r -> r.answers = expected table r.arguments) (rows report table) in
  if not (List.for_all as_expected tables) then failwith ("the edit for " ^ e.claim ^ " changed something else");
  if table_problem report = None then failwith ("no problem after the edit for " ^ e.claim)

(* {1 The decision about one row} *)

(* A value that the reader found, and where. *)
type found = { value : string; span : Vox_translate.Issue.span }
type arm = { patterns : found list; action : found }
type decision = { facts : found list; levels : found list; report : found list; gates : arm list; replies : arm list }

let facts = [ "inside"; "unrestricted"; "valid"; "expired"; "allowed" ]

let decision json =
  let json = J.member "operands" (J.member "recall" json) in
  let found json = { value = J.to_string (J.member "value" json); span = Problem.place json } in
  let values name allowed count =
    let l = List.map found (J.to_list (J.member name json)) in
    if List.length l <> count || List.exists (fun f -> not (List.mem f.value allowed)) l then failwith ("unexpected arguments for " ^ name);
    l in
  let arms name domain actions =
    let arm json = { patterns = List.map found (J.to_list (J.member "patterns" json)); action = found (J.member "action" json) } in
    let l = List.map arm (J.to_list (J.member name json)) in
    let covered = List.concat_map (fun a -> List.map (fun p -> p.value) a.patterns) l in
    if List.map (fun a -> a.action.value) l <> actions || List.exists (fun a -> a.patterns = []) l
       || List.sort compare covered <> List.sort compare domain then
      failwith ("unexpected cases for " ^ name);
    l in
  { facts = values "facts" facts 5; levels = values "levels" [ "level"; "ceiling" ] 2; report = values "report" bits 1;
    gates = arms "gates" reasons [ "stopHere"; "checkAccess" ]; replies = arms "replies" actions [ "giveId"; "omitId" ] }

(* Compare each of the four small calls on its own. A search could hide a wrong one behind another. *)
let decision_problem json =
  let d = decision json in
  let problem at role inputs want got =
    let inputs = String.concat ", " (List.map (fun (name, value) -> name ^ "=" ^ value) inputs) in
    Problem.at ~file:Unit.recall.source ~code:"V104" at.span "Recall.decide uses %s in %s. With %s, expected %s and observed %s." at.value role inputs
      want got in
  let one = function [ x ] -> x | _ -> assert false in
  let gate values =
    let row = List.combine facts values in
    let given = List.map (fun f -> List.assoc f.value row) d.facts in
    let want = one (verdict values) and got = one (verdict given) in
    if want = got then None
    else
      let _, at = List.find (fun ((a, b), _) -> a <> b) (List.combine (List.combine values given) d.facts) in
      Some (problem at "verdict" row want got) in
  let access pair =
    let row = List.combine [ "level"; "ceiling" ] pair in
    let given = List.map (fun f -> List.assoc f.value row) d.levels in
    let correct = List.hd (labels pair) and actual = List.hd (labels given) in
    let want = one (disclosure [ correct; "false" ]) and got = one (disclosure [ actual; (one d.report).value ]) in
    if want = got then None
    else if actual = correct then Some (problem (one d.report) "disclosure" row want got)
    else Some (problem (List.nth d.levels (if List.hd given <> List.hd pair then 0 else 1)) "labels" row want got) in
  let arm role expected (arm : arm) =
    let wrong p =
      let want = expected p.value in
      if want = arm.action.value then None else Some (problem p role [ "constructor", p.value ] want arm.action.value) in
    List.find_map wrong arm.patterns in
  let gate_arm = arm "gates" (fun reason -> if reason = "Visible" then "checkAccess" else "stopHere") in
  let reply_arm = arm "replies" (fun action -> if action = "Reveal" then "giveId" else "omitId") in
  let first f l () = List.find_map f l in
  List.find_map (fun f -> f ())
    [ first gate (product [ bits; bits; bits; bits; bits ]); first access (product [ levels; levels ]); first gate_arm d.gates; first reply_arm d.replies ]

let decision_slots d =
  let values l = List.map (fun f -> f.value) l in
  let cases arms =
    let case a = Printf.sprintf "(%s ∷ [], %s)" (String.concat " ∷ " (List.map term (values a.patterns))) a.action.value in
    String.concat " ∷ " (List.map case arms @ [ "[]" ]) in
  let level = function "level" -> "rowLevel" | _ -> "callerLevel" in
  [ "@GATE_INPUTS@", "fiveFacts " ^ String.concat " " (List.map (fun f -> f ^ "Field") (values d.facts));
    "@ACCESS_INPUTS@", "compareLevels " ^ String.concat " " (List.map level (values d.levels) @ values d.report);
    "@VERDICT_CASES@", cases d.gates;
    "@DISCLOSURE_CASES@", cases d.replies ]

(* {2 Edits that type check} *)

(* Exchange names among the values of one part. [core] says how to repeat that in the text that the
   elaborator prints: the definition that has them, and the first two names there. *)
type exchange = { name : string; part : string; swap : (string * string) list; core : string option }

let both a b = [ a, b; b, a ]

let exchanges =
  let exchange ?core name part swap = { name; part; swap; core } in
  [ exchange "projected_reason" "facts" (both "inside" "unrestricted") ~core:"gateInputs vox.insideField vox.unrestrictedField";
    exchange "projected_action" "report" [ "false", "true" ] ~core:"accessInputs std.Bool.false std.Bool.true";
    exchange "matched_gate" "gates" (both "Outside" "Visible") ~core:"verdictCases vox.tsOutside vox.tsVisible";
    exchange "matched_reply" "replies" (both "Reveal" "Suppress") ~core:"disclosureCases vox.tsReveal vox.tsSuppress";
    exchange "expiry" "facts" [ "expired", "valid" ];
    exchange "purpose" "facts" [ "allowed", "inside" ];
    exchange "clearance" "levels" (both "level" "ceiling") ]

let in_part part d = match part with
  | "facts" -> d.facts
  | "levels" -> d.levels
  | "report" -> d.report
  | "gates" -> List.concat_map (fun a -> a.patterns) d.gates
  | _ -> List.concat_map (fun a -> a.patterns) d.replies

let exchanged e d =
  let value f = { f with value = Option.value (List.assoc_opt f.value e.swap) ~default:f.value } in
  let only part l = if e.part = part then List.map value l else l in
  let arms part l = if e.part = part then List.map (fun a -> { a with patterns = List.map value a.patterns }) l else l in
  { facts = only "facts" d.facts; levels = only "levels" d.levels; report = only "report" d.report; gates = arms "gates" d.gates;
    replies = arms "replies" d.replies }

(* Without the places, which an edit moves. *)
let values d = List.map (fun part -> List.map (fun f -> f.value) (in_part part d)) [ "facts"; "levels"; "report"; "gates"; "replies" ]

let decision_negatives d =
  let slots = decision_slots d in
  let one e =
    match List.filter (fun ((_, a), (_, b)) -> a <> b) (List.combine slots (decision_slots (exchanged e d))) with
    | [ (_, before), (_, after) ] when e.core <> None -> Some (e.name, before, after)
    | _ -> None in
  List.filter_map one exchanges

(* For the script that checks changed core text with each kernel. *)
let core_changes = List.filter_map (fun e -> Option.map (fun core -> e.name, core) e.core) exchanges

let follow_exchange compiler root e =
  let text = Unit.source root Unit.recall in
  let before = decision (Unit.read root Unit.recall) in
  let starts = 0 :: List.filter_map (fun i -> if text.[i] = '\n' then Some (i + 1) else None) (List.init (String.length text) Fun.id) in
  let offset (p : Vox_translate.Issue.position) = List.nth starts (p.line - 1) + p.column in
  let place f = offset f.span.first, offset f.span.last in
  let places = List.map (fun f -> f.value, place f) (in_part e.part before) in
  let written value = match List.assoc_opt value places with Some (a, b) -> String.sub text a (b - a) | None -> value in
  let edits = List.map (fun (from, into) -> List.assoc from places, written into) e.swap in
  (* From the end, so that the earlier places stay where they are. *)
  let replace text ((a, b), into) = String.sub text 0 a ^ into ^ Str.string_after text b in
  let edited = List.fold_left replace text (List.sort (fun a b -> compare b a) edits) in
  let report = Unit.retype compiler root Unit.recall edited in
  if values (decision report) <> values (exchanged e before) then failwith ("the edit for " ^ e.name ^ " changed something else");
  if decision_problem report = None then failwith ("no problem after the edit for " ^ e.name)
