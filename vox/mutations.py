"""A negative test only passes for its own specified failure."""
import json
import subprocess

import model
from capture import SOURCE, TOOLS, build, edit
from units import CLIENT, PARALLEL, STREAM


def check(root, original, maximum):
    def mutant(before, after):
        (root / SOURCE).write_bytes(original)
        edit(root, before, after)
        build(root)
        return model.program(PARALLEL.inspect(root, 'parallel'))

    def witness(p, args, changed, failure=None):
        exe = root / "_build/default" / TOOLS / "probe.exe"
        observed = json.loads(subprocess.check_output(
            [exe, "--calls"], input=json.dumps([args]), text=True))
        if observed != [changed]:
            raise ValueError(f"compiled mutation {observed} did not give {[changed]}")
        try:
            value = model.evaluate(p, p["chunks" if len(args) == 2 else "range"], args)
        except ArithmeticError as error:
            if failure is None or str(error) != failure:
                raise
        else:
            if failure or value != changed:
                raise ValueError(f"unexpected model result {value} for {args}")
        return dict(args=args, compiled=changed, reason=failure or "endpoint mismatch")

    count = mutant("1 + (n-1) / grain", "(n + grain - 1) / grain")
    overflow = witness(count, [maximum, 2], -1, f"add out of range: {maximum + 2}")
    empty = mutant("if n = 0 then 0 else 1 +", "1 +")
    underflow = witness(empty, [1, 0], 0, "sub out of range: -1")
    end = mutant("min grain (n - start)", "min grain (n - start) - 1")
    short = witness(end, [4, 9, 2], [8, 8])

    return dict(overflow=overflow, underflow=underflow, tail=short)


def external(root, data):
    edits = [("let range ~grain", 'external foreign : int -> int -> int = "%addint"\nlet range ~grain'),
             ("min grain (n - start)", "foreign grain (n - start)")]
    return PARALLEL.reject(root, "parallel", data, edits, "unsupported callee foreign ")


def slots(root, data):
    def reject(before, after, error):
        return PARALLEL.reject(root, "worker", data, [(before, after)], error)

    original = (root / SOURCE).read_bytes()
    store = "slots.(i) <- (try Ok (f i) with ex -> Error ex)"
    loop = "for i = start to stop - 1 do"
    start = original.index(b"let init ?pool")
    region = original[start:original.index(b"let init_near_indexed", start)].decode()
    join = region[region.index("List.iter Domain.join workers"):]
    results = {
        "duplicate": reject(store, store + "; " + store, "expected exactly one store"),
        "missing": reject(loop, "for i = start to stop - 2 do", "expected inclusive stop - 1"),
        "leak": reject("(* Callbacks use libraries", "at_exit (fun () -> ignore slots); (* Callbacks use libraries",
                       "escaped writable alias"),
        "increment": reject("Atomic.fetch_and_add cursor 1", "Atomic.fetch_and_add cursor 2",
                            "expected unit increment"),
        "range": reject("range ~grain n k in", "range ~grain n (k + 1) in",
                        "expected range with original arguments"),
        "early": reject(join, join.replace("List.iter Domain.join", "ignore"),
                        "expected join of every worker"),
        "escape": reject("(* Callbacks use libraries", "at_exit work; (* Callbacks use libraries",
                         "expected dispatch before publication"),
    }
    edits = [("let indices ~jobs", "let shared = ref 0\nlet indices ~jobs"),
             ("(fun i -> i)", "(fun i -> incr shared; i)")]
    results["effect"] = CLIENT.reject(root, "client", data["slots"]["client"], edits,
                                      "expected pure index callback")
    return results


def pool(root, data):
    def reject(before, after, error):
        return PARALLEL.reject(root, "pool", data, [(before, after)], error)

    tests = {
        "wrongLock": reject("Mutex.lock lock;", "Mutex.lock (Mutex.create ());", "acquireLock"),
        "uncleared": reject("task := None;", "task := Some run;", "takeTask"),
        "lostWake": reject("Condition.signal finished;", "Condition.signal ready;", "notifyDone"),
        "droppedTask": reject("task := Some run;", "task := None;", "sendTask"),
        "postShort": reject("extra - 1 do", "extra - 2 do", "postPrefix"),
        "earlyReturn": reject("while !remaining > 0 do", "while !remaining > 1 do", "waitZero"),
        "reentrant": reject("|| !busy ||", "|| false ||", "guardOwner"),
        "leakedError": reject("failure := None;", "failure := worker_error;", "clearFailure"),
        "skippedJoin": reject("Domain.join worker) workers", "ignore worker) workers", "joinAll"),
        "skippedMain": reject("dispatch n ~main:work work", "dispatch n ~main:ignore work", "sameWork"),
    }
    edits = [("Parallel.init ~pool ~jobs", "Parallel.init ~pool:(fun _ _ -> ()) ~jobs")]
    tests["unproved"] = CLIENT.reject(root, "client", data["slots"]["client"], edits,
                                      "unproved custom dispatcher")
    return tests


def reader(root, data):
    def reject(before, after, error):
        return STREAM.reject(root, "stream", data["reader"], [(before, after)], error)

    return {
        "copy": reject("Bytes.blit_string s pos data n len", "Bytes.blit_string s 0 data n len",
                       "copySlice"),
        "midline": reject("Some i -> i+1", "Some i -> i", "seekBoundary"),
        "stalled": reject("pos := stop", "pos := start", "advanceSource"),
        "short": reject("s start (stop-start)", "s start (stop-start-1)", "fillSlice"),
        "decoder": reject("Record.next buf ~scratch start", "Record.next buf ~scratch 0", "decodeNext"),
        "line": reject("incr line;", "decr line;", "numberLine"),
        "uncleared": reject("Dynarray.clear records", "ignore records", "clearRecords"),
        "lost": reject("pending := [: :]", "pending := !pending", "clearPending"),
        "workFirst": reject("flush (); work ()", "work (); flush ()", "flushPrior"),
        "aliased": reject("Lazy.force active.(k)", "Lazy.force active.(0)", "decodeOwned"),
        "early": reject("flush ();\n        pending := records",
                        "pending := records; flush ()", "flushInline"),
        "noSwap": reject("loop spare active", "loop active spare", "swapBanks"),
        "oneBank": reject("loop (batch ()) (batch ())", "let a = batch () in loop a a", "distinctBanks"),
        "forgotTail": reject("then flush () else", "then () else", "drainLast"),
    }
