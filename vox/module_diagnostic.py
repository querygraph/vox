"""Static module diagnostics, with a separate opt-in native witness run."""
from pathlib import Path
import subprocess

import capture
import derive
from diagnostics import Issue, START
import lower
import machine
import machine_types
import module_api
import module_project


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


def diagnose(file, *, text=None, signature=None, run=False, limit=4096):
    project = module_project.Project(file)
    disk = text is None
    if disk:
        text = file.read_bytes().decode()
    overrides = {file: text.encode()}
    if signature is not None:
        overrides[file.with_suffix(".mli")] = signature.encode()
    error = None
    try:
        with project.inspect(overrides) as (root, report, artifacts):
            body = module_api.declarations(file.name, report)
            budget = derive.Budget(limit)
            if machine_types.uses(body):
                program = machine.Module(file.name, report, body)
                try:
                    program.prove(None, budget)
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
