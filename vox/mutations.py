"""A negative test only passes for its own specified failure."""
import json
from pathlib import Path
import subprocess
import tempfile

import examples
import model
from capture import SOURCE, TOOLS, build
from units import API, CLIENT, HISTOGRAM, ORDERED, PARALLEL, SCHEDULER, STREAM


def check(root, original, maximum):
    # The source edit, compiled result, failed obligation and concrete
    # witness must all agree. A compile error is never a counterexample.
    expected = {
        "overflow": ([maximum, 2], -1, f"add out of range: {maximum + 2}"),
        "underflow": ([1, 0], 0, "sub out of range: -1"),
        "tail": ([4, 9, 2], [8, 8], "endpoint mismatch"),
    }
    results = {}
    for name, (args, compiled, reason) in expected.items():
        (root / SOURCE).write_text(examples.apply(SOURCE, original.decode(), name))
        build(root)
        witness = model.counterexample(PARALLEL.inspect(root, "parallel"),
                                       root / "_build/default" / TOOLS / "probe.exe")
        if not witness:
            raise ValueError(f"accepted {name} edit")
        detail = witness.detail
        if (list(detail["inputs"].values()) != args or detail["compiled"] != compiled
                or detail["reason"] != reason):
            raise ValueError(f"wrong rejection for {name}: {witness}")
        results[name] = dict(args=args, compiled=compiled, reason=reason, diagnostic=witness.record())
    return results


def external(root, data):
    edits = [("let range ~grain", 'external foreign : int -> int -> int = "%addint"\nlet range ~grain'),
             ("min grain (n - start)", "foreign grain (n - start)")]
    return PARALLEL.reject(root, "parallel", data, edits, "unsupported callee foreign ")


