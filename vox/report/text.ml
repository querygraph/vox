(* The same as lines of text for a person. *)
open Vox_translate
open Vox_build
open Program

let line = Printf.sprintf
let list = String.concat ", "
let place (s : Issue.span) = line "%d:%d" s.first.line (s.first.column + 1)

(* {1 What a claim depends on} *)

let selections report =
  let open Yojson.Safe.Util in
  let name j = match member "name" j with `String s -> s | _ -> to_string (member "kind" j) in
  let at j = (Decode.span (member "span" j)).first.line in
  let one (unit_name, s) =
    let export e =
      line "  Export %s at interface line %d is %s." (name e) (at e) (if member "included" e = `Bool true then "included" else "outside the proof") in
    let exports = match member "exports" s with `List l -> l | _ -> [] in
    line "%s selects %s. Checked source includes %s." unit_name (list (List.map name (to_list (member "roots" s))))
      (list (List.map to_string (to_list (member "included" s))))
    :: List.map export exports
    @ List.map (fun i -> line "  %s at line %d is outside the proof." (name i) (at i)) (to_list (member "outside" s)) in
  let linked =
    match Runtime.linked report with
    | _ :: _ as units when member "selection" report <> `Null -> [ "Native dependencies of the whole file: " ^ list units ]
    | _ -> [] in
  linked @ List.concat_map one (Facts.selections report)

(* What each function asks of its callers at run time. *)
let schedule report name (f : func) s ~order ~suffix =
  let labels = List.map (fun (label, _) -> "~" ^ label) (supplied s) in
  let checks =
    if labels = [] then []
    else [ line "%s checks %s%s and rejects nonpositive values." name (String.concat " then " (if order then List.rev labels else labels)) suffix ] in
  let pool (a : Facts.argument) =
    line "%s requires %s on its owning coordinator inside with_pool with no other active batch." name a.argument_name in
  checks @ List.map pool (Option.to_list (Facts.pool report f s))

let callers report (contents : Proof.contents) =
  let call (c : Facts.call) =
    match Program.schedule c.func with
    | None -> []
    | Some s ->
      let ranges = match c.work.operation with Fill _ -> true | _ -> false in
      schedule report c.func.name c.func s ~order:ranges ~suffix:"" in
  let entry (name, (e : Facts.entry)) =
    match e.schedule with None -> [] | Some (f, s) -> schedule report name f s ~order:false ~suffix:" after input acceptance" in
  List.concat_map call (Facts.calls report contents) @ List.concat_map entry (Facts.entries contents)

let conditions declarations =
  let callback (name, positions) = List.map (fun i -> line "%s assumes argument %d is %s." name i (list Facts.pure)) positions in
  let site (f : func) s = line "%s calls %s at %s under %s." f.name s.callee (place s.site) s.needs in
  List.concat_map callback (Facts.callbacks declarations) @ List.concat_map (fun f -> List.map (site f) f.sites) (functions declarations)

let contract (f : func) =
  let clause (kind, r) =
    let types = match r.types with None -> "" | Some ts -> " [" ^ list (List.map Interface.display ts) ^ "]" in
    line "%s %s%s" (Functions.label kind) r.predicate types in
  let { rules; _ } = stated f in
  if rules = [] || f.inside <> None then None else Some (String.concat " " (f.name :: List.map clause rules))

let dependencies (r : Result.t) =
  let { Checked.report; proof; _ } = r.entry.checked in
  let contents = proof.contents in
  let assertion (name, spans) = List.map (fun s -> line "%s asserts a condition at %s." name (place s)) spans in
  let provider declarations =
    let name = Project.unit_name (List.hd (Project.closure r.entry.checked.project)) in
    List.map (( ^ ) (name ^ ".")) (conditions declarations @ List.filter_map contract (functions declarations)) in
  selections report @ callers report contents @ conditions contents.client
  @ (if contents.hypotheses = [] then Option.fold ~none:[] ~some:provider contents.provider else [])
  @ List.concat_map assertion (Facts.checks contents)
  @ List.filter_map contract (functions contents.client)

let wraps (r : Result.t) =
  let file = Entry.name r.entry in
  List.map (fun (_, span) -> line "%s:%s uses explicit modular arithmetic." file (place span)) (Facts.wraps r.entry.checked.proof.contents)

(* {1 Loops} *)

