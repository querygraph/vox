(* Edits that the reader has to refuse, by the part of the program that they change. Each one is a
   mistake that a proof about the original program must not cover, and the reader has to give the
   reason that is written beside it. *)

type t = { name : string; changes : (string * string) list; reason : string }

let edit name reason ~from ~into = { name; changes = [ from, into ]; reason }

(* The worker that fills the slots of Parallel.init *)
let slots =
  [
    edit "duplicate" "(store)"
      ~from:"(!values).(i) <- value"
      ~into:"((!values).(i) <- value; (!values).(i) <- value)";
    edit "deferred" "(fill)"
      ~from:{|match f i with
            | value ->
                if Array.length !values = 0 then
                  values := Mutex.protect lock (fun () ->
                    if Array.length !slots = 0 then slots := Array.make n value;
                    !slots);
                (!values).(i) <- value
            | exception ex -> record problem i ex|}
      ~into:"ignore (lazy (f i))";
    edit "rerun" "(store)" ~from:"(!values).(i) <- value" ~into:"(!values).(i) <- f i";
    edit "neighbor" "(store)" ~from:"(!values).(i) <- value" ~into:"(!values).(start) <- value";
    edit "premature" "(remember)" ~from:"record problem i ex" ~into:"raise ex";
    edit "replaced" "(remember)" ~from:"record problem i ex" ~into:"record problem i (Failure \"lost\")";
    edit "wrongIndex" "(remember)" ~from:"record problem i ex" ~into:"record problem start ex";
    edit "lostError" "(report)" ~from:"record first i ex" ~into:"record problem i ex";
    edit "wrongError" "(propagate)" ~from:"if i < n then raise ex" ~into:"if i < n then failwith \"lost\"";
    edit "unlocked" "(report)" ~from:"Mutex.protect lock (fun () -> record first i ex)" ~into:"record first i ex";
    edit "otherLock" "(acquire)"
      ~from:{|Mutex.protect lock (fun () ->
                    if Array.length !slots = 0 then slots := Array.make n value;
                    !slots)|}
      ~into:{|Mutex.protect (Mutex.create ()) (fun () ->
                    if Array.length !slots = 0 then slots := Array.make n value;
                    !slots)|};
    edit "ownTable" "(acquire)"
      ~from:{|Mutex.protect lock (fun () ->
                    if Array.length !slots = 0 then slots := Array.make n value;
                    !slots)|}
      ~into:{|Mutex.protect lock (fun () ->
                    if Array.length !slots = 0 then slots := Array.make n value;
                    Array.copy !slots)|};
    edit "shortTable" "(allocate)" ~from:"Array.make n value" ~into:"Array.make i value";
    edit "reset" "(acquire)" ~from:"Array.length !slots = 0" ~into:"Array.length !slots >= 0";
    edit "wrongSeed" "(allocate)" ~from:"Array.make n value" ~into:"Array.make n (f i)";
    edit "sentinel" "(sentinel)" ~from:"let clear = n," ~into:"let clear = 0,";
    edit "earlyReport" "(propagate)" ~from:"if i < n then raise ex" ~into:"if i <= n then raise ex";
    edit "omitLock" "(acquire)"
      ~from:{|Mutex.protect lock (fun () ->
                    if Array.length !slots = 0 then slots := Array.make n value;
                    !slots)|}
      ~into:"!slots";
    edit "ignored" "(remember)" ~from:"record problem i ex" ~into:"record first i ex";
    edit "copied" "(store)" ~from:"(!values).(i) <- value" ~into:"(Array.copy !values).(i) <- value";
    edit "maximum" "(minimum)" ~from:"i < fst !best" ~into:"i > fst !best";
    edit "unconditional" "(report)" ~from:"if i < n then Mutex.protect" ~into:"if i <= n then Mutex.protect";
    edit "errorLeak" "(dispatch)"
      ~from:"(* Callbacks use libraries"
      ~into:"at_exit (fun () -> ignore first); (* Callbacks use libraries";
    edit "missing" "(inclusiveStop)" ~from:"for i = start to stop - 1 do" ~into:"for i = start to stop - 2 do";
    edit "leak" "(dispatch)"
      ~from:"(* Callbacks use libraries"
      ~into:"at_exit (fun () -> ignore slots); (* Callbacks use libraries";
    edit "increment" "(claim)" ~from:"Atomic.fetch_and_add cursor 1" ~into:"Atomic.fetch_and_add cursor 2";
    edit "range" "(range)" ~from:"range ~grain n k in" ~into:"range ~grain n (k + 1) in";
    edit "early" "(join)"
      ~from:{|List.iter Domain.join workers);
    let i,ex|}
      ~into:{|ignore workers);
    let i,ex|};
    edit "escape" "(dispatch)" ~from:"(* Callbacks use libraries" ~into:"at_exit work; (* Callbacks use libraries";
    edit "skipCopy" "(gather)" ~from:"Iarray.of_array !slots" ~into:"Iarray.of_array [||]";
  ]

