"""Compile the Aurox boundary in the same isolated tree as the caller.

Use the actual native annotation and give the caller those interfaces.
No installed package or object found on an external search path can
provide the operation. Publish the exact link units for each client.
"""
import capture
import compiler_build
import diagnostics
import machine_pool
import model
import replay
from program import range_protocols
from units import API, APP_PARALLEL, PARALLEL, SCHEDULER, SIGNATURE, check_import

STEMS = ("aurox", "aurox__Parallel")
ADAPTER = "aurox__Scheduler"


def unit_files(unit):
    extensions = [".cmi", ".cmx", ".o", ".cmt"]
    if unit != "aurox":
        extensions.append(".cmti")
    return tuple(unit + ext for ext in extensions)


FILES = tuple(f for unit in STEMS for f in unit_files(unit))
EXTRA = unit_files(ADAPTER)
LINK = [unit + ".cmx" for unit in STEMS]


def files(runtime):
    return FILES + EXTRA if "scheduler" in runtime else FILES


def link(ranges):
    return LINK + [ADAPTER + ".cmx"] if ranges else LINK.copy()


def linked(report):
    """Native dependencies of the entire file, including unselected bindings."""
    return link("scheduler" in report["parallel"]) if "parallel" in report else []


def select(available, caller):
    # The first compile may require either interface. Publish just
    # the link objects actually needed in this compilation unit.
    if "Aurox__Scheduler" in caller["imports"]:
        return available
    keep = {k: available[k] for k in ("code", "interface", "environment")}
    return dict(keep, objects={k: available["objects"][k] for k in FILES})


# Match the caller's -O3 -bin-annot without embedding the random
# compilation directory in the private runtime link objects.
FLAGS = dict(capture.FLAGS, OCAMLPARAM="_,bin-annot=1,g=0")


def build(root, inputs, reader, jobs):
    if inputs is not None:  # The reader may live outside this private build.
        capture.write_snapshot(root, inputs)
    if (root / APP_PARALLEL.source).read_bytes() != (root / PARALLEL.source).read_bytes():
        raise ValueError("Aurox and the scheduler source disagree")
    compiler_build.parallel(root, FLAGS)
    implementation, _ = APP_PARALLEL.capture(root, "aurox", reader=reader)
    interface = API.inspect(root, "parallel-op", reader=reader)
    scheduler, _ = SCHEDULER.capture(root, "scheduler", reader=reader)
    api = SIGNATURE.inspect(root, "range-op", reader=reader)
    tree = root / "_build/default/aurox/.aurox.objs"
    artifacts = {}
    for name in FILES + EXTRA:
        kind = "byte" if name.endswith((".cmi", ".cmti")) else "native"
        artifacts[name] = (tree / kind / name).read_bytes()
    return dict(code=implementation, interface=interface, scheduler=scheduler, map=api, environment=FLAGS,
                objects=capture.fingerprint(artifacts)), artifacts


def validate_objects(report, native):
    if "parallel" in report:
        actual = capture.fingerprint({name: native[name] for name in files(report["parallel"])})
        if actual != report["parallel"]["objects"]:
            raise ValueError("changed runtime object for a parallel call")


def scheduler(file, runtime, report, sites, program):
    adapter = runtime["scheduler"]
    api = runtime["map"]
    check_import(runtime["code"], adapter, "range partition")
    check_import(adapter, report, "range call")
    if (adapter["unit"] != "Aurox__Scheduler" or not api["uid"]
            or api["digest"] != adapter["imports"]["Aurox__Scheduler"]
            or runtime["objects"][ADAPTER + ".cmi"] != report["interfaces"]["Aurox__Scheduler"]
            or any(adapter[k] != report[k] for k in ("arrayLimit", "intBits"))
            or any(adapter[k].get("Aurox") != report[k].get("Aurox") for k in ("imports", "interfaces"))):
        raise ValueError("different scheduler interface, implementation or target")
    for site in sites:
        if site["uid"] != api["uid"]:
            raise diagnostics.Issue(file, site["span"], "V301", "contract",
                                    "expected the checked Aurox.Scheduler.map declaration")
    if sites:
        program["protocols"].update(range_protocols(adapter))


def validate(file, report, sites):
    runtime = report.get("parallel")
    if not runtime:
        raise ValueError("a parallel call needs the checked Aurox implementation")
    impl, api = runtime["code"], runtime["interface"]
    ranges = [s["ranges"] for s in sites if "ranges" in s]
    outside = report.get("selection", {}).get("outside")
    if "scheduler" in runtime:
        if not ranges and not outside:
            raise ValueError("unused range scheduler")
    elif ranges:
        raise ValueError("missing range scheduler")
    check_import(impl, report, "parallel")
    if (runtime["environment"] != FLAGS or impl["unit"] != "Aurox__Parallel" or not api["uid"]
            or api["digest"] != impl["imports"]["Aurox__Parallel"]
            or set(runtime["objects"]) != set(files(runtime))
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
        if "ranges" not in site and site["uid"] != api["uid"]:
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
    if "scheduler" in runtime:
        scheduler(file, runtime, report, ranges, program)
    if ranges:
        return replay.render(program, "ranges")
    return replay.render(program, "pool" if pooled else "init")
