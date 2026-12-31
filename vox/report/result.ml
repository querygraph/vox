(* The checks of one command, and what a caller asked to see confirmed about them. *)
open Vox_translate
open Vox_build
module J = Yojson.Safe.Util

type t = { entry : Entry.t; units : Functions.unit_ list }

let make (entry : Entry.t) = { entry; units = Functions.units entry.checked }
let client t = List.find (fun (u : Functions.unit_) -> u.role = Client) t.units
let facts t = Facts.json t.entry.checked.report t.entry.checked.proof

let evidence t : Json.t =
  let e = t.entry in
  let c = e.checked in
  let digests prefix files : Json.t = Json.object_ (fun (name, bytes) -> prefix ^ name, Json.text (Vox_system.Sha256.string bytes)) files in
  match Store.result c with
  | `Assoc fields ->
    `Assoc
      (List.remove_assoc "format" fields @ [ "directory", Json.text e.directory; "sources", digests "source/" c.sources; "modules", digests "" c.proof.files ]
       @ facts t)
  | _ -> assert false

let json t : Json.t =
  `Assoc
    ([ "format", Json.text "vox-file-check-1"; "proof", `Bool true; "reused", `Bool (not t.entry.fresh); "key", Json.text t.entry.key;
       "files", `List (List.map Functions.json t.units); "evidence", evidence t ]
     @ Json.optional "replaySource" Json.text t.entry.replay)

(* {1 Asking about public functions} *)

let fail ?(span = Messages.start) ~file ~code format =
  Issue.raise_ ~file ~code ~category:"contract" span format

(* A unit, and a function that may be in a submodule. *)
let public_name = Str.regexp "^\\([A-Z][a-zA-Z0-9_]*\\)\\.\\(\\([A-Z][a-zA-Z0-9_]*\\.\\)*[a-zA-Z][a-zA-Z0-9_]*\\)$"
let split name =
  if Str.string_match public_name name 0 then let own = Str.matched_group 2 name in Some (Str.matched_group 1 name, Vox_translate.Text.undotted own) else None

(* What a check confirmed about the result of a function, in the words of the source. *)
let observed (row : Functions.row option) =
  match row with
  | None -> "no such function"
  | Some { public = false; _ } -> "private function"
  | Some { outside = true; _ } -> "outside the proof"
  | Some { claims; promise; _ } ->
    let about_result (c : Functions.claim) = List.mem c.kind [ "contract"; "check"; "proof"; "lifted" ] in
    if not (List.exists about_result claims) then "no direct result proof" else Option.value promise ~default:"no public result rule"

(* Every place in a project where a function was checked. A library can occur several times. *)
let occurrences results unit_name name =
  let units = List.concat_map (fun r -> List.map (fun u -> r, u) r.units) results in
  let found = List.filter (fun (_, (u : Functions.unit_)) -> u.unit_name = unit_name) units in
  List.map (fun (r, (u : Functions.unit_)) -> r, u, List.find_opt (fun (row : Functions.row) -> row.func = name) u.rows) found

type callers = { direct : string list; indirect : string list }

(* Follow a rule to every function whose proof assumes it, and to those that rely on these. *)
let callers target results =
  let own r = List.map (fun (name, rules) -> (client r).unit_name ^ "." ^ Vox_translate.Text.dotted name, rules) (Facts.assumes r.entry.checked.proof.contents) in
  let assumes = List.concat_map own results in
  let using rule = List.filter_map (fun (name, rules) -> if List.mem rule rules then Some name else None) assumes in
  let direct = List.sort_uniq compare (using target) in
  let rec above seen = function
    | [] -> seen
    | rule :: rest ->
      let next = List.filter (fun name -> not (List.mem name seen)) (using rule) in
      above (seen @ next) (rest @ next) in
  let all = above (target :: direct) direct in
  { direct; indirect = List.sort_uniq compare (List.filter (fun name -> name <> target && not (List.mem name direct)) all) }

