(* The compiled programs as the reader sees them, and the proofs about exactly those. *)
module J = Yojson.Safe.Util
module Scheduler = Vox_translate.Scheduler

type t = {
  scheduler : Yojson.Safe.t;  (* The arithmetic of the scheduler. *)
  parts : (string * Yojson.Safe.t) list;  (* The other functions that the proofs follow step by step. *)
  choices : (Choice.t * Yojson.Safe.t) list;
  policy : Yojson.Safe.t;
  decision : Yojson.Safe.t;
}

(* The identity of a declaration has the name of its unit in it. *)
let rec without_identities : Yojson.Safe.t -> Yojson.Safe.t = function
  | `Assoc fields -> `Assoc (List.filter_map (fun (name, value) -> if name = "uid" then None else Some (name, without_identities value)) fields)
  | `List items -> `List (List.map without_identities items)
  | json -> json

let capture compiler root =
  let capture = Unit.capture compiler root in
  let scheduler = capture Unit.parallel and worker = capture Unit.worker and pool = capture Unit.pool in
  let caller = capture Unit.caller and stream = capture Unit.stream in
  (* Aurox has its own copy of the scheduler. *)
  if Unit.source root Unit.parallel <> Unit.source root Unit.aurox_parallel then failwith "Aurox needs the same scheduler";
  let copy = capture Unit.aurox_parallel in
  let same name original =
    if without_identities (J.member name original) <> without_identities (J.member name copy) then failwith ("Aurox has another " ^ name) in
  List.iter (fun name -> same name scheduler) [ "definitions"; "intBits"; "arrayLimit" ];
  same "worker" worker;
  same "pool" pool;
  let map = capture Unit.scheduler and histogram = capture Unit.histogram and ordered = capture Unit.ordered in
  let first = capture Unit.first and snapshot = capture Unit.snapshot in
  let policy = capture Unit.verified and recall = capture Unit.recall in
  let ranked = capture Unit.ranked and queries = capture Unit.queries in
  let interface unit compiled =
    if Unit.read root unit <> Unit.imported (J.to_string (J.member "unit" compiled)) compiled then failwith ("wrong interface for " ^ unit.source) in
  interface Unit.parallel_interface copy;
  interface Unit.scheduler_interface map;
  interface Unit.snapshot_interface snapshot;
  let uses user = List.iter (fun base -> Unit.same_import base user) in
  uses map [ copy ];
  uses histogram [ map ];
  uses ordered [ copy; map ];
  uses first [ copy; snapshot ];
  uses recall [ policy; ordered ];
  uses ranked [ recall; first ];
  uses queries [ policy; recall; first; snapshot; copy ];
  uses caller [ scheduler ];
  let section name report = List.map (fun part -> part, J.member part (J.member name report)) in
  let parts =
    section "pool" pool [ "dispatcher"; "adapter" ]
    @ section "stream" stream [ "copy"; "source"; "decoder"; "driver" ]
    @ section "scheduler" map [ "ranges"; "fresh"; "pooled" ]
    @ List.map (fun part -> part, J.member part histogram) [ "histogram"; "reuse" ]
    @ [ "selection", J.member "selection" ordered ]
    @ section "recall" recall [ "decision"; "search" ] in
  let choices = [ Choice.first, first; Choice.batch, first; Choice.snapshot, snapshot; Choice.ranked, ranked; Choice.queries, queries ] in
  { scheduler; parts; choices; policy; decision = recall }

(* Everything that would make a proof pointless, because the program is wrong. *)
let problem t =
  let choice (choice, report) () = Choice.problem choice report in
  let arithmetic () = Option.map snd (Run.problem (Run.program t.scheduler)) in
  List.find_map (fun find -> find ())
    ([ arithmetic; (fun () -> Policy.table_problem t.policy); (fun () -> Policy.decision_problem t.decision) ] @ List.map choice t.choices)

