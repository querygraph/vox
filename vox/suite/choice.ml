(* Places where a program may put one of two things, inside a shape that is otherwise fixed. The
   reader says which one it found, and the proof gets the term for exactly that. Nothing that the
   reader prints becomes proof text in any other way. *)
module J = Yojson.Safe.Util

type option_ = { name : string; term : string }

type role = {
  role : string;
  reviewed : option_;
  wrong : option_;
  edit : string * string;  (* It turns the first into the second. *)
  why : string;  (* What goes wrong then. *)
}

type t = {
  fragment : string;  (* The file of proofs/ that has the places. *)
  unit : Unit.t;
  code : string;
  shape : string list;  (* Every step of the function, in order. A role stands for its own step. *)
  events : Yojson.Safe.t -> Yojson.Safe.t list;
  roles : role list;
}

let op event = J.to_string (J.member "op" event)
let events json = J.to_list (J.member "events" json)
let steps name report = events (J.member name report)

(* {1 The vocabularies} *)

let quota = { name = "sameQuota"; term = "suc k" }, { name = "spendOne"; term = "k" }
let order = { name = "restoreOrder"; term = "reverse rev" }, { name = "reverseOrder"; term = "rev" }
let flip (a, b) = b, a
let role role (reviewed, wrong) edit why = { role; reviewed; wrong; edit; why }

let first =
  { fragment = "First"; unit = Unit.first; code = "V105";
    shape = [ "nonnegative"; "whenFull"; "full"; "whenEmpty"; "empty"; "choose"; "onMiss"; "miss"; "onHit"; "hit"; "keep"; "beginRows" ];
    events = (fun report -> steps "first" report);
    roles =
      [ role "full" order ("0 then List.rev rev", "0 then rev") "With limit 2, two hits 1 and 2 come out as [2; 1].";
        role "empty" order ("[] -> List.rev rev", "[] -> rev") "With limit 3, two hits 1 and 2 come out as [2; 1].";
        role "miss" quota ("None -> scan left rev tail", "None -> scan (left - 1) rev tail") "With limit 1, a miss hides the hit after it.";
        role "hit" (flip quota) ("Some hit -> scan (left - 1)", "Some hit -> scan left") "With limit 1, two hits both come out.";
        role "keep" ({ name = "keepHit"; term = "x ∷ rev" }, { name = "loseHit"; term = "rev" }) ("(hit :: rev)", "rev")
          "With limit 1, a single hit is lost." ] }

let batch =
  { fragment = "Batch"; unit = Unit.first; code = "V108";
    shape = [ "readView"; "init"; "lookup"; "index"; "search"; "limit" ];
    events = (fun report -> steps "batch" report);
    roles =
      [ role "index" ({ name = "requestIndex"; term = "i" }, { name = "firstIndex"; term = "zero" }) ("Iarray.get requests i", "Iarray.get requests 0")
          "Repeating request 0 loses later answers. For limits [0; 1] on one hit, slot 1 is empty.";
        role "limit" ({ name = "requestLimit"; term = "k" }, { name = "noResults"; term = "zero" })
          ("select ~limit decide rows)", "select ~limit:0 decide rows)")
          "Replacing the requested limit by zero drops a hit even for a one-row search." ] }

(* The only step of a function that has to be simple. *)
let only name expected report =
  if List.map op (steps name report) <> expected then failwith (Printf.sprintf "expected %s in %s" (String.concat ", " expected) name)

let snapshot =
  { fragment = "Snapshot"; unit = Unit.snapshot; code = "V107"; shape = [ "compareAndSet"; "expected"; "fresh" ];
    events =
      (fun report ->
         let report = J.member "snapshot" report in
         if List.sort compare (J.keys report) <> [ "acquire"; "create"; "publish"; "read" ] then failwith "unexpected operations of Snapshot";
         only "create" [ "newStore" ] report;
         only "read" [ "load" ] report;
         only "acquire" [ "load" ] report;
         steps "publish" report);
    roles =
      [ role "expected" ({ name = "callerView"; term = "seen" }, { name = "reloadHead"; term = "issuedView n" })
          ("store seen (Atomic.make value)", "store (Atomic.get store) (Atomic.make value)")
          "Reloading the head can overwrite a newer revision with a stale writer's result.";
        role "fresh" ({ name = "newView"; term = "appendView s x" }, { name = "reuseView"; term = "s" })
          ("store seen (Atomic.make value)", "store seen seen")
          "Publishing the same view loses the new value and keeps stale writers valid." ] }

let payload = { name = "skipPayload"; term = "skipPayload" }, { name = "readPayload"; term = "readPayload" }

