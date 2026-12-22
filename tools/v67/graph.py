"""Check a chain of OxCaml modules, each against the interfaces below it.

  python3 tools/v67/graph.py LOGDIR READER [CASE ...]
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "vox"))
import capture
import derive
from diagnostics import Issue
import machine
import machine_promise
import module_api
import module_build
import policy
import replay
import user_program

FARE = ("fare", """let valid age = 0 <= age && age <= 130
let fits age price = 0 <= price && price <= 500 && (age >= 12 || price <= 250)
let ticket age = if age < 12 then 250 else 500
""", """val valid : int -> bool
val fits : int -> int -> bool
val ticket : int -> int [@@vox.requires valid] [@@vox.ensures fits]
""")
FAMILY = ("family", """let valid adult child = Fare.valid adult && Fare.valid child && child < 12
let fits (adult : int) (child : int) total = 0 <= total && total <= 750
let total adult child = Fare.ticket adult + Fare.ticket child
""", """val valid : int -> int -> bool
val fits : int -> int -> int -> bool
val total : int -> int -> int [@@vox.requires valid] [@@vox.ensures fits]
""")
DESK = ("desk", """let enough (budget : int) change = 0 <= change && change <= budget
let pay budget adult child =
  if budget >= 750 && Family.valid adult child then budget - Family.total adult child
  else if budget >= 0 then budget else 0
let steady adult child =
  if Family.valid adult child then Family.total adult child = Family.total adult child else true
""", """val enough : int -> int -> bool
val pay : int -> int -> int -> int
val steady : int -> int -> bool [@@vox.check]
""")


LEVELS = ("levels", """let half n = if n < 0 then 0 else n / 2
let inside xs i = 0 <= i && i < Iarray.length xs
let bounded (xs : int iarray) (i : int) answer = 0 <= answer && answer <= 100
let level xs i =
  let v = Iarray.get xs i in
  if v < 0 then 0 else if v > 100 then 100 else half v
let known (xs : 'a iarray) (i : int) (answer : 'a) = 0 <= i && i < Iarray.length xs
let item xs i = Iarray.get xs i
let first xs = if Iarray.length xs > 0 then Some (Iarray.get xs 0) else None
""", """val inside : 'a iarray -> int -> bool
val bounded : int iarray -> int -> int -> bool
val level : int iarray -> int -> int [@@vox.requires inside] [@@vox.ensures bounded]
val known : 'a iarray -> int -> 'a -> bool
val item : 'a iarray -> int -> 'a [@@vox.requires inside] [@@vox.ensures known]
val first : 'a iarray -> 'a option
""")
MIXER = ("mixer", """let loud (xs : int iarray) (i : int) answer = 0 <= answer && answer <= 200
let mix xs =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length xs)
    (fun i -> Levels.level xs i + Levels.level xs i)