(* {1 The proof text} *)

(* The type in proofs/ with a constructor for each step of these functions. *)
let datatypes =
  [ [ "dispatcher"; "adapter" ], ("Pool", "PoolOp"); [ "copy"; "source"; "decoder"; "driver" ], ("Reader", "ReadOp");
    [ "ranges"; "fresh"; "pooled" ], ("Adapters", "ScheduleOp"); [ "histogram"; "reuse" ], ("Histogram", "CountOp");
    [ "selection" ], ("Selection", "SelectOp"); [ "decision"; "search" ], ("Recall", "RecallOp") ]

let render ~file t =
  let run = Run.program t.scheduler in
  let steps (name, part) =
    let _, (fragment, datatype) = List.find (fun (names, _) -> List.mem name names) datatypes in
    "@" ^ String.uppercase_ascii name ^ "@", Scheduler.protocol ~proof:(file fragment) datatype part in
  let slots =
    List.map steps t.parts @ List.concat_map (fun (choice, _) -> Choice.slots choice) t.choices @ Policy.table_slots t.policy
    @ Policy.decision_slots (Policy.decision t.decision) in
  let text = Scheduler.assemble ~file Contract.fragments Vox_translate.Arithmetic.(antt run.chunks, antt run.range) in
  Scheduler.complete (List.fold_left (fun text (slot, value) -> Scheduler.once slot value text) text slots)

let render_lean ~file t =
  let run = Run.program t.scheduler in
  file "Scheduler" ^ file "check.lean" |> Scheduler.once "@COUNT@" (Vox_translate.Arithmetic.lean run.chunks)
  |> Scheduler.once "@RANGE@" (Vox_translate.Arithmetic.lean run.range)

(* A claim, and a change of the program part of the proof that must make this claim fail. *)
let negatives ~file t =
  [ "saved_read", "store free v = full v", "store free v = invalid";
    "betterPair", "chooseReport i x j y (yes _) = some (i,x)", "chooseReport i x j y (yes _) = some (j,y)";
    "boundedReport", "belowLimit n i x (yes _) = some (i,x)", "belowLimit n i x (yes _) = none";
    "pool_code", "waitZero ∷ endBatch", "endBatch ∷ waitZero";
    "reader_code", "flushInline ∷ publishPending", "publishPending ∷ flushInline";
    "scheduler_code", "rangeOf ∷ visitRange", "visitRange ∷ rangeOf";
    "histogram_code", "awaitParts ∷ zeroOutput", "zeroOutput ∷ awaitParts";
    "reuse_code", "forwardPool ∷ runCounter", "runCounter ∷ forwardPool";
    "selection_code", "passHidden ∷ takeVisible", "takeVisible ∷ takeVisible";
    "first_kept", "firstError (some d) (raised e ∷ xs) = firstError (some d) xs", "firstError (some d) (raised e ∷ xs) = firstError (some e) xs";
    "eager_scan", "scanPart zero (value (some x) ∷ xs) = scanPart zero xs", "scanPart zero (value (some x) ∷ xs) = value []";
    "collect_parts", "collectParts next.0 ps next.1", "collectParts (suc k) ps next.1";
    "list_scan", "pushHits k xs (x ∷ acc)", "pushHits k xs acc";
    "recall_code", "searchOnly ∷ revealId", "hideId ∷ revealId" ]
  @ List.concat_map (fun (choice, _) -> Choice.negatives choice (file choice.Choice.fragment)) t.choices
  @ Policy.table_negatives
  @ Policy.decision_negatives (Policy.decision t.decision)

(* The statement and its proof stay as they are, wherever the same text occurs again. *)
let change_first text (claim, from, into) =
  match Str.search_forward (Str.regexp_string from) text 0 with
  | at -> claim, String.sub text 0 at ^ into ^ Str.string_after text (at + String.length from)
  | exception Not_found -> failwith ("nothing to change for " ^ claim)