(* A caller in the probe *)
let client =
  [
    { name = "effect"; reason = "expected pure index callback";
      changes = [ "let indices ~jobs", {|let shared = ref 0
let indices ~jobs|};
                  "(fun i -> i)", "(fun i -> incr shared; i)" ] };
    edit "unproved" "unproved custom dispatcher"
      ~from:"Parallel.init ~pool ~jobs"
      ~into:"Parallel.init ~pool:(fun _ _ -> ()) ~jobs";
  ]

(* The dispatcher and the pool *)
let pool =
  [
    edit "wrongLock" "acquireLock" ~from:"Mutex.lock lock;" ~into:"Mutex.lock (Mutex.create ());";
    edit "uncleared" "takeTask" ~from:"task := None;" ~into:"task := Some run;";
    edit "lostWake" "notifyDone" ~from:"Condition.signal finished;" ~into:"Condition.signal ready;";
    edit "droppedTask" "sendTask" ~from:"task := Some run;" ~into:"task := None;";
    edit "postShort" "postPrefix" ~from:"extra - 1 do" ~into:"extra - 2 do";
    edit "earlyReturn" "waitZero" ~from:"while !remaining > 0 do" ~into:"while !remaining > 1 do";
    edit "reentrant" "guardOwner" ~from:"|| !busy ||" ~into:"|| false ||";
    edit "leakedError" "clearFailure" ~from:"failure := None;" ~into:"failure := worker_error;";
    edit "skippedJoin" "joinAll" ~from:"Domain.join worker) workers" ~into:"ignore worker) workers";
    edit "skippedMain" "sameWork" ~from:"dispatch n ~main:work work" ~into:"dispatch n ~main:ignore work";
  ]

(* The reader of records *)
let reader =
  [
    edit "copy" "copySlice" ~from:"Bytes.blit_string s pos data n len" ~into:"Bytes.blit_string s 0 data n len";
    edit "midline" "seekBoundary" ~from:"Some i -> i+1" ~into:"Some i -> i";
    edit "stalled" "advanceSource" ~from:"pos := stop" ~into:"pos := start";
    edit "short" "fillSlice" ~from:"s start (stop-start)" ~into:"s start (stop-start-1)";
    edit "decoder" "decodeNext" ~from:"Record.next buf ~scratch start" ~into:"Record.next buf ~scratch 0";
    edit "line" "numberLine" ~from:"incr line;" ~into:"decr line;";
    edit "uncleared" "clearRecords" ~from:"Dynarray.clear records" ~into:"ignore records";
    edit "lost" "clearPending" ~from:"pending := [: :]" ~into:"pending := !pending";
    edit "workFirst" "flushPrior" ~from:"flush (); work ()" ~into:"work (); flush ()";
    edit "aliased" "decodeOwned" ~from:"Lazy.force active.(k)" ~into:"Lazy.force active.(0)";
    edit "early" "flushInline"
      ~from:{|flush ();
        pending := records|}
      ~into:"pending := records; flush ()";
    edit "noSwap" "swapBanks" ~from:"loop spare active" ~into:"loop active spare";
    edit "oneBank" "distinctBanks" ~from:"loop (batch ()) (batch ())" ~into:"let a = batch () in loop a a";
    edit "forgotTail" "drainLast" ~from:"then flush () else" ~into:"then () else";
  ]

