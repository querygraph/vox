"""Read native annotations from one isolated Dune build.

Editor queries and rejection tests can retype an isolated source.
Only evidence from a fresh native build can supply a proof input.
"""
from dataclasses import dataclass
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess
import tempfile

import diagnostics


def interfaces(tree, info, reader=None):
    """Find each imported CMI on the native search path and verify its CRC.

    The compiler's CRC relates an imported interface to this build. The
    SHA-256 recorded alongside it identifies the exact file for replay.
    """
    args = info["argv"]
    paths = [tree / folder for flag, folder in zip(args, args[1:]) if flag == "-I"]
    paths.append(Path(subprocess.check_output(["ocamlopt.opt", "-where"], text=True).strip()))
    return import_digests(reader or tree / "vox/inspect.exe", info, paths)


def import_digests(reader, info, paths, *, self_cmi=None, resolved=None):
    files = []
    for name in info["imports"]:
        filename = name[0].lower() + name[1:] + ".cmi"
        if name == info["unit"] and self_cmi is not None:
            candidates = [self_cmi]
        elif resolved and name in resolved:
            candidates = [resolved[name]]
        else:
            candidates = [d / filename for d in paths if (d / filename).is_file()]
        if not candidates:
            raise ValueError(f"missing imported interface {name} in {info['unit']}")
        files.append(candidates[0])
    digests = json.loads(subprocess.check_output([reader, "interfaces", *files]))
    if digests != [[name, crc] for name, crc in info["imports"].items()]:
        raise ValueError("imported interface mismatch in " + info["unit"])
    return {name: hashlib.sha256(p.read_bytes()).hexdigest()
            for name, p in zip(info["imports"], files, strict=True)}


@dataclass(frozen=True)
class Unit:
    source: Path
    obj: Path

    def file(self, suffix):
        return self.obj.with_suffix(suffix)

    @property
    def annotation(self):
        return self.file(".cmti" if self.source.suffix == ".mli" else ".cmt")

    def inspect(self, root, kind, *, source=None, annotation=None, error=None, tree=None, reader=None):
        tree = tree or root / "_build/default"
        cmd = [reader or tree / "vox/inspect.exe", kind, source or root / self.source,
               annotation or tree / self.annotation]
        p = subprocess.run(cmd, capture_output=True, text=True)
        if error:
            if p.returncode != 1 or error not in p.stderr:
                raise RuntimeError(f"expected {error!r}, got {p.returncode}: {p.stderr}")
            return p.stderr.strip()
        if p.returncode:
            raise diagnostics.unsupported(self.source, p.stderr)
        return json.loads(p.stdout)

    def capture(self, root, kind, *, reader=None):
        info = self.inspect(root, kind, reader=reader)
        args = info["argv"]
        compiler = Path(shutil.which("ocamlopt.opt"))
        if (not compiler.samefile(args[0])
                or args[args.index("-o") + 1] != str(self.file(".cmx"))
                or args[args.index("-impl") + 1] != str(self.source)
                or "-stop-after" in args
                or self.source.parent in (Path("lib"), Path("aurox"), TYPESEC) and "-O3" not in args):
            raise ValueError(f"expected release native invocation for {self.source}")
        tree = root / "_build/default"
        if (tree / self.source).read_bytes() != (root / self.source).read_bytes():
            raise ValueError(f"unexpected preprocessing of {self.source}")
        cmi = Path(args[args.index("-cmi-file") + 1])
        if cmi.is_absolute() or ".." in cmi.parts or cmi.name != self.file(".cmi").name:
            raise ValueError(f"unexpected interface for {self.source}")
        info["interfaces"] = interfaces(tree, info, reader)
        return info, [self.source, cmi, *(self.file(ext) for ext in (".cmt", ".cmx", ".o"))]

    def reject(self, root, kind, info, edits, error):
        text = (root / self.source).read_text()
        for before, after in edits:
            text = replace_once(self.source, text, before, after)
        return self.retype(root, [kind], info, text, error=error)[0]

    def retype(self, root, kinds, info, text, *, error=None, tree=None):
        tree = tree or root / "_build/default"
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            src = work / self.source
            src.parent.mkdir(parents=True, exist_ok=True)
            src.write_text(text)
            # Keep the exact dependency path and module opens. Never execute
            # a command line supplied by a serialized annotation.
            args = info["argv"]
            cmd = ["ocamlopt.opt", "-bin-annot", "-stop-after", "typing"]
            # A mutation can legitimately change inferred modes. As
            # in Dune, infer a fresh interface when no .mli exists.
            interface = self.source.suffix == ".mli"
            explicit = not interface and (root / self.source.with_suffix(".mli")).is_file()
            for flag, value in zip(args, args[1:]):
                if flag == "-I" or (flag == "-cmi-file" and explicit):
                    cmd.extend([flag, (tree / value).resolve()])
                elif flag == "-open":
                    cmd.extend([flag, value])
                elif flag == "-no-alias-deps":
                    cmd.append(flag)
            output, source, annotation = ((".cmi", "-intf", ".cmti") if interface else
                                          (".cmx", "-impl", ".cmt"))
            cmd.extend(["-o", self.file(output).name, "-c", source, self.source])
            p = subprocess.run(cmd, cwd=work, capture_output=True, text=True)
            if p.returncode:
                raise diagnostics.typing(self.source, p.stderr)
            return [self.inspect(root, kind, tree=tree, source=src, annotation=work / self.file(annotation).name,
                                 error=error) for kind in kinds]


