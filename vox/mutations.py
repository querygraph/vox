"""A negative test only passes for its own specified failure."""
import json
import subprocess

import model
from capture import SOURCE, TOOLS, build, edit, inspect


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
    return {
        "duplicate": reject(store, store + "; " + store, "expected exactly one store"),
        "missing": reject(loop, "for i = start to stop - 2 do", "expected inclusive stop - 1"),
        "leak": reject("(* Callbacks use libraries", "at_exit (fun () -> ignore slots); (* Callbacks use libraries",
                       "escaped writable alias"),
    }