(* Ordered.filter_map *)
let ordered =
  [
    edit "limit" "checkLimit" ~from:"limit < 0" ~into:"limit < -1";
    edit "premature" "rowCount" ~from:"Iarray.length rows" ~into:"min limit (Iarray.length rows)";
    edit "pool" "decideRows" ~from:"Parallel.init ?pool" ~into:"Parallel.init";
    edit "duplicate" "decideAt" ~from:"Iarray.get rows i" ~into:"Iarray.get rows 0";
    edit "oneTooMany" "checkBudget" ~from:"left = 0" ~into:"left < 0";
    edit "skipLast" "checkBudget" ~from:"k = Iarray.length parts" ~into:"k + 1 = Iarray.length parts";
    edit "order" "finishIds" ~from:"List.rev rev" ~into:"rev";
    edit "reverseParts" "readPart" ~from:"Iarray.get parts k" ~into:"Iarray.get parts (Iarray.length parts - 1 - k)";
    edit "shortPart" "checkPart" ~from:"i = length part" ~into:"i + 1 = length part";
    edit "resetBudget" "nextPart" ~from:"(k + 1) 0 left" ~into:"(k + 1) 0 limit";
    edit "read" "readDecision" ~from:"get part i" ~into:"get part 0";
    edit "chargeHidden" "passHidden" ~from:"1) left rev" ~into:"1) (left - 1) rev";
    edit "freeVisible" "takeVisible" ~from:"(left - 1)" ~into:"left";
    edit "stuck" "takeVisible" ~from:"1) (left - 1)" ~into:"0) (left - 1)";
    edit "drop" "takeVisible" ~from:"(x :: rev)" ~into:"rev";
    edit "start" "beginCollect" ~from:"collect 0 0 limit" ~into:"collect 1 0 limit";
    edit "invalidGrain" "singleDomain" ~from:"grain > 0" ~into:"grain >= 0";
    edit "ignoreCapacity" "singleDomain" ~from:"min jobs Parallel.capacity" ~into:"jobs";
    edit "invalidJobs" "singleDomain" ~from:"Parallel.capacity = 1" ~into:"Parallel.capacity <= 1";
    edit "skipFirst" "fillList" ~from:"visit 0 n" ~into:"visit 1 n";
    edit "wrongBudget" "fillList" ~from:"visit 0 n limit" ~into:"visit 0 n n";
    edit "otherList" "fillList" ~from:"visit 0 n limit rev" ~into:"visit 0 n limit (ref [])";
    edit "onlyLast" "pushHit" ~from:"Option.get hit :: !acc" ~into:"[Option.get hit]";
    edit "backwards" "returnList" ~from:"List.rev !rev" ~into:"!rev";
    edit "allFlat" "onePerSlot" ~from:"grain = 1" ~into:"grain >= 1";
    edit "doubleFlat" "readFlat" ~from:"[: flat :]" ~into:"[: flat; flat :]";
    edit "tooShort" "localBound" ~from:"min limit (hi - lo)" ~into:"min limit (hi - lo - 1)";
    edit "oversize" "emptyPart" ~from:"Array.make size" ~into:"Array.make limit";
    edit "dropTail" "visitPart" ~from:"to hi - 1" ~into:"to hi - 2";
    edit "cutoff" "tryRow" ~from:"try decide i" ~into:"try if !kept = size then None else decide i";
    edit "lastFailure" "keepFirst" ~from:"Option.is_none !failure" ~into:"true";
    edit "overrun" "hasRoom" ~from:"!kept < size" ~into:"!kept <= size";
    edit "admitMiss" "hasRoom" ~from:"Option.is_some hit" ~into:"Option.is_none hit";
    edit "overwrite" "keepHit" ~from:"keep dest !kept hit" ~into:"keep dest 0 hit";
    edit "stalled" "advanceWrite" ~from:"incr kept" ~into:"decr kept";
    edit "swallow" "raiseFirst" ~from:"raise ex in" ~into:"ignore ex in";
    edit "otherPart" "fillPart" ~from:"visit lo hi size part" ~into:"visit 0 hi size part";
    edit "lostPart" "fillPart" ~from:"part Array.set" ~into:"(Array.copy part) Array.set";
    edit "wrongSetter" "fillPart" ~from:"part Array.set" ~into:"part (fun a _ hit -> a.(0) <- hit)";
    edit "freshOnly" "decideParts" ~from:"Scheduler.map ?pool" ~into:"Scheduler.map";
    edit "wrongGetter" "readPartsArray"
      ~from:"gather Array.length Array.get"
      ~into:"gather Array.length (fun a _ -> a.(0))";
  ]