let guarantee (c : Facts.call) =
  let named kind = Option.map (fun r -> r.predicate) (rule kind c.func) in
  let every = "every position satisfies" in
  match c.work.operation with
  | Search s ->
    let criterion = Option.value (named (Search.criterion s)) ~default:"the callback" in
    if Search.decides s then
      line "Proved that the answer is true exactly when %s %s." (if Search.stops_at s then "some position satisfies" else every) criterion
    else
      line "Proved %s satisfying %s or None when every test fails."
        (if s = First_item then "the value at the first position" else "the first position") criterion
  | Fold _ ->
    let or_bounds kind = Option.value (named kind) ~default:"integer bounds" in
    let step = match named Step with Some step -> line ", %s at every step" step | None -> "" in
    line "Proved %s at every prefix%s and %s on return." (or_bounds Invariant) step (or_bounds Ensures)
  | Tabulate | Fill _ | Parallel _ ->
    let result =
      match named Same_as, named Ensures_each with
      | Some same, _ -> "same length and values as " ^ same
      | None, Some each -> every ^ " " ^ each
      | None, None ->
        if c.func.check <> None then "every result is true"
        else if c.failures <> [] then "values or least-index failure" else "ordered values" in
    (match c.work.operation with
     | Fill { ranges = Some _; _ } -> line "Proved one writer per slot and %s after all workers finish." result
     | Fill _ -> line "Proved every slot is written in order and %s." result
     | _ -> line "Proved %s." result)

let loop (c : Facts.call) =
  let settings =
    match Program.schedule c.func with
    | None -> ""
    | Some s when supplied s <> [] ->
      let value (name, setting) = match setting with Given _ -> line "~%s from the caller" name | Fixed n -> line "~%s:%s" name (Z.to_string n) in
      " with " ^ list (List.map value [ "jobs", s.jobs; "grain", s.grain ])
    | Some { jobs = Fixed jobs; grain = Fixed grain; _ } ->
      line " with %s requested domains, grain %s" (Z.to_string jobs) (Z.to_string grain)
    | Some _ -> assert false in
  let name = c.func.name in
  let how =
    match c.work.operation with
    | Fill { ranges = None; _ } -> line "%s fills a private array" name
    | Fold { counter = true; _ } -> line "%s uses a private counter in a for loop" name
    | _ -> line "%s uses %s%s" name c.name settings in
  how ^ ". " ^ guarantee c

let loops ~detail (r : Result.t) =
  let { Checked.report; proof; _ } = r.entry.checked in
  let calls = Facts.calls report proof.contents in
  let one (lines, seen) kind =
    match List.filter (fun c -> Facts.group c = kind) calls with
    | [] -> lines, seen
    | calls ->
      let assumed = List.filter (fun a -> not (List.mem a seen)) (Facts.assumptions kind calls) in
      lines @ (if detail then List.map loop calls else []) @ List.map (( ^ ) "Assumes ") assumed, seen @ assumed in
  fst (List.fold_left one ([], []) [ Facts.Traversals; Folds; Searches; Workers ])

(* {1 Claims} *)

let plural n = if n = 1 then "claim" else "claims"

let claim (c : Functions.claim) =
  let label = List.assoc c.kind Functions.labels in
  match c.origin, c.route, c.kind with
  | Author { file; span }, _, _ -> line "%s %s in %s:%d" label (Functions.last_part c.claim) file span.first.line
  | Generated, Some (validator, worker), _ -> line "%s by Vox using %s then %s" label validator worker
  | Generated, None, "lifted" -> line "%s from %s" label (Option.get c.using)
  | Generated, None, "linked" -> label
  | Generated, None, _ -> label ^ " by Vox"

let result (r : Result.t) =
  let contents = r.entry.checked.proof.contents in
  let scheduler = List.length contents.scheduler in
  let count = List.length r.entry.checked.proof.targets - scheduler in
  let extra = if scheduler > 0 then line " and %d scheduler claims" scheduler else "" in
  let head =
    if count = 0 && scheduler = 0 then
      line "%s has no claims of its own. %s" (Entry.name r.entry)
        (if r.entry.fresh then "Both AnTT kernels checked its definitions."
         else "Reused local evidence that both AnTT kernels checked its definitions.")
    else if r.entry.fresh then line "Both AnTT kernels checked %d %s%s without axioms." count (plural count) extra
    else line "Reused local evidence for %d %s%s checked by both AnTT kernels without axioms." count (plural count) extra in
  let shared = if r.entry.replay = None then [] else [ "The generated proof is unchanged, so this build shares an earlier kernel run." ] in
  let unit_ (u : Functions.unit_) =
    let row (f : Functions.row) =
      if f.outside || f.lifted then None
      else
        let claims = if f.claims = [] then "no direct claim" else list (List.map claim f.claims) in
        Some (line "  %4d  %s%s  %s" f.span.first.line f.func (if f.public then "" else " (private)") claims) in
    u.file :: List.filter_map row u.rows in
  let assumed = List.sort_uniq compare (List.concat_map snd (Facts.assumes contents)) in
  (* The author only sees the rules of a loop or an inner function as part of its safety. *)
  let kinds = List.concat_map (fun (u : Functions.unit_) -> List.concat_map (fun (f : Functions.row) ->
    List.map (fun (c : Functions.claim) -> if f.lifted then "safe" else c.kind) f.claims) u.rows) r.units in
  let scope =
    if Facts.checks contents <> [] then [ "Claims cover assertions on each path they reach under the stated conditions." ]
    else if kinds <> [] && List.for_all (( = ) "safe") kinds then
      [ "Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right]." ]
    else [] in
  (head :: shared) @ List.concat_map unit_ r.units
  @ (if assumed = [] then [] else [ line "Relies on the rules of %s. Each library has its own proof." (list assumed) ])
  @ (if contents.hypotheses = [] then [] else [ "The linked proof uses " ^ list contents.hypotheses ])
  @ scope

