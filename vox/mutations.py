"""A negative test only passes for its own specified failure."""
import json
import subprocess

import model
from capture import CLIENT, SOURCE, TOOLS, build, edit, inspect


def check(root, original, maximum):
    def mutant(before, after):
        (root / SOURCE).write_bytes(original)
        edit(root, before, after)
        return model.program(inspect(root, build(root)))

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

    (root / SOURCE).write_bytes(original)
    edit(root, "let range ~grain", 'external foreign : int -> int -> int = "%addint"\nlet range ~grain')
    edit(root, "min grain (n - start)", "foreign grain (n - start)")
    denied = inspect(root, build(root), "unsupported callee foreign ")
    return dict(overflow=overflow, underflow=underflow, tail=short, external=denied)


def slots(root, original):
    def reject(before, after, error):
        (root / SOURCE).write_bytes(original)
        edit(root, before, after)
        return inspect(root, build(root), error, slots=True)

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
    (root / SOURCE).write_bytes(original)
    edit(root, "let indices ~jobs", "let shared = ref 0\nlet indices ~jobs", CLIENT)
    edit(root, "(fun i -> i)", "(fun i -> incr shared; i)", CLIENT)
    results["effect"] = inspect(root, build(root), "expected pure index callback", slots=True)
    return results