(* Scheduler.map *)
let scheduler =
  [
    edit "grain" "mapIndices" ~from:"~grain:1 count" ~into:"~grain:2 count";
    edit "range" "rangeOf" ~from:"~grain length k" ~into:"~grain length 0";
    edit "swap" "visitRange" ~from:"f lo hi)" ~into:"f hi lo)";
    edit "pool" "usePool" ~from:"map ~pool ~jobs" ~into:"map ~jobs";
    edit "skip" "useFresh" ~from:"f = map ~jobs ~grain length f" ~into:"f = [::]";
  ]

(* The histogram and its reuse of a pool *)
let histogram =
  [
    edit "private" "zeroPrivate" ~from:"let bins = Array.make 256 0" ~into:"let bins = Array.make 255 0";
    edit "negative" "checkRange" ~from:"lo < 0" ~into:"lo < -1";
    edit "far" "checkRange" ~from:"hi > String.length input" ~into:"hi > max_int";
    edit "empty" "visitTail" ~from:"to hi - 1" ~into:"to hi";
    edit "leak" "handOff" ~from:"      bins in" ~into:"      at_exit (fun () -> ignore bins); bins in";
    edit "bound" "groupCount" ~from:"(hi - lo) / 4" ~into:"(hi - lo) / 3";
    edit "distance" "groupCount" ~from:"(hi - lo) / 4" ~into:"hi / 4";
    edit "duplicate" "visitFour" ~from:"byte (i + 2)" ~into:"byte (i + 1)";
    edit "overread" "visitFour" ~from:"byte (i + 3)" ~into:"byte (i + 4)";
    edit "skipGroup" "visitFour" ~from:"4 * j" ~into:"5 * j";
    edit "tail" "visitTail" ~from:"lo + 4 * groups" ~into:"lo + 3 * groups";
    edit "stuck" "visitTail" ~from:"(byte i) done" ~into:"(byte lo) done";
    edit "start" "visitFour" ~from:"j = 0 to groups" ~into:"j = 1 to groups";
    edit "extra" "visitFour" ~from:"to groups - 1" ~into:"to groups";
    edit "wrongKey" "visitFour" ~from:"add c; add d" ~into:"add c; add c";
    edit "index" "readByte" ~from:"unsafe_get input i" ~into:"unsafe_get input lo";
    edit "key" "incBin" ~from:"unsafe_set bins key" ~into:"unsafe_set bins 0";
    edit "read" "incBin" ~from:"unsafe_get bins key" ~into:"unsafe_get bins 256";
    edit "double" "incBin" ~from:"key + 1)" ~into:"key + 2)";
    edit "length" "awaitParts" ~from:"(String.length input) partial" ~into:"(String.length input - 1) partial";
    edit "alias" "zeroOutput" ~from:"let result = Array.make 256 0" ~into:"let result = Iarray.get parts 0";
    edit "last" "eachKey" ~from:"to 255" ~into:"to 254";
    edit "merge" "addBin" ~from:" + bins.(key)" ~into:" + result.(key)";
    edit "wrongAdapter" "expected Make(Scheduler.Pooled)"
      ~from:"Make (Scheduler.Pooled)"
      ~into:"Make (Scheduler.Fresh)";
    edit "omitPool" "forwardPool" ~from:"Scheduler.map ~pool" ~into:"Scheduler.map";
    edit "wrongLength" "forwardPool"
      ~from:{|~grain length f
  end)|}
      ~into:{|~grain 0 f
  end)|};
    edit "wrongGrain" "runCounter" ~from:"Count.count ~jobs ~grain" ~into:"Count.count ~jobs ~grain:jobs";
    edit "wrongInstance" "runCounter" ~from:"Count.count ~jobs" ~into:"Fresh.count ~jobs";
  ]

