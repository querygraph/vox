"""Check the generated laws of every example with a contract in both kernels.

Run in the 5.4.0+ox switch from the root with the usual ANTT settings.
Give a directory for the logs, the native reader and any path filters.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import sys
import tempfile

V = Path("vox").resolve()
sys.path.insert(0, str(V))
import capture
import machine
import machine_law
import machine_link
import module_api
import module_build
import module_project
import replay


def generate(program):
    """Keep a law only if the laws of its callees exist."""
    laws, missing = {}, {}
    for name, (d, body) in program.functions.items():
        try:
            laws[name] = machine_law.theorem(d, body)
        except machine_law.Unsupported as error:
            missing[name] = str(error)
    while blocked := [n for n, text in laws.items() if any(
            re.search("law₀" + re.escape(m) + r"(?![\w'])", text) for m in missing)]:
        for name in blocked:
            del laws[name]
            missing[name] = "callee"
    return laws, missing


def replayed(program, laws, logs):
    header = "pub mod Machine\n"
    code = program.code()
    extra = "" if "Code/Contract.antt" in program.support else "pub mod Contract\n"
    code = code.replace(header, header + extra + "pub mod Lawful\n", 1)
    files = {"Lib.antt": b"pub mod Code\n", "Code/Contract.antt": (V / "contract.in").read_bytes(),
             **program.support, "Code/Lawful.antt": (V / "lawful.in").read_bytes(),
             "Code.antt": "\n\n".join([code, *laws.values(), ""]).encode()}
    root = Path(tempfile.mkdtemp(prefix="law-", dir=logs))
    try:
        out, _ = replay.kernel_run(root, files["Lib.antt"], 2, ["Code.law₀" + n for n in laws], {}, modules=files)
    except RuntimeError:
        return False, root
    checked = out.partition("kernel replay -----")[2]
    return checked.count("axioms: none") == len(laws) and "\npassed" in checked, root


def check(file, inspector, logs):
    project = module_project.Project(file)
    sources = project.sources(laws=False)
    if not any(b"vox.requires" in s or b"vox.ensures" in s for s in sources.values()):
        return None
    with tempfile.TemporaryDirectory() as root:
        report, _ = project.compile(Path(root), sources, inspector=inspector, jobs=1)
    program = machine_link.read(project, report, module_api.declarations(file.name, report))
    if type(program) is not machine.Module:
        return "SKIP", "not a scalar module"
    laws, missing = generate(program)
    if not laws:
        return "SKIP", f"no rule for {missing}"
    ok, root = replayed(program, laws, logs)
    return "PASS" if ok else f"FAIL {root}", f"{len(laws)} laws, no rule for {missing}"


def control(inspector, logs):
    """A law with the two branches of a function exchanged must fail."""
    project = module_project.Project(Path("examples/fares/fare.ml"))
    with tempfile.TemporaryDirectory() as root:
        report, _ = project.compile(Path(root), project.sources(laws=False), inspector=inspector, jobs=1)
    program = machine_link.read(project, report, module_api.declarations("fare.ml", report))
    laws, _ = generate(program)
    good = "(Lawful.value Digits.n12)"
    if laws["ticket"].count(good) != 1:
        raise ValueError("missing the literal to change")
    laws["ticket"] = laws["ticket"].replace(good, "(Lawful.value Digits.n250)")
    ok, root = replayed(program, laws, logs)
    error = (root / "log").read_text()
    if ok or "TypeMismatch: in `law₀ticket`" not in error:
        raise ValueError(f"expected a type error in the changed law, see {root}")
    print("PASS refused a law about another program")


def main(logs, reader, *names):
    inspector = module_build.Inspector(tool=Path(reader).resolve(), inputs=capture.inputs(),
                                       config=module_build.compiler_info(module_build.native()))
    control(inspector, logs)
    files = [f for f in sorted(Path("examples").rglob("*.ml"))
             if not {"_build", "tests"}.intersection(f.parts) and all(n in str(f) for n in names)]

    def attempt(file):
        try:
            return check(file, inspector, logs)
        except (module_api.Issue, ValueError) as error:
            return "SKIP", str(error).splitlines()[0]

    with ThreadPoolExecutor(4) as executor:
        results = [(f, r) for f, r in zip(files, executor.map(attempt, files)) if r]
    for file, (status, detail) in results:
        print(status, file, detail)
    if any(status.startswith("FAIL") for _, (status, _) in results):
        raise SystemExit("rejected a generated law")


if __name__ == "__main__":
    main(*sys.argv[1:])