let callers_json c : Json.t = `Assoc [ "direct", Json.texts c.direct; "indirect", Json.texts c.indirect ]

let distinct what requests =
  let names = List.map fst requests in
  List.iteri (fun i name -> if List.mem name (List.filteri (fun j _ -> j < i) names) then failwith (Printf.sprintf "duplicate %s for %s" what name)) names;
  requests

(* {2 Expected promises} *)

type expected = { subject : string; promise : string; places : int; callers : callers }

(* [Timeline.advance requires valid ensures follows] *)
let parse_expected requests =
  let one request =
    let words = List.filter (( <> ) "") (String.split_on_char ' ' request) in
    match words with
    | name :: clauses when split name <> None ->
      let simple = Str.regexp "^\\([A-Z][a-zA-Z0-9_]*\\.\\)*[a-zA-Z][a-zA-Z0-9_]*$" in
      let predicate word = Str.string_match simple word 0 in
      let rule = match clauses with "requires" :: p :: rest when predicate p -> rest | all -> all in
      let known = List.map Functions.label Functions.results in
      (match rule with
       | [ "check" ] -> ()
       | [ kind; p ] when List.mem kind known && predicate p -> ()
       | _ -> failwith (Printf.sprintf "expected a result rule for %s, for example --expect '%s requires valid ensures follows'" name name));
      name, String.concat " " clauses
    | _ -> failwith "start --expect with a public function name such as Timeline.advance" in
  distinct "expectation" (List.map one requests)

let confirm ~source results requests =
  let one (subject, promise) =
    let unit_name, name = Option.get (split subject) in
    let found = occurrences results unit_name name in
    if found = [] then fail ~file:source ~code:"V305" "expected %s %s, unit was not checked" subject promise;
    let check (_, (u : Functions.unit_), row) =
      let actual = observed row in
      if Vox_translate.Text.dotted actual <> promise then
        fail ?span:(Option.map (fun (r : Functions.row) -> r.span) row) ~file:u.file ~code:"V305" "expected %s %s, found %s" subject promise actual in
    List.iter check found;
    { subject; promise; places = List.length found; callers = callers subject results } in
  List.map one requests

let expected_json e : Json.t =
  `Assoc [ "function", Json.text e.subject; "promise", Json.text e.promise; "occurrences", `Int e.places; "callers", callers_json e.callers ]

(* {2 Approved rules} *)

type review = { subject : string; rule : Review.t; matched : bool; places : int; callers : callers }

(* [Timeline.advance], or [Timeline.advance=] and the digest that somebody approved. *)
let parse_reviews requests =
  let one request =
    let name, digest = match String.index_opt request '=' with
      | Some i -> String.sub request 0 i, Some (Str.string_after request (i + 1))
      | None -> request, None in
    if split name = None then failwith "start --review with a public function name such as Timeline.advance";
    let hex = Str.regexp "^[0-9a-f]+$" in
    (match digest with
     | Some d when not (String.length d = 64 && Str.string_match hex d 0) ->
       failwith (Printf.sprintf "expected --review %s or %s= followed by the full SHA-256" name name)
     | _ -> ());
    name, digest in
  distinct "contract review" (List.map one requests)

let review ~source results requests =
  let one (subject, approved) =
    let unit_name, name = Option.get (split subject) in
    let fail ?span ~file format = fail ?span ~file ~code:"V306" format in
    let found = occurrences results unit_name name in
    if found = [] then fail ~file:source "cannot review %s. Missing checked unit" subject;
    let describe (r, (u : Functions.unit_), row) =
      let actual = observed row in
      match row with
      | Some (row : Functions.row) when row.promise = Some actual ->
        let own = r.entry.checked.report in
        let report = if u.role = Client then own else List.hd (J.to_list (J.member "libraries" own)) in
        u.file, row.span, Review.describe ~file:u.file ~report (unit_name ^ "." ^ name)
      | _ -> fail ?span:(Option.map (fun (r : Functions.row) -> r.span) row) ~file:u.file "cannot review %s. Found %s" subject actual in
    let rules = List.map describe found in
    let _, _, (rule : Review.t) = List.hd rules in
    let check (file, span, (r : Review.t)) =
      let hint = Printf.sprintf "Inspect the predicates with --review %s" subject in
      if approved <> None && approved <> Some r.digest then fail ~span ~file "changed contract for %s. %s" subject hint;
      if r.digest <> rule.digest then fail ~span ~file "inconsistent contracts for %s. %s" subject hint in
    List.iter check rules;
    { subject; rule; matched = approved <> None; places = List.length found; callers = callers subject results } in
  List.map one requests

(* How a check stands against a file of approved rules. [others] are the rules that the check found and the
   file doesn't name: each function, and its source as the file would name it. *)
type approvals = { name : string; rules : Approved.t list; others : (string * string) list }

(* The rules in the text of [approvals], a file of approved rules. [folder] has the sources.

   This holds each rule of the file to the code. With [strict], it also holds the code to the file. Every rule
   that these checks found has to be there, so that the first rule of a function needs an approval as well. And
   the checks of a [whole] project have to cover every file that it names. Otherwise a function can leave for
   a file that the project lists no more, and its rule is held to nothing. *)
let approved ?(strict = false) ~whole ~folder ~approvals text results =
  let units = List.concat_map (fun r -> r.units) results in
  let home = Filename.dirname approvals and name = Filename.basename approvals in
  let real (u : Functions.unit_) = Unix.realpath (Filename.concat folder u.file) in
  let inside file =
    let path = Filename.concat home file in
    List.find_opt (fun u -> Sys.file_exists path && Unix.realpath path = real u) units in
  (* A source as the file names it: by its path from the file's own folder, with [/]. One outside has no name. *)
  let named u =
    let root = Unix.realpath home ^ "/" and place = real u in
    if String.starts_with ~prefix:root place then Some (Str.string_after place (String.length root)) else None in
  (* A rule that [review] can describe: a public function has it, and this check has its proof. *)
  let offered (row : Functions.row) = row.promise = Some (observed (Some row)) in
  let subject (row : Functions.row) = Vox_translate.Text.dotted row.func in
  let digest (u : Functions.unit_) subject = (List.hd (review ~source:u.file results [ u.unit_name ^ "." ^ subject, None ])).rule.digest in
  let now file subject =
    let u = Option.get (inside file) in
    let plain = Vox_translate.Text.undotted subject in
    if List.exists (fun (row : Functions.row) -> row.func = plain && offered row) u.rows then Some (digest u subject) else None in
  let rules =
    Approved.compare_ (Approved.read ~name text) ~now ~checked:(fun file -> inside file <> None)
      ~exists:(fun file -> Sys.file_exists (Filename.concat home file)) in
  let also others = if others = [] then "" else ". Also look at " ^ String.concat ", " (List.map (fun (subject, file) -> subject ^ " in " ^ file) others) in
  let places = List.map (fun (t : Approved.t) -> t.subject, t.file) in
  (match List.filter (fun rule -> not (Approved.held rule)) rules with
   | [] -> ()
   | first :: others ->
     let plain = Vox_translate.Text.undotted first.subject in
     let row = Option.bind (inside first.file) (fun u -> List.find_opt (fun (row : Functions.row) -> row.func = plain) u.rows) in
     fail ?span:(Option.map (fun (r : Functions.row) -> r.span) row) ~file:first.file ~code:"V306" "%s %s in %s%s%s" first.subject
       (if first.standing = Gone then "has no rule any more, but it was approved" else "has another rule than the one approved") name
       (match inside first.file with
        | Some u when first.standing = Changed ->
          Printf.sprintf ". Use --review %s.%s to read it. Its digest is %s" u.unit_name first.subject (digest u first.subject)
        | _ -> "")
       (also (places others)));
  (match List.filter (fun (t : Approved.t) -> strict && whole && t.standing = Not_checked) rules with
   | [] -> ()
   | first :: others ->
     fail ~file:name ~code:"V306" "%s in %s is approved here, but the project doesn't check %s. Add the file to the project, or take the rule out%s"
       first.subject first.file first.file (also (places others)));
  (* The rules of these checks that the file doesn't name, each once. A library can be in several checks. *)
  let unapproved =
    let listed = List.filter_map (fun (t : Approved.t) -> Option.map (fun u -> real u, Vox_translate.Text.undotted t.subject) (inside t.file)) rules in
    let own (u : Functions.unit_) =
      let place = real u in
      List.filter_map (fun (row : Functions.row) -> if offered row && not (List.mem (place, row.func) listed) then Some (place, u, row) else None) u.rows in
    let once kept ((place, _, (row : Functions.row)) as rule) =
      if List.exists (fun (other, _, (r : Functions.row)) -> other = place && r.func = row.func) kept then kept else kept @ [ rule ] in
    List.map (fun (_, u, row) -> u, row) (List.fold_left once [] (List.concat_map own units)) in
  let others = List.map (fun ((u : Functions.unit_), row) -> subject row, Option.value (named u) ~default:u.file) unapproved in
  (match unapproved with
   | (u, row) :: _ when strict ->
     let file = match named u with
       | Some file -> file
       | None -> failwith (Printf.sprintf "%s has to be in a folder that holds %s, which has a rule" name u.file) in
     let entry : Json.t = `Assoc [ "file", Json.text file; "function", Json.text (subject row); "digest", Json.text (digest u (subject row)) ] in
     fail ~span:row.span ~file ~code:"V306" "%s has a rule that %s doesn't have. Read it with --review %s.%s, and if it is the rule that you want, add %s there%s"
       (subject row) name u.unit_name (subject row) (Yojson.Safe.to_string entry) (also (List.tl others))
   | _ -> ());
  { name; rules; others }