let full r =
  result r @ wraps r @ dependencies r @ loops ~detail:false r @ [ "Proof directory " ^ r.entry.directory ]

(* The exact statements, as the kernels print them. *)
let statements (r : Result.t) =
  let { Checked.proof; statements; report; _ } = r.entry.checked in
  let contents = proof.contents in
  let count = List.length proof.targets in
  let own (name, _) =
    if List.mem name contents.scheduler then []
    else List.map (fun (g : Vox_translate.Draft.t) -> g.statement) (Option.to_list (List.assoc_opt name contents.written)) @ [ name ^ " " ^ List.assoc name statements ] in
  let scheduler =
    if contents.scheduler = [] then []
    else [ "Scheduler statements match the reviewed contract. See result.json for all types.";
           "Link before the client " ^ String.concat " " (Runtime.linked report) ] in
  let head =
    if r.entry.fresh then line "AnTT kernels new and proved checked %d %s without axioms." count (plural count)
    else line "Reused local evidence for %d %s checked by AnTT kernels new and proved without axioms." count (plural count) in
  (head :: wraps r)
  @ dependencies r @ loops ~detail:true r @ scheduler @ List.concat_map own proof.targets @ [ "Proof directory " ^ r.entry.directory ]

let summary results =
  let one (r : Result.t) =
    let rows = (Result.client r).rows in
    let n = Result.count rows in
    let status = if not r.entry.fresh then "reused" else if r.entry.replay <> None then "recompiled, same proof" else "built" in
    let using = match Result.using r with [] -> "" | l -> " using " ^ list l in
    let indent = List.map (( ^ ) "             ") in
    line "  %3d / %-3d  %s%s (%s)" n.direct n.functions (Result.client r).file using status
    :: indent (selections r.entry.checked.report)
    @ indent (match Result.without rows with [] -> [] | l -> [ "No direct claim for " ^ list l ]) in
  let n = Result.total results in
  ("Target functions with a direct claim" :: List.concat_map one results)
  @ [ line "%d of %d target functions have a direct claim." n.direct n.functions;
      line "Generated claims %d, hand proofs %d, author's laws %d." n.generated n.proofs n.laws;
      "Counts exclude scheduler claims and provider copies.";
      "Omit --summary for the claims, assumptions and proof locations." ]

let expected (e : Result.expected) = line "Confirmed %s %s" e.subject e.promise

let review (r : Result.review) =
  let open Yojson.Safe.Util in
  let names field = List.sort compare (keys (member field r.rule.contract)) in
  let some prefix l = if l = [] then [] else [ prefix ^ list l ] in
  [ line "%s %s" r.subject (to_string (member "promise" r.rule.contract)) ]
  @ some "  Includes " (names "definitions") @ some "  Types " (names "types")
  @ some "  Callers that rely on it " r.callers.direct @ some "  Callers above those " r.callers.indirect
  @ [ line "  %s --review %s=%s" (if r.matched then "Matched" else "To require this contract, add") r.subject r.rule.digest ]

(* What was compared, and by name what wasn't: the approved rules of sources outside the check, and the rules of
   the check that the file doesn't have. *)
let approved (a : Result.approvals) =
  let standing s = List.filter_map (fun (t : Approved.t) -> if t.standing = s then Some (t.subject, t.file) else None) a.rules in
  let some rules text = if rules = [] then [] else [ line text (List.length rules) ] in
  let each = List.map (fun (subject, file) -> line "  %s in %s" subject file) in
  let outside = standing Not_checked in
  some (standing Approved) "Approved rules that still hold %d"
  @ some outside "Approved rules of files outside this check %d" @ each outside
  @ match a.others with
    | [] -> [ "This check has no rule without an approval." ]
    | others -> line "Rules that %s doesn't have %d" a.name (List.length others) :: each others