let start xs = match Levels.first xs with Some x -> x | None -> 0
let on (xs : bool iarray) i = Levels.inside xs i && Levels.item xs i
let quiet xs = if Iarray.length xs > 0 then Levels.level xs 0 - 100 <= 0 else true
""", """val loud : int iarray -> int -> int -> bool
val mix : int iarray -> int iarray [@@vox.ensures_each loud]
val start : int iarray -> int
val on : bool iarray -> int -> bool
val quiet : int iarray -> bool [@@vox.check]
""")


def edit(unit, *changes):
    name, body, signature = unit
    for old, new in changes:
        if old not in body:
            raise ValueError("stale edit " + old)
        body = body.replace(old, new)
    return name, body, signature


CASES = {
    "chain": ([FARE, FAMILY, DESK], ()),
    # A different algorithm with the same rule.
    "private": ([edit(FARE, ("if age < 12 then 250 else 500", "if age >= 12 then 499 else 125 + 125")), FAMILY, DESK], ()),
    "arrays": ([LEVELS, MIXER], ()),
    "undivided": ([edit(LEVELS, ("n / 2", "100 - (if n > 100 then 0 else 100 - n)")), MIXER], ()),
    # The bottom rule no longer bounds a child's ticket. Its own proof still holds.
    "weakened": ([edit(FARE, ("(age >= 12 || price <= 250)", "(age >= 12 || price <= 500)")), FAMILY, DESK], ("Family", "Desk")),
}


def compile_units(units, reader):
    with tempfile.TemporaryDirectory(prefix="vox-graph-") as scratch:
        build = module_build.Build(Path(scratch).resolve(), inspector=reader)
        return [build.unit(name + ".ml", body.encode(), signature=signature.encode())[0]
                for name, body, signature in units]


def modules(units, reports):
    """Each library sees only the units whose names it uses."""
    known, result = {}, []
    for (name, _, _), report in zip(units, reports, strict=True):
        body = module_api.declarations(name + ".ml", report)
        used = {call["unit"] for call in module_api.imports(report["declarations"])}
        libraries = {unit: known[unit] for unit in known if unit in used}
        module = machine.Module(name + ".ml", report, body, offered=True, libraries=libraries)
        known[module.unit] = module
        result.append(module)
    return result


def check(folder, module):
    for lib in machine_promise.closure(module.libraries.values()):
        lib.settle(derive.Budget(4096))
    files = module.prove(None, derive.Budget(4096))
    targets = [*module.automatic, *(module.scheduler if module.parallel else ())]
    offered = [name for name, (d, _) in module.functions.items() if machine_promise.promised(d)]
    lib = b"pub mod Code\nmod Interface\n"
    for name in offered:
        lib += b"\n" + machine_promise.kept(module, name, ()).encode() + b"\n"
    targets.extend("keeps_" + name for name in offered)
    files.update(machine_promise.files([*module.libraries.values(), module], machine.function))
    files["Lib.antt"] = lib
    root = Path(tempfile.mkdtemp(prefix=module.unit + "-", dir=folder))
    output, _ = replay.kernel_run(root, lib, 4, targets, {}, modules=files)
    statements, _ = policy.checked_claims(output, targets, {})
    module.audit({k: v for k, v in module.automatic.items()} | (module.scheduler if module.parallel else {}),
                 statements)
    for name in offered:
        if statements["keeps_" + name] != machine_promise.kept_statement(module, name):
            raise ValueError("unexpected rule " + statements["keeps_" + name])
    return root, files, targets


def main():
    logs = Path(sys.argv[1])
    logs.mkdir(parents=True, exist_ok=True)
    reader = module_build.Inspector(tool=Path(sys.argv[2]).resolve(), inputs=capture.inputs(),
                                    config=module_build.compiler_info(module_build.native()))
    failed, generated = False, {}
    for case in sys.argv[3:] or CASES:
        units, refused = CASES[case]
        built = modules(units, compile_units(units, reader))

        def attempt(module):
            try:
                return check(logs, module)
            except (Issue, RuntimeError) as error:
                return error
        with ThreadPoolExecutor() as pool:
            results = list(pool.map(attempt, built))
        for module, result in zip(built, results, strict=True):
            ok = isinstance(result, tuple)
            expected = module.unit not in refused
            failed |= ok != expected
            print("PASS" if ok == expected else "FAIL", case, module.unit,
                  f"{len(result[2])} claims in {result[0]}" if ok else result)
            if ok:
                generated[case, module.unit] = result[1]
    for before, after, callers in [("chain", "private", ("Family", "Desk")), ("arrays", "undivided", ("Mixer",))]:
        for unit in callers:
            if not {(before, unit), (after, unit)} <= generated.keys():
                continue
            same = generated[before, unit] == generated[after, unit]
            failed |= not same
            print("PASS" if same else "FAIL", unit, "has the same files after a private edit below it")
    sys.exit(failed)


if __name__ == "__main__":
    main()