let approvals_json a : (string * Json.t) list =
  let other (subject, file) : Json.t = `Assoc [ "file", Json.text file; "function", Json.text subject ] in
  Json.nonempty "approvals" (fun l -> `List (List.map Approved.json l)) a.rules @ Json.nonempty "unapproved" (fun l -> `List (List.map other l)) a.others

let review_json r : Json.t =
  `Assoc
    [ "digest", Json.text r.rule.digest; "contract", r.rule.contract; "occurrences", `Int r.places; "matched", `Bool r.matched;
      "callers", callers_json r.callers ]

(* {1 Counts} *)

type counts = { functions : int; direct : int; generated : int; proofs : int; laws : int }

let count (rows : Functions.row list) =
  let claims = List.concat_map (fun (r : Functions.row) -> r.claims) rows in
  let number test = List.length (List.filter test claims) in
  { functions = List.length rows; direct = List.length (List.filter (fun (r : Functions.row) -> r.claims <> []) rows);
    generated = number (fun c -> c.origin = Generated); proofs = number (fun c -> c.kind = "proof"); laws = number (fun c -> c.kind = "law") }

let counts_json c : Json.t =
  `Assoc [ "functions", `Int c.functions; "direct", `Int c.direct; "generated", `Int c.generated; "proofs", `Int c.proofs; "laws", `Int c.laws ]

let without (rows : Functions.row list) = List.filter_map (fun (r : Functions.row) -> if r.claims = [] then Some r.func else None) rows
let using t = List.map Project.name (Project.closure t.entry.checked.project)

(* Count a function only where its own file is the target. *)
let total results = count (List.concat_map (fun r -> (client r).rows) results)

let summary_json results : Json.t =
  let row r : Json.t =
    let rows = (client r).rows in
    `Assoc
      ([ "file", Json.text (client r).file; "key", Json.text r.entry.key; "reused", `Bool (not r.entry.fresh); "counts", counts_json (count rows);
         "without", Json.texts (without rows) ]
       @ Json.nonempty "selections" (fun l -> `Assoc l) (Facts.selections r.entry.checked.report)
       @ Json.nonempty "using" Json.texts (using r) @ Json.optional "replaySource" Json.text r.entry.replay) in
  `Assoc [ "format", Json.text "vox-check-summary-1"; "targets", `List (List.map row results); "counts", counts_json (total results) ]
