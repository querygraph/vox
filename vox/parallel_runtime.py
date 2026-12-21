"""Compile the Aurox boundary in the same isolated tree as the caller.

Use the actual native annotation and give the caller those interfaces.
No installed package or object found on an external search path can
provide the operation. Publish the two exact link units with the client.
"""
import capture
import diagnostics
import machine_pool
import model
import replay
from units import API, APP_PARALLEL, PARALLEL, check_import

STEMS = ("aurox", "aurox__Parallel")
FILES = tuple(unit + ext for unit in STEMS for ext in (".cmi", ".cmx", ".o", ".cmt")) + (
    "aurox__Parallel.cmti",)
LINK = [unit + ".cmx" for unit in STEMS]
# Match the caller's -O3 -bin-annot without embedding the random
# compilation directory in the two private runtime link objects.
FLAGS = dict(capture.FLAGS, OCAMLPARAM="_,bin-annot=1,g=0")


def build(root, inputs, reader, jobs):
    if inputs is not None:  # The reader may live outside this private build.
        capture.write_snapshot(root, inputs)
    if (root / APP_PARALLEL.source).read_bytes() != (root / PARALLEL.source).read_bytes():
        raise ValueError("Aurox and the scheduler source disagree")
    capture.build_targets(root, ["aurox/aurox.cmxa"], quiet=True, flags=FLAGS, jobs=jobs)
    # Read these before another Dune invocation. Native annotations
    # written as side effects are not tracked as build targets.
    implementation, _ = APP_PARALLEL.capture(root, "aurox", reader=reader)
    interface = API.inspect(root, "parallel-op", reader=reader)
    tree = root / "_build/default/aurox/.aurox.objs"
    artifacts = {}
    for name in FILES:
        kind = "byte" if name.endswith((".cmi", ".cmti")) else "native"
        artifacts[name] = (tree / kind / name).read_bytes()
    return dict(code=implementation, interface=interface, environment=FLAGS,
                objects=capture.fingerprint(artifacts)), artifacts


def validate_objects(report, native):
    if "parallel" in report:
        actual = capture.fingerprint({name: native[name] for name in FILES})
        if actual != report["parallel"]["objects"]:
            raise ValueError("changed runtime object for Parallel.init")


def validate(file, report, sites):
    runtime = report.get("parallel")
    if not runtime:
        raise ValueError("a parallel call needs the checked Aurox implementation")
    impl, api = runtime["code"], runtime["interface"]
    check_import(impl, report, "parallel")
    if (runtime["environment"] != FLAGS or impl["unit"] != "Aurox__Parallel" or not api["uid"]
            or api["digest"] != impl["imports"]["Aurox__Parallel"]
            or set(runtime["objects"]) != set(FILES)
            or impl["arrayLimit"] != report["arrayLimit"] or impl["intBits"] != report["intBits"]):
        raise ValueError("different parallel interface, implementation or target")
    for key in ("imports", "interfaces"):
        if not impl[key].get("Aurox") or impl[key]["Aurox"] != report[key].get("Aurox"):
            raise ValueError("different Aurox wrapper at the call")
    for name, unit in zip(STEMS, ("Aurox", "Aurox__Parallel"), strict=True):
        if runtime["objects"][name + ".cmi"] != report["interfaces"][unit]:
            raise ValueError("changed imported Aurox interface")
    maximum = (1 << (report["intBits"] - 1)) - 1
    if 2 * report["arrayLimit"] > maximum:
        raise ValueError("insufficient room for the final scheduler cursor")
    for site in sites:
        if any(type(site[field]) is int and site[field] > maximum for field in ("jobs", "grain")):
            raise ValueError("parallel settings exceed the native integer range")
        if site["uid"] != api["uid"]:
            raise diagnostics.Issue(file, site["span"], "V301", "contract",
                                    "expected the checked Aurox.Parallel.init declaration")
    pooled = any("pool" in site for site in sites)
    if pooled and "pool" not in impl:
        raise ValueError("missing implementation of the selected pool")
    program = model.program(impl)
    if any(map(machine_pool.configured, sites)):
        # worker.ml already checks jobs < 1 before the call to chunks.
        # For an Iarray length the other two disjuncts are impossible.
        grain, size = ("var", 0), ("var", 1)
        invalid = ("either", ("lt", grain, ("lit", 1)),
                   ("either", ("lt", size, ("lit", 0)), ("gt", size, ("limit",))))
        if program["chunks"][:2] != ("guard", invalid):
            raise ValueError("unexpected guard on the scheduler grain")
    return replay.render(program, "pool" if pooled else "init")