(* First.select and First.batch *)
let first =
  [
    edit "negative_limit" "expected resolved Stdlib.<" ~from:"limit < 0" ~into:"limit <= 0";
    edit "initial_budget" "expected reference to limit" ~from:"scan limit [] rows" ~into:"scan 0 [] rows";
    edit "shadow_rev" "expected local binding"
      ~from:"let rec scan"
      ~into:"let module List = struct let rev xs = xs end in let rec scan";
    edit "loop_back" "expected reference to tail (onMiss)"
      ~from:"None -> scan left rev tail"
      ~into:"None -> scan left rev pending";
    edit "restart" "expected reference to tail (onHit)" ~from:"(hit :: rev) tail" ~into:"(hit :: rev) rows";
    edit "double_call" "expected exhaustive match"
      ~from:"match decide row with"
      ~into:"let _ = decide row in match decide row with";
    edit "eager_callback" "expected resolved Stdlib.=" ~from:"if left = 0 then" ~into:"if left < 0 then";
    edit "handler" "expected direct application (choose)"
      ~from:"match decide row with"
      ~into:"match (try decide row with _ -> None) with";
    edit "change_step" "unrecognized operand" ~from:"(left - 1)" ~into:"(left - 2)";
    edit "reverse_pending" "expected reference to pending"
      ~from:"match pending with"
      ~into:"match List.rev pending with";
    edit "pool" "expected reference to pool" ~from:"Parallel.init ?pool" ~into:"Parallel.init";
    edit "jobs" "expected reference to jobs"
      ~from:"?pool ~jobs ~grain (Iarray.length"
      ~into:"?pool ~jobs:grain ~grain (Iarray.length";
    edit "grain" "expected reference to grain" ~from:"~grain (Iarray.length" ~into:"~grain:jobs (Iarray.length";
    edit "truncate" "expected direct application" ~from:"(Iarray.length requests)" ~into:"0";
    edit "reverse" "Snapshot.read"
      ~from:"let rows = Snapshot.read view"
      ~into:"let rows = List.rev (Snapshot.read view)";
    edit "otherRows" "expected reference to rows" ~from:"select ~limit decide rows)" ~into:"select ~limit decide [])";
    edit "shadow" "expected tuple pattern"
      ~from:"let limit, decide ="
      ~into:"let select ~limit:_ _ _ = [] in let limit, decide =";
    edit "shift" "unrecognized operand" ~from:"Iarray.get requests i" ~into:"Iarray.get requests (i + 1)";
  ]

(* Snapshot *)
let snapshot =
  [
    edit "oldData" "unrecognized operand"
      ~from:"store seen (Atomic.make value)"
      ~into:"store seen (Atomic.make (Atomic.get seen))";
    edit "writeInner" "compareAndSet"
      ~from:"Atomic.compare_and_set"
      ~into:"Atomic.set seen value; Atomic.compare_and_set";
    edit "copyToken" "load"
      ~from:"let acquire store = Atomic.get store"
      ~into:"let acquire store = Atomic.make (Atomic.get (Atomic.get store))";
    edit "unconditional" "compareAndSet"
      ~from:"Atomic.compare_and_set store seen (Atomic.make value)"
      ~into:"Atomic.set store (Atomic.make value); true";
  ]

(* What other modules see of Snapshot *)
let snapshot_interface =
  [
    edit "exposeView" "expected an abstract view"
      ~from:"type 'a view : sync_data with 'a"
      ~into:"type 'a view = 'a Atomic.t";
    edit "exposeStore" "expected an abstract t"
      ~from:"type 'a t : sync_data with 'a"
      ~into:"type 'a t = 'a view Atomic.t";
    edit "writable" "unexpected Snapshot interface"
      ~from:"val acquire"
      ~into:{|val mutate : 'a view -> 'a -> unit
val acquire|};
    edit "wrongType" "unexpected type or binding for publish" ~from:"seen:'a view" ~into:"seen:'b view";
  ]

(* The policy tables of TypeSec *)
let verified =
  [
    edit "swapLabels" "labels" ~from:"match a, b" ~into:"match b, a";
    edit "fallback" "disclosure" ~from:"| true, true -> Reveal" ~into:"| _ -> Reveal";
    edit "wrongColumn" "disclosure" ~from:"match within, report" ~into:"match report, within";
  ]