def replace_once(source, text, before, after):
    if text.count(before) != 1:
        raise ValueError(f"{source} changed, review mutation: {before}")
    return text.replace(before, after)


def core(name):
    return Unit(Path("lib") / (name.lower() + ".ml"),
                Path("lib/.leanox_core.objs/native") / ("leanox_core__" + name))


PARALLEL = core("Parallel")
STREAM = core("Record_stream")
CLIENT = Unit(Path("vox/probe.ml"), Path("vox/.probe.eobjs/native/dune__exe__Probe"))


def aurox(name):
    return Unit(Path("aurox") / (name.lower() + ".ml"),
                Path("aurox/.aurox.objs/native") / ("aurox__" + name))


APP_PARALLEL = aurox("Parallel")
API = Unit(Path("aurox/parallel.mli"), Path("aurox/.aurox.objs/byte/aurox__Parallel"))
SCHEDULER = aurox("Scheduler")
HISTOGRAM = aurox("Histogram")
ORDERED = aurox("Ordered")
FIRST = aurox("First")
SNAPSHOT = aurox("Snapshot")
VIEW_API = Unit(Path("aurox/snapshot.mli"), Path("aurox/.aurox.objs/byte/aurox__Snapshot"))
APP_TESTS = {name: Path(f"aurox/{name}_test.exe") for name in ("parallel", "histogram", "ordered", "first", "snapshot", "batch")}
SIGNATURE = Unit(Path("aurox/scheduler.mli"), Path("aurox/.aurox.objs/byte/aurox__Scheduler"))
TYPESEC = Path("examples/typesec")
RECALL_TEST = TYPESEC / "test_recall.exe"
RECALL_OBJECTS = TYPESEC / ".test_recall.eobjs"
VERIFIED = Unit(TYPESEC / "verified.ml", RECALL_OBJECTS / "native/dune__exe__Verified")
RECALL = Unit(TYPESEC / "recall.ml", RECALL_OBJECTS / "native/dune__exe__Recall")
RANKED = Unit(TYPESEC / "ranked.ml", RECALL_OBJECTS / "native/dune__exe__Ranked")
QUERIES = Unit(TYPESEC / "queries.ml", RECALL_OBJECTS / "native/dune__exe__Queries")
CMI_FOLDERS = ("lib/.leanox_core.objs", "vox/.probe.eobjs", "aurox/.aurox.objs", RECALL_OBJECTS)

