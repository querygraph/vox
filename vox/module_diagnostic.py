"""Static module diagnostics, with a separate opt-in native witness run."""
from pathlib import Path
import os
import subprocess
import tempfile

import capture
import derive
from diagnostics import Issue, START
import lower
import machine
import machine_types
import module_api
import module_project
import module_build
import workspace
import user_program


class Readers:
    """Only editor requests can reuse this private reader and configuration.

    Check the compiler and reader stamps before and after the request.
    Each application still gets a new directory, build and import check.
    """
    def __init__(self, folder, buffers):
        self.tool = folder / "inspect.bc"
        self.snapshot = buffers.snapshot
        self.inputs = self.identity = None

    def digest(self, compiler):
        return workspace.file_digest(workspace.stamp(compiler))

    def key(self):
        return (workspace.stamp(self.tool) if self.tool.is_file() else None,
                workspace.stamp(module_build.native()), os.environ.get("OCAMLLIB"))

    def get(self, inputs):
        if inputs != self.inputs or self.key() != self.identity:
            compiler = module_build.native()
            initial = workspace.stamp(compiler)
            with tempfile.TemporaryDirectory(dir=self.tool.parent) as temp:
                scratch = Path(temp)
                capture.write_snapshot(scratch, inputs)
                config = module_build.compiler_info(compiler)
                module_build.reader(scratch).replace(self.tool)
            identity = self.key()
            if identity[1] != initial:
                raise ValueError("changed compiler during editor setup")
            self.config, self.inputs, self.identity = config, inputs, identity
        return self

    def validate(self):
        if self.key() != self.identity:
            raise ValueError("changed tools during editor diagnosis")


def literal(value):
    if isinstance(value, bool):
        return str(value).lower()
    if type(value) is int:
        return f"({value})"
    if isinstance(value, dict):
        branch = literal(value["default"])
        for cell in value["cells"]:
            branch = f"if i = {cell['index']} then {literal(cell['value'])} else {branch}"
        return f"(Iarray.init {value['length']} (fun i -> {branch}))"
    raise ValueError("unsupported witness value")


def probe(unit, function, details):
    # Generate expressions only for data already validated by the
    # evaluator. Never splice source text or an arbitrary path here.
    lines = ["let () =",
             '  Printf.printf "%d %d\\n" Sys.int_size Sys.max_array_length;']
    args = []
    for i, value in enumerate(details["inputs"]):
        args.append(f"x{i}")
        lines.append(f"  let x{i} = {literal(value)} in")
    call = " ".join([unit + "." + function["name"], *args])
    fmt = "%d" if function["output"] == machine_types.INT else "%b"
    fault = details["fault"]
    if fault["kind"] == "overflow":
        # The optimizer can remove discarded arithmetic. Replay the
        # operands separately too, without instrumenting the function.
        op = fault["operator"]
        lines.append(f'  Printf.printf "%d\\n" (Sys.opaque_identity {literal(fault["left"])} '
                     f'{op} {literal(fault["right"])});')
    lines.extend([f'  try Printf.printf "{fmt}\\n" ({call})',
                  '  with Invalid_argument _ -> print_endline "Invalid_argument"'])
    return "\n".join(lines) + "\n"


def replay(root, file, program, report, artifacts, issue):
    details = issue.detail
    fn, _ = program.functions[details["function"]]
    if not fn.get("public", True):
        raise Issue(file.name, issue.span, "V201", "unsupported",
                    "native replay needs a function exported by the signature")
    work = root / "client"
    compiler = Path(report["argv"][0])
    if (capture.digest(compiler.read_bytes()) != report["compiler"]["sha256"]
            or any((work / name).read_bytes() != data for name, data in artifacts.items())):
        raise ValueError("changed compiler or object before witness replay")
    unit = report["unit"]
    name = "vox_probe" if unit != "Vox_probe" else "vox_probe_other"
    source = work / (name + ".ml")
    source.write_text(probe(unit, fn, details))
    exe = work / (name + ".exe")
    command = [compiler, "-O3", file.with_suffix(".cmx").name, source.name, "-o", exe.name]
    try:
        subprocess.run(command, cwd=work, check=True, capture_output=True, timeout=60, text=True)
        observed = subprocess.run([exe], cwd=work, check=True, capture_output=True, timeout=30,
                                  text=True).stdout.splitlines()
    except subprocess.CalledProcessError as exc:
        raise RuntimeError("native witness replay failed. " + (exc.stderr or str(exc))) from exc
    except subprocess.TimeoutExpired as exc:
        raise TimeoutError("native witness replay timed out") from exc
    target = program.target
    expected = [f"{target['intBits']} {target['arrayLimit']}"]
    if details["fault"]["kind"] == "overflow":
        expected.append(str(details["fault"]["wrapped"]))
    outcome = details["observed"]
    expected.append(outcome.get("exception") or str(outcome["value"]).lower())
    if observed != expected:
        raise RuntimeError(f"native replay disagrees with the model. Expected {expected}, got {observed}")
    details["native"] = outcome
    issue.message += f" Native call produced {observed[-1]}."


def static(program, budget, companion):
    # A supplied proof has to be checked by the kernels. Keep looking
    # for concrete problems in this and subsequent functions.
    names = {fn for _, kind, fn, _ in user_program.requests(companion) if kind == "proof"}
    solver = machine.Solver(program, budget)
    pending = None
    for name, (d, _) in program.functions.items():
        manual = name in names and d.get("public", True)
        try:
            solver.theorem(name)
        except Issue as error:
            if not manual or error.code != "V302":
                raise
        if manual and pending is None:
            pending = Issue(program.file, d["span"], "V303", "manual",
                            f"Run vox prove {program.file} to check proof_{name} with AnTT.",
                            function=name, goal="Code.Goal_" + name)
    return pending


def diagnose(file, *, text=None, signature=None, companion=None, run=False, limit=4096, readers=None):
    if readers and run:
        raise ValueError("editor diagnostics cannot request native replay")
    project = module_project.Project(file)
    disk = text is None
    if disk:
        text = file.read_bytes().decode()
    overrides = {file: text.encode()}
    if signature is not None:
        overrides[file.with_suffix(".mli")] = signature.encode()
    error = None
    try:
        with project.inspect(overrides, readers) as (root, report, artifacts):
            body = module_api.declarations(file.name, report)
            budget = derive.Budget(limit)
            if machine_types.uses(body):
                program = machine.Module(file.name, report, body)
                try:
                    if companion is None:
                        law = file.with_suffix(".antt")
                        companion = law.read_text() if law.is_file() and not law.is_symlink() else ""
                    error = static(program, budget, companion)
                except Issue as issue:
                    if run and issue.code == "V110":
                        replay(root, file, program, report, artifacts, issue)
                    error = issue
            else:
                lower.render(file.name, body, budget)
    except Issue as issue:
        error = issue
    if disk and file.read_bytes() != overrides[file]:
        raise ValueError("changed source during diagnosis")
    if error and error.path != file.name:
        error = Issue(file.name, START, error.code, error.category,
                      f"Cannot check this file while its signature fails. {error}",
                      dependency=error.record())
    return text, error