(* Recall *)
let recall =
  [
    edit "mutable" "expected immutable row.allowed" ~from:"allowed : bool" ~into:"mutable allowed : bool";
    edit "guard" "exhaustive match" ~from:"| Visible ->" ~into:"| Visible when r.allowed ->";
    edit "wildcard" "expected a constant" ~from:"| Visible ->" ~into:"| _ ->";
    edit "partial" "exhaustive match" ~from:"| Visible ->" ~into:"| Denied ->";
    edit "computed" "searchOnly" ~from:"disclosure within false" ~into:"disclosure within (not true)";
    edit "wrongBinding" "expected reference" ~from:"disclosure within false" ~into:"disclosure r.allowed false";
    edit "stub" "hideId" ~from:"Suppress | Redact -> None" ~into:"Suppress | Redact -> Some \"\"";
    edit "denied" "rejectRow" ~from:"Denied -> None" ~into:"Denied -> Some r.id";
    edit "projection" "revealId" ~from:"Some r.id" ~into:"Some \"constant\"";
    edit "pool" "rankedSearch" ~from:"filter_map ?pool" ~into:"filter_map";
    edit "jobs" "rankedSearch" ~from:"~jobs ~grain ~limit (decide" ~into:"~jobs:grain ~grain ~limit (decide";
    edit "limit" "rankedSearch" ~from:"~limit (decide" ~into:"~limit:jobs (decide";
    edit "order" "rankedSearch" ~from:"(decide ceiling) rows" ~into:"(decide ceiling) [::]";
    edit "callback" "rankedSearch" ~from:"(decide ceiling) rows" ~into:"(fun _ -> None) rows";
  ]

(* Ranked *)
let ranked =
  [
    edit "eagerPayload" "expected exhaustive match"
      ~from:"match project row with"
      ~into:"let _ = reveal row in match project row with";
    edit "fakeQuery" "matchRow" ~from:"match project row" ~into:"match None";
    edit "skipPolicy" "checkPolicy" ~from:"match Recall.decide ceiling facts" ~into:"match Some facts";
    edit "changeLimit" "selectRanked" ~from:"First.select ~limit" ~into:"First.select ~limit:1";
    edit "changeOrder" "selectRanked" ~from:"~reveal) rows" ~into:"~reveal) (List.rev rows)";
    edit "fakeCallback" "selectRanked" ~from:"(choose ~ceiling ~project ~reveal)" ~into:"(fun _ -> None)";
  ]

(* Queries *)
let queries =
  [
    edit "queryLimit" "expected reference to limit" ~from:"= limit, decide" ~into:"= 0, decide";
    edit "queryNumber" "expected reference to i" ~from:"= limit, decide i ceiling" ~into:"= limit, decide 0 ceiling";
    edit "queryPool" "expected reference to pool" ~from:"First.batch ?pool" ~into:"First.batch";
    edit "queryPolicy" "decide" ~from:"Recall.decide ceiling row" ~into:"Some row.id";
    edit "queryFacts" "shared" ~from:"Shared row -> row" ~into:"Shared row -> {row with expired = false}";
    edit "queryOrder" "expected reference to requests"
      ~from:"Iarray.mapi prepare requests"
      ~into:"Iarray.mapi prepare (Iarray.of_list (List.rev (Iarray.to_list requests)))";
  ]

(* The arithmetic of Parallel.chunks and Parallel.range *)
let arithmetic =
  [
    { name = "external"; reason = "unsupported callee foreign ";
      changes = [ "let range ~grain", {|external foreign : int -> int -> int = "%addint"
let range ~grain|};
                  "min grain (n - start)", "foreign grain (n - start)" ] };
    edit "shadow" "unsupported callee min "
      ~from:"let range ~grain"
      ~into:{|let min a _ = a
let range ~grain|};
  ]

(* What other modules see of Parallel *)
let parallel_interface =
  [
    edit "expose" "expected an abstract pool"
      ~from:{|type pool
|}
      ~into:{|type pool = int -> (unit -> unit) -> unit
|};
    edit "different" "unexpected type or binding for init"
      ~from:"(int -> 'a) -> 'a iarray"
      ~into:"(int -> 'a) -> 'b iarray";
  ]