# The diagnostics dispatcher and its private native build cover the same
# set of modules. Each source has a stable order of checks.
EDITOR_RULES = {
    unit.source: (unit, kinds) for unit, kinds in (
        (PARALLEL, ("scheduler-body",)), (STREAM, ("stream",)), (CLIENT, ("client",)),
        (APP_PARALLEL, ("aurox",)), (SIGNATURE, ("signature",)),
        (API, ("parallel-interface",)),
        (SCHEDULER, ("scheduler",)), (HISTOGRAM, ("histogram",)),
        (ORDERED, ("ordered",)), (FIRST, ("first",)),
        (SNAPSHOT, ("snapshot",)), (VIEW_API, ("snapshot-interface",)),
    )
}
if "VOX_AUROX" not in os.environ and os.getenv("VOX_CHECK_SCOPE") != "aurox":
    EDITOR_RULES[VERIFIED.source] = (VERIFIED, ("decisions",))
    EDITOR_RULES[RECALL.source] = (RECALL, ("recall",))
    EDITOR_RULES[QUERIES.source] = (QUERIES, ("queries",))
    EDITOR_RULES[RANKED.source] = (RANKED, ("ranked",))


def same_program(value):
    # Identical source, separately resolved symbols. The units have
    # different UIDs. Keep spans, operations and the lexical environments.
    if isinstance(value, dict):
        return {k: same_program(v) for k, v in value.items() if k != "uid"}
    if isinstance(value, list):
        return list(map(same_program, value))
    return value


def check_import(base, user, context):
    name = base["unit"]
    for field in ("imports", "interfaces"):
        value = base[field].get(name)
        if not value or value != user[field].get(name):
            raise ValueError(f"inconsistent {context} import for {name}")


def check_app_imports(app):
    for source, target in (("parallel", "scheduler"), ("scheduler", "client"),
                           ("parallel", "ordered"), ("scheduler", "ordered"),
                           ("parallel", "first"), ("snapshot", "first")):
        base, user = app[source], app[target]
        check_import(base, user, "Aurox")
        for field in ("imports", "interfaces"):
            if base[field]["Aurox"] != user[field].get("Aurox"):
                raise ValueError("inconsistent Aurox wrapper in " + user["unit"])


def capture_app(root, core):
    if (root / APP_PARALLEL.source).read_bytes() != (root / PARALLEL.source).read_bytes():
        raise ValueError("Aurox requires the same parallel implementation")

    def signature(unit, kind, compiled):
        crc = unit.inspect(root, kind)
        if crc != compiled["imports"][compiled["unit"]]:
            raise ValueError(f"wrong interface for {unit.source}")
        return crc, [unit.source, unit.annotation]

    parallel, a = APP_PARALLEL.capture(root, "aurox")
    scheduler, b = SCHEDULER.capture(root, "scheduler")
    client, c = HISTOGRAM.capture(root, "histogram")
    ordered, f = ORDERED.capture(root, "ordered")
    first, g = FIRST.capture(root, "first")
    snapshot, h = SNAPSHOT.capture(root, "snapshot")
    view_api, i = signature(VIEW_API, "snapshot-interface", snapshot)
    from first import counterexample
    from snapshot import counterexample as publication_error
    from batch import counterexample as request_error
    issue = counterexample(first) or request_error(first) or publication_error(snapshot)
    if issue:
        raise issue
    api, d = signature(API, "parallel-interface", parallel)
    interface, e = signature(SIGNATURE, "signature", scheduler)
    for key in ["definitions", "pool", "worker", "intBits", "arrayLimit"]:
        original = core["slots"] if key == "worker" else core
        if same_program(original[key]) != same_program(parallel[key]):
            raise ValueError(f"cannot reuse {key} on a different scheduler")
    app = dict(api=api, interface=interface, parallel=parallel, scheduler=scheduler,
               client=client, ordered=ordered, first=first, snapshot=snapshot, viewApi=view_api)
    check_app_imports(app)
    return app, [*a, *b, *c, *d, *e, *f, *g, *h, *i, *APP_TESTS.values(),
                 Path("aurox/frequencies.exe"), Path("aurox/aurox.cmxa")]