let ranked =
  { fragment = "Ranked"; unit = Unit.ranked; code = "V106"; shape = [ "matchRow"; "miss"; "checkPolicy"; "denied"; "granted" ];
    events = (fun report -> let report = J.member "ranked" report in only "search" [ "selectRanked" ] report; steps "choose" report);
    roles =
      (* The first two branches have the same text, so each edit also names what follows it. *)
      [ role "miss" payload ("None -> None\n  | Some facts", "None -> Some (reveal row)\n  | Some facts") "It reads a payload when the query did not match.";
        role "denied" payload ("None -> None\n      | Some _", "None -> Some (reveal row)\n      | Some _")
          "It reads a payload when Recall.decide refused this row.";
        role "granted" (flip payload) ("Some _ -> Some (reveal row)", "Some _ -> None") "It drops the payload when Recall.decide permitted this row." ] }

let queries =
  { fragment = "Queries"; unit = Unit.queries; code = "V109"; shape = [ "shared"; "timed"; "clock"; "decide"; "ceiling" ];
    events = (fun report -> let report = J.member "queries" report in only "search" [ "prepare"; "batch" ] report; steps "decide" report);
    roles =
      [ role "clock" ({ name = "ownClock"; term = "i" }, { name = "firstClock"; term = "zero" }) ("Iarray.get rows i", "Iarray.get rows 0")
          "A record can expire after request 0. Reusing its facts can give request 1 an expired ID.";
        role "ceiling" ({ name = "ownCeiling"; term = "c" }, { name = "forceSecret"; term = "tsSecret" })
          ("Recall.decide ceiling row", "Recall.decide Verified.Secret row")
          "A public request can receive a secret ID when its clearance is replaced by Secret." ] }

let all = [ first; batch; snapshot; ranked; queries ]

(* {1 What the reader found} *)

(* The step that fills each role, once everything else has the expected shape. *)
let sites t report =
  let events = t.events report in
  if List.compare_lengths events t.shape <> 0 then failwith ("unexpected steps in " ^ t.unit.source);
  let step expected event =
    match List.find_opt (fun r -> r.role = expected) t.roles with
    | Some role when List.mem (op event) [ role.reviewed.name; role.wrong.name ] -> Some (role, event)
    | None when op event = expected -> None
    | _ -> failwith (Printf.sprintf "%s: expected %s and found %s" t.unit.source expected (op event)) in
  List.filter_map Fun.id (List.map2 step t.shape events)

let found t report = List.map (fun (role, event) -> role.role, op event) (sites t report)

let problem t report =
  let wrong (role, event) =
    if op event = role.reviewed.name then None
    else Some (Problem.at ~file:t.unit.source ~code:t.code (Problem.place event) "%s" role.why) in
  List.find_map wrong (sites t report)

(* {1 The proof text} *)

let slot t role = Printf.sprintf "@%s_%s@" (String.uppercase_ascii t.fragment) (String.uppercase_ascii role.role)

(* This is only for a program without a problem, so each role has what was reviewed. *)
let slots t = List.map (fun role -> slot t role, role.reviewed.term) t.roles

(* The same line of the proof with the wrong term, and the claim that must then fail. *)
let negatives t text =
  let lines = String.split_on_char '\n' text in
  let line role = List.find (Vox_translate.Text.contains (slot t role)) lines in
  let fill terms line = List.fold_left (fun line (slot, term) -> Str.global_substitute (Str.regexp_string slot) (fun _ -> term) line) line terms in
  let one role =
    let line = line role in
    (* The other roles may be on the same line. *)
    let changed = List.map (fun (s, term) -> s, if s = slot t role then role.wrong.term else term) (slots t) in
    String.lowercase_ascii t.fragment ^ "_" ^ role.role, fill (slots t) line, fill changed line in
  List.map one t.roles

(* {1 Edits that type check} *)

(* The reader must follow the edit, and the program must then have a problem. *)
let follow compiler root t role =
  let report = Unit.(retype compiler root t.unit (edited root t.unit [ role.edit ])) in
  let expected = List.map (fun r -> r.role, if r == role then r.wrong.name else r.reviewed.name) in
  let in_order = List.filter_map (fun step -> List.find_opt (fun r -> r.role = step) t.roles) t.shape in
  if found t report <> expected in_order then failwith (Printf.sprintf "%s: the edit of %s changed something else" t.unit.source role.role);
  match problem t report with
  | Some (p : Vox_translate.Issue.t) when p.code = t.code -> ()
  | _ -> failwith (Printf.sprintf "%s: no problem after the edit of %s" t.unit.source role.role)
