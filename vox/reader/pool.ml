(* The dispatcher contract is closed over one lock and private cells.
   An event includes all its operands. In particular a wait on the wrong
   condition or a signal outside the critical section cannot match. *)
open Protocol

let protect body = call "Mutex.protect" [var "lock";thunk body]
let wait cond = call "Condition.wait" [var cond;var "lock"]
let signal cond = call "Condition.signal" [var cond]
let capture work = catch (seq [invoke work [unit];none]) (some (var "exception"))

let receive =
  guard (call "not" [get "closed"]) @@
  seq [event "waitTask" (wait "ready");invoke "loop" [unit]]

let execute =
  before (event "takeTask" (set "task" none)) @@
  before (event "releaseLock" (call "Mutex.unlock" [var "lock"])) @@
  define "error" (event "runTask" (capture "run")) @@
  seq [event "acquireLock" (call "Mutex.lock" [var "lock"]);
       event "saveError" (guard (call "Option.is_some" [var "error"])
                            (set "failure" (var "error")));
       event "countDown" (call "decr" [var "remaining"]);
       event "notifyDone" (guard (call "=" [get "remaining";int 0]) (signal "finished"));
       event "receiveAgain" (invoke "loop" [unit])]

let worker =
  thunk @@
  binds [bind "ready",call "Condition.create" [unit];bind "task",call "ref" [none]] @@
  recursive "loop" (thunk (cases (get "task")
    [pat_ctor Predef.path_option "None" [],receive;
     pat_ctor Predef.path_option "Some" [bind "run"],execute])) @@
  define "spawn" (std "Domain.spawn") @@
  define "worker" (event "spawnLocked"
    (invoke "spawn" [thunk (call "Mutex.protect" [var "lock";var "loop"])])) @@
  event "retainHandle" (call "Dynarray.add_last"
    [var "workers";tuple [var "worker";var "ready";var "task"]])

let post =
  event "postLocked" @@ protect @@
  before (event "setRemaining" (set "remaining" (var "extra"))) @@
  event "postPrefix" @@ for_ "i" (int 0) (call "-" [var "extra";int 1]) @@
  binds [tuple_pat [any;bind "ready";bind "task"],call "Dynarray.get" [var "workers";var "i"]] @@
  seq [event "sendTask" (set "task" (some (var "run")));event "wakeTask" (signal "ready")]

let dispatch =
  let denied = call "||" [call "<>" [call "Domain.self" [unit];var "owner"];
                          call "||" [get "busy";get "closed"]] in
  labelled_fn [plain (bind "extra");named "main" (bind "main");plain (bind "run")] @@
  before (event "guardOwner" (guard denied (call "invalid_arg" [string]))) @@
  before (event "growPrefix" (while_ (call "<" [call "Dynarray.length" [var "workers"];var "extra"])
                               (invoke "grow" [unit]))) @@
  before (event "startBatch" (set "busy" (bool true))) @@
  before post @@
  define "mainError" (event "runMain" (capture "main")) @@
  before (event "waitZero" (protect (while_ (call ">" [get "remaining";int 0])
                                      (wait "finished")))) @@
  before (event "endBatch" (set "busy" (bool false))) @@
  define "workerError" (event "readFailure" (get "failure")) @@
  seq [event "clearFailure" (set "failure" none);
       event "raiseMain" (call "Option.iter" [std "raise";var "mainError"]);
       event "raiseWorker" (call "Option.iter" [std "raise";var "workerError"])]

let shutdown =
  let each pat action = call "Dynarray.iter" [fn [tuple_pat pat] action;var "workers"] in
  thunk @@ seq [
    event "closeLocked" (protect (seq [
      set "closed" (bool true);
      event "wakeAll" (each [any;bind "ready";any] (signal "ready"))]));
    event "joinAll" (each [bind "worker";any;any] (call "Domain.join" [var "worker"]))]

let workers =
  fn [bind "use"] @@
  binds [bind "lock",call "Mutex.create" [unit];bind "finished",call "Condition.create" [unit]] @@
  binds [bind "workers",call "Dynarray.create" [unit];bind "closed",call "ref" [bool false]] @@
  binds [bind "remaining",call "ref" [int 0];bind "failure",call "ref" [none]] @@
  define "grow" worker @@
  binds [bind "owner",call "Domain.self" [unit];bind "busy",call "ref" [bool false]] @@
  define "dispatch" dispatch @@
  event "finalize" (labelled (std "Fun.protect")
    [named "finally" shutdown;plain (thunk (invoke "use" [var "dispatch"]))])

let wrapper =
  fn [bind "use"] @@ invoke "workers"
    [fn [bind "dispatch"] (invoke "use" [fn [bind "n";bind "work"]
      (event "sameWork" (labelled (var "dispatch")
        [plain (var "n");named "main" (var "work");plain (var "work")]))])]

let inspect structure =
  let id,uid,impl = Frontend.exported structure "with_workers" in
  let _,alias,adapter = Frontend.exported structure "with_pool" in
  let core = check uid workers impl in
  let wrapper = check ~locals:["workers",id] alias wrapper adapter in
  `Assoc ["dispatcher",core;"adapter",wrapper]