def slots(root, data):
    def reject(before, after, error):
        return PARALLEL.reject(root, "worker", data, [(before, after)], error)

    original = (root / SOURCE).read_bytes()
    loop = "for i = start to stop - 1 do"
    start = original.index(b"let init ?pool")
    region = original[start:original.index(b"let init_near_indexed", start)].decode()
    join = region[region.index("List.iter Domain.join workers"):]
    turn = region[region.index("match f i with"):region.index("\n          done;")]
    store = "(!values).(i) <- value"
    failed = "record problem i ex"
    report = "Mutex.protect lock (fun () -> record first i ex)"
    acquire = region[region.index("Mutex.protect lock"):region.index("!slots);") + len("!slots)")]
    results = {
        "duplicate": reject(store, "(" + store + "; " + store + ")", "(store)"),
        "deferred": reject(turn, "ignore (lazy (f i))", "(fill)"),
        "rerun": reject(store, "(!values).(i) <- f i", "(store)"),
        "neighbor": reject(store, "(!values).(start) <- value", "(store)"),
        "premature": reject(failed, "raise ex", "(remember)"),
        "replaced": reject(failed, 'record problem i (Failure "lost")', "(remember)"),
        "wrongIndex": reject(failed, "record problem start ex", "(remember)"),
        "lostError": reject("record first i ex", failed, "(report)"),
        "wrongError": reject("if i < n then raise ex", 'if i < n then failwith "lost"', "(propagate)"),
        "unlocked": reject(report, "record first i ex", "(report)"),
        "otherLock": reject(acquire, acquire.replace("protect lock", "protect (Mutex.create ())"), "(acquire)"),
        "ownTable": reject(acquire, acquire.replace("!slots)", "Array.copy !slots)"), "(acquire)"),
        "shortTable": reject("Array.make n value", "Array.make i value", "(allocate)"),
        "reset": reject("Array.length !slots = 0", "Array.length !slots >= 0", "(acquire)"),
        "wrongSeed": reject("Array.make n value", "Array.make n (f i)", "(allocate)"),
        "sentinel": reject("let clear = n,", "let clear = 0,", "(sentinel)"),
        "earlyReport": reject("if i < n then raise ex", "if i <= n then raise ex", "(propagate)"),
        "omitLock": reject(acquire, "!slots", "(acquire)"),
        "ignored": reject("record problem i ex", "record first i ex", "(remember)"),
        "copied": reject(store, "(Array.copy !values).(i) <- value", "(store)"),
        "maximum": reject("i < fst !best", "i > fst !best", "(minimum)"),
        "unconditional": reject("if i < n then Mutex.protect", "if i <= n then Mutex.protect", "(report)"),
        "errorLeak": reject("(* Callbacks use libraries", "at_exit (fun () -> ignore first); (* Callbacks use libraries",
                            "(dispatch)"),
        "missing": reject(loop, "for i = start to stop - 2 do", "(inclusiveStop)"),
        "leak": reject("(* Callbacks use libraries", "at_exit (fun () -> ignore slots); (* Callbacks use libraries",
                       "(dispatch)"),
        "increment": reject("Atomic.fetch_and_add cursor 1", "Atomic.fetch_and_add cursor 2", "(claim)"),
        "range": reject("range ~grain n k in", "range ~grain n (k + 1) in", "(range)"),
        "early": reject(join, join.replace("List.iter Domain.join", "ignore"), "(join)"),
        "escape": reject("(* Callbacks use libraries", "at_exit work; (* Callbacks use libraries", "(dispatch)"),
        "skipCopy": reject("Iarray.of_array !slots", "Iarray.of_array [||]", "(gather)"),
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


def public_api(root):
    # A function which never runs its argument used to have exactly
    # the expected type. Check the public CMI from an external caller.
    tree = root / "_build/default"
    with tempfile.TemporaryDirectory() as tmp:
        Path(tmp, "forge.ml").write_text(
            "let fake _ _ = ()\n"
            "let _ = Aurox.Parallel.init ~pool:fake ~jobs:2 ~grain:1 2 Fun.id\n")
        p = subprocess.run(["ocamlopt.opt", "-I", tree / API.obj.parent, "-stop-after", "typing",
                            "-c", "forge.ml"], cwd=tmp, capture_output=True, text=True)
        if (p.returncode != 2 or "Aurox.Parallel.pool" not in p.stderr
                or "value fake has type" not in p.stderr):
            raise ValueError("expected abstract pool rejection: " + p.stderr)
    info = json.loads(subprocess.check_output(
        [tree / "vox/inspect.exe", "arguments", tree / API.file(".cmti")]))

    def reject(before, after, error):
        return API.reject(root, "parallel-interface", info, [(before, after)], error)

    return {
        "forge": p.stderr.strip(),
        "expose": reject("type pool\n", "type pool = int -> (unit -> unit) -> unit\n",
                         "expected an abstract pool"),
        "different": reject("(int -> 'a) -> 'a iarray", "(int -> 'a) -> 'b iarray",
                            "unexpected type or binding for init"),
    }


def ordered(root, data):
    def reject(before, after, site):
        return ORDERED.reject(root, "ordered", data["aurox"]["ordered"], [(before, after)], site)

    return {
        "limit": reject("limit < 0", "limit < -1", "checkLimit"),
        "premature": reject("Iarray.length rows", "min limit (Iarray.length rows)", "rowCount"),
        "pool": reject("Parallel.init ?pool", "Parallel.init", "decideRows"),
        "duplicate": reject("Iarray.get rows i", "Iarray.get rows 0", "decideAt"),
        "oneTooMany": reject("left = 0", "left < 0", "checkBudget"),
        "skipLast": reject("k = Iarray.length parts", "k + 1 = Iarray.length parts", "checkBudget"),
        "order": reject("List.rev rev", "rev", "finishIds"),
        "reverseParts": reject("Iarray.get parts k",
                               "Iarray.get parts (Iarray.length parts - 1 - k)", "readPart"),
        "shortPart": reject("i = length part", "i + 1 = length part", "checkPart"),
        "resetBudget": reject("(k + 1) 0 left", "(k + 1) 0 limit", "nextPart"),
        "read": reject("get part i", "get part 0", "readDecision"),
        "chargeHidden": reject("1) left rev", "1) (left - 1) rev", "passHidden"),
        "freeVisible": reject("(left - 1)", "left", "takeVisible"),
        "stuck": reject("1) (left - 1)", "0) (left - 1)", "takeVisible"),
        "drop": reject("(x :: rev)", "rev", "takeVisible"),
        "start": reject("collect 0 0 limit", "collect 1 0 limit", "beginCollect"),
        "invalidGrain": reject("grain > 0", "grain >= 0", "singleDomain"),
        "ignoreCapacity": reject("min jobs Parallel.capacity", "jobs", "singleDomain"),
        "invalidJobs": reject("Parallel.capacity = 1", "Parallel.capacity <= 1", "singleDomain"),
        "skipFirst": reject("visit 0 n", "visit 1 n", "fillList"),
        "wrongBudget": reject("visit 0 n limit", "visit 0 n n", "fillList"),
        "otherList": reject("visit 0 n limit rev", "visit 0 n limit (ref [])", "fillList"),
        "onlyLast": reject("Option.get hit :: !acc", "[Option.get hit]", "pushHit"),
        "backwards": reject("List.rev !rev", "!rev", "returnList"),
        "allFlat": reject("grain = 1", "grain >= 1", "onePerSlot"),
        "doubleFlat": reject("[: flat :]", "[: flat; flat :]", "readFlat"),
        "tooShort": reject("min limit (hi - lo)", "min limit (hi - lo - 1)", "localBound"),
        "oversize": reject("Array.make size", "Array.make limit", "emptyPart"),
        "dropTail": reject("to hi - 1", "to hi - 2", "visitPart"),
        "cutoff": reject("try decide i", "try if !kept = size then None else decide i", "tryRow"),
        "lastFailure": reject("Option.is_none !failure", "true", "keepFirst"),
        "overrun": reject("!kept < size", "!kept <= size", "hasRoom"),
        "admitMiss": reject("Option.is_some hit", "Option.is_none hit", "hasRoom"),
        "overwrite": reject("keep dest !kept hit", "keep dest 0 hit", "keepHit"),
        "stalled": reject("incr kept", "decr kept", "advanceWrite"),
        "swallow": reject("raise ex in", "ignore ex in", "raiseFirst"),
        "otherPart": reject("visit lo hi size part", "visit 0 hi size part", "fillPart"),
        "lostPart": reject("part Array.set", "(Array.copy part) Array.set", "fillPart"),
        "wrongSetter": reject("part Array.set", "part (fun a _ hit -> a.(0) <- hit)", "fillPart"),
        "freshOnly": reject("Scheduler.map ?pool", "Scheduler.map", "decideParts"),
        "wrongGetter": reject("gather Array.length Array.get",
                              "gather Array.length (fun a _ -> a.(0))", "readPartsArray"),
    }


def histogram(root, data):
    def schedule(before, after, error):
        return SCHEDULER.reject(root, "scheduler", data["aurox"]["scheduler"],
                                [(before, after)], error)

    def count(before, after, error):
        return HISTOGRAM.reject(root, "histogram", data["aurox"]["client"],
                                [(before, after)], error)

    return {
        "grain": schedule("~grain:1 count", "~grain:2 count", "mapIndices"),
        "range": schedule("~grain length k", "~grain length 0", "rangeOf"),
        "swap": schedule("f lo hi)", "f hi lo)", "visitRange"),
        "pool": schedule("map ~pool ~jobs", "map ~jobs", "usePool"),
        "skip": schedule("f = map ~jobs ~grain length f", "f = [::]", "useFresh"),
        "private": count("let bins = Array.make 256 0", "let bins = Array.make 255 0", "zeroPrivate"),
        "negative": count("lo < 0", "lo < -1", "checkRange"),
        "far": count("hi > String.length input", "hi > max_int", "checkRange"),
        "empty": count("to hi - 1", "to hi", "visitTail"),
        "leak": count("      bins in", "      at_exit (fun () -> ignore bins); bins in",
                      "handOff"),
        "bound": count("(hi - lo) / 4", "(hi - lo) / 3", "groupCount"),
        "distance": count("(hi - lo) / 4", "hi / 4", "groupCount"),
        "duplicate": count("byte (i + 2)", "byte (i + 1)", "visitFour"),
        "overread": count("byte (i + 3)", "byte (i + 4)", "visitFour"),
        "skipGroup": count("4 * j", "5 * j", "visitFour"),
        "tail": count("lo + 4 * groups", "lo + 3 * groups", "visitTail"),
        "stuck": count("(byte i) done", "(byte lo) done", "visitTail"),
        "start": count("j = 0 to groups", "j = 1 to groups", "visitFour"),
        "extra": count("to groups - 1", "to groups", "visitFour"),
        "wrongKey": count("add c; add d", "add c; add c", "visitFour"),
        "index": count("unsafe_get input i", "unsafe_get input lo", "readByte"),
        "key": count("unsafe_set bins key", "unsafe_set bins 0", "incBin"),
        "read": count("unsafe_get bins key", "unsafe_get bins 256", "incBin"),
        "double": count("key + 1)", "key + 2)", "incBin"),
        "length": count("(String.length input) partial", "(String.length input - 1) partial", "awaitParts"),
        "alias": count("let result = Array.make 256 0", "let result = Iarray.get parts 0",
                       "zeroOutput"),
        "last": count("to 255", "to 254", "eachKey"),
        "merge": count(" + bins.(key)", " + result.(key)", "addBin"),
        "wrongAdapter": count("Make (Scheduler.Pooled)", "Make (Scheduler.Fresh)",
                              "expected Make(Scheduler.Pooled)"),
        "omitPool": count("Scheduler.map ~pool", "Scheduler.map", "forwardPool"),
        "wrongLength": count("~grain length f\n  end)", "~grain 0 f\n  end)", "forwardPool"),
        "wrongGrain": count("Count.count ~jobs ~grain", "Count.count ~jobs ~grain:jobs", "runCounter"),
        "wrongInstance": count("Count.count ~jobs", "Fresh.count ~jobs", "runCounter"),
    }
