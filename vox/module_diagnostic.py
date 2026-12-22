"""Static module diagnostics, with a separate opt-in native witness run."""
from pathlib import Path
import os
import subprocess
import tempfile

import capture
import data_example
import derive
from diagnostics import Issue, START
import lower
import machine
import data_link
import machine_link
import machine_records
import machine_types
from machine_search import Search
from machine_example import owned_range, publication
import module_api
import module_parts
import module_project
import project_manifest
import project_store
import parallel_runtime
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
        return module_build.Inspector(self.tool, self.inputs, config=self.config, digest=self.digest)

    def validate(self):
        if self.key() != self.identity:
            raise ValueError("changed tools during editor diagnosis")


def literal(value, unit=None):
    if isinstance(value, bool):
        return str(value).lower()
    if type(value) is int:
        return f"({value})"
    if isinstance(value, dict) and "record" in value and unit:
        parts = [f"{unit}.{k} = {literal(x)}" for k, x in value["fields"].items()]
        return "({ " + "; ".join(parts) + " } : " + unit + "." + value["record"] + ")"
    if isinstance(value, dict) and value.get("tag") in ("None", "Some"):
        return "None" if value["tag"] == "None" else f"(Some {literal(value['value'])})"
    if isinstance(value, dict):
        branch = literal(value["default"], unit)
        for cell in value["cells"]:
            branch = f"if i = {cell['index']} then {literal(cell['value'], unit)} else {branch}"
        return f"(Iarray.init {value['length']} (fun i -> {branch}))"
    raise ValueError("unsupported witness value")


def observed_value(outcome):
    if "exception" in outcome:
        return outcome["exception"]
    value = outcome["value"]
    if isinstance(value, dict) and "record" in value:
        return ",".join(str(x).lower() for x in value["fields"].values())
    if isinstance(value, dict) and value.get("tag") in ("None", "Some"):
        if value["tag"] == "None":
            return "None"
        nested = observed_value(dict(value=value["value"]))
        return f"Some ({nested})" if nested.startswith("Some ") else "Some " + nested
    return str(value).lower()


def compare_native(lines, unit, result, call, args, fault):
    # Run both real functions once. Check their lengths and the
    # first differing value as well as the solver's chosen index.
    reference = unit + "." + fault["reference"]
    position = fault["position"]
    lines.extend([
        f"  let show = {printer(result[2])} in",
        f"  let direct = {reference} {' '.join(args)} in",
        f"  let actual = {call} in",
        '  Printf.printf "%d %d\\n" (Iarray.length direct) (Iarray.length actual);',
        '  let rec scan i =',
        '    if i = Iarray.length direct then failwith "no difference";',
        '    let x, y = Iarray.get direct i, Iarray.get actual i in',
        '    if x = y then scan (i + 1) else Printf.printf "%d %s %s\\n" i (show x) (show y) in',
        "  scan 0;",
        f'  Printf.printf "%s\\n%s\\n" (show (Iarray.get direct {position})) (show (Iarray.get actual {position}))'])
    return "\n".join(lines) + "\n"


def printer(ty):
    if machine_types.option(ty):
        payload = printer(ty[2])
        if machine_types.option(ty[2]):
            return ('(function None -> "None" | Some None -> "Some None"'
                    ' | Some v -> "Some (" ^ ' + payload + ' v ^ ")")')
        return '(function None -> "None" | Some v -> "Some " ^ ' + payload + ' v)'
    if ty == machine_types.INT:
        return "string_of_int"
    # As in machine_values.inputs, instantiate a free scalar parameter
    # with bool for this concrete replay only. The proof stays polymorphic.
    if machine_types.scalar(ty):
        return "string_of_bool"
    raise ValueError("unsupported native result")


def probe(unit, function, details, outcome, predicate=None):
    # Generate expressions only for data already validated by the
    # evaluator. Never splice source text or an arbitrary path here.
    lines = ["let () =",
             '  Printf.printf "%d %d\\n" Sys.int_size Sys.max_array_length;']
    args = []
    for i, value in enumerate(details["inputs"]):
        args.append(f"x{i}")
        lines.append(f"  let x{i} = {literal(value, unit)} in")
    if function.get("requires", {}).get("universal"):
        guard = unit + "." + function["requires"]["name"]
        lines.append(f'  Printf.printf "%b\\n" ({guard} {" ".join(args)});')
    fn = unit + "." + function["name"]
    # Scheduling labels belong only to the worker call. Keep the
    # positional names aligned with the buffers in the predicate.
    options = []
    if settings := details.get("settings"):
        options = [f"~{key}:{settings[key]}" for key in ("jobs", "grain") if key in settings]
    passed = " ".join([*options, *args])
    if "pool" in function.get("task", {}):
        call = f"Aurox.Parallel.with_pool (fun pool -> {fn} pool {passed})"
    else:
        call = f"{fn} {passed}"
    result = function["output"]
    fault = details["fault"]
    if fault["kind"] in ("first", "test"):
        # Recompute the requested first match, independently of the library call.
        source = function["body"]["length"]["args"][0]["slot"]
        array = next(x for p, x in zip(function["params"], args) if p.get("slot") == source)
        condition = unit + "." + fault["criterion"]
        op = Search(function["body"]["operation"])
        stop = str(op.stop).lower()
        cell = f"(Iarray.get {array} i)" if op is Search.ITEM else "i"
        hit = stop if op.decision else "Some " + cell
        miss = str(not op.stop).lower() if op.decision else "None"
        lines.extend([
            f'  let show = {printer(result)} in',
            '  let rec first i =',
            f'    if i = Iarray.length {array} then {miss}',
            f'    else if {condition} {passed} i = {stop} then {hit} else first (i + 1) in',
            '  print_endline (show (first 0));',
            f'  print_endline (show ({call}))'])
        return "\n".join(lines) + "\n"
    if fault["kind"] == "difference" and "value" in outcome:
        return compare_native(lines, unit, result, call, args, fault)
    if "position" in fault:
        call = f"Iarray.get ({call}) {fault['position']}"
        result = result[2]
    if predicate:
        # The condition is ghost code at a native call. Run an
        # exported predicate explicitly, even for discarded results.
        # Buffer arguments can only come from the original inputs.
        def argument(v):
            if isinstance(v, dict) and "length" in v:
                return next(x for x, item in zip(args, details["inputs"]) if item is v)
            return literal(v, unit)

        values = " ".join(argument(v) for v in fault["arguments"])
        owner = fault.get("unit", unit)
        lines.append(f'  Printf.printf "%b\\n" ({owner}.{predicate} {values});')
    if fault["kind"] == "overflow":
        # The optimizer can remove discarded arithmetic. Replay the
        # operands separately too, without instrumenting the function.
        op = fault["operator"]
        operand = fault["operand"] if op == "~-" else fault["left"]
        x = f"Sys.opaque_identity {literal(operand)}"
        term = f"-({x})" if op == "~-" else f'{x} {op} {literal(fault["right"])}'
        lines.append(f'  Printf.printf "%d\\n" ({term});')
    if record := machine_records.get(function.get("layouts", {}), result):
        # Use the result type even when a different position's exception
        # prevented the scheduler from publishing a value.
        fields = machine_records.fields(record)
        spec = ",".join("%b" if t == machine_types.BOOL else "%d" for t in fields)
        access = " ".join("result." + unit + "." + k["name"] for k in record["labels"])
        lines.append(f'  try let result = {call} in Printf.printf "{spec}\\n" {access}')
    else:
        lines.append(f"  try print_endline ({printer(result)} ({call}))")
    if outcome.get("exception") == "Assert_failure":
        lines.append('  with Assert_failure _ -> print_endline "Assert_failure"')
    elif outcome.get("exception") == "Division_by_zero":
        lines.append('  with Division_by_zero -> print_endline "Division_by_zero"')
    elif "message" in outcome:
        lines.extend(['  with Invalid_argument s ->',
                      '    print_endline "Invalid_argument";',
                      '    String.iter (fun ch -> Printf.printf "%02x" (Char.code ch)) s;',
                      '    print_newline ()'])
    else:
        lines.append('  with Invalid_argument _ -> print_endline "Invalid_argument"')
    return "\n".join(lines) + "\n"


def run_probe(root, file, report, artifacts, code, libraries=()):
    work = root / "client"
    compiler = Path(report["argv"][0])
    if (capture.digest(compiler.read_bytes()) != report["compiler"]["sha256"]
            or any((work / name).read_bytes() != data for name, data in artifacts.items())):
        raise ValueError("changed compiler or object before witness replay")
    name = "vox_probe"
    units = {Path(f).stem.casefold() for f in artifacts}
    while name in units:
        name += "_other"
    source = work / (name + ".ml")
    source.write_text(code)
    exe = work / (name + ".exe")
    runtime = parallel_runtime.linked(report)
    imports = [Path(library.file).with_suffix(".cmx").name for library in libraries]
    command = [compiler, "-O3", *runtime, *imports, file.with_suffix(".cmx").name, source.name, "-o", exe.name]
    try:
        subprocess.run(command, cwd=work, check=True, capture_output=True, timeout=60, text=True)
        observed = subprocess.run([exe], cwd=work, check=True, capture_output=True, timeout=30,
                                  text=True).stdout.splitlines()
    except subprocess.CalledProcessError as exc:
        raise RuntimeError("native witness replay failed. " + (exc.stderr or str(exc))) from exc
    except subprocess.TimeoutExpired as exc:
        raise TimeoutError("native witness replay timed out") from exc
    return observed


def replay(root, file, program, report, artifacts, issue, max_elements):
    details = issue.detail
    fn, _ = program.functions[details["function"]]
    if not fn.get("public", True):
        raise Issue(file.name, issue.span, "V201", "unsupported",
                    "native replay needs a function exported by the signature")
    # A short symbolic input can represent an array much larger
    # than memory. Bound only the optional allocation and scan.
    size = sum(x["length"] for x in details["inputs"] if isinstance(x, dict) and "length" in x)
    if "task" in fn:
        length = details["inputs"][fn["task"]["lengthParameter"]]["length"]
        # A private fill allocates a mutable array and a full copy.
        size += length * (2 if "storage" in fn["task"] else 1)
        if "ranges" in fn["task"]:
            grain = details.get("settings", {}).get("grain", fn["task"]["grain"])
            size += (length + grain - 1) // grain
        if details["fault"]["kind"] == "difference":
            reference, _ = program.functions[details["fault"]["reference"]]
            size += length * (2 if "storage" in reference["task"] else 1)
    if size > max_elements:
        details["skipped"] = dict(elements=size, limit=max_elements)
        issue.message += f" Native replay needs {size} elements. Raise --max-elements to run it."
        return
    first, outcome, difference = publication(program, fn, details)
    predicate = details["fault"].get("predicate")
    owner = details["fault"].get("unit")
    library = program.units[owner] if owner else program
    if predicate and not library.functions[predicate][0].get("public", True):
        predicate = None
    code = probe(report["unit"], fn, details, outcome, predicate)
    observed = run_probe(root, file, report, artifacts, code, program.units.values())
    target = program.target
    expected = [f"{target['intBits']} {target['arrayLimit']}"]
    universal = fn.get("requires", {}).get("universal")
    if universal:
        expected.append("true")
    if predicate:
        expected.append("false")
    if details["fault"]["kind"] == "overflow":
        expected.append(str(details["fault"]["wrapped"]))
    if difference:
        expected.append(f"{length} {length}")
        a, b = (observed_value(dict(value=difference[k])) for k in ("reference", "worker"))
        expected.append(f"{difference['position']} {a} {b}")
        expected.append(observed_value(dict(value=details["fault"]["expected"])))
    if details["fault"]["kind"] in ("first", "test"):
        expected.append(observed_value(dict(value=details["fault"]["expected"])))
    answer = observed_value(outcome)
    expected.append(answer)
    if "message" in outcome:
        expected.append(bytes(outcome["message"]).hex())
    if observed != expected:
        raise RuntimeError(f"native replay disagrees with the model. Expected {expected}, got {observed}")
    details["native"] = outcome
    if universal:
        guard = fn["requires"]["name"]
        details["nativePrecondition"] = dict(name=guard, value=True)
        issue.message += f" Native {guard} accepted the entire input."
    if details["fault"]["kind"] in ("first", "test"):
        rule = details["fault"]["criterion"]
        details["nativeCriterion"] = dict(name=rule, value=details["fault"]["expected"])
        issue.message += f" Native search returned {answer}. Scanning with {rule} gave {expected[-2]}."
        return
    if difference:
        ref = details["fault"]["reference"]
        details["nativeReference"] = dict(name=ref, value=details["fault"]["expected"])
        details["firstDifference"] = difference
        where = ""
        if "ranges" in fn["task"]:
            owner = owned_range(difference["position"], length, grain)
            details["firstDifferenceRange"] = owner
            where = f" in range [{owner['start']}, {owner['stop']})"
        if details["fault"]["position"] == difference["position"]:
            issue.message += f" Native replay confirmed the first difference at position {difference['position']}."
        else:
            issue.message += (f" Native outputs first differ at position {difference['position']}{where}."
                              f" {ref} returned {a} and {fn['name']} returned {b}.")
        return
    if predicate:
        name = f"{owner}.{predicate}" if owner else predicate
        details["nativePredicate"] = dict(name=name, value=False)
        issue.message += f" Native test {name} returned false."
    if first is not None:
        details["firstFailure"] = first
        if "ranges" in fn["task"]:
            issue.message += f" The first failing range contains slot {first}. No copy is returned."
        elif "storage" in fn["task"]:
            issue.message += f" The loop stops at slot {first} before copying the array."
        else:
            issue.message += f" Sequential publication stops at position {first}."
    issue.message += f" Native call produced {answer}."


def pending_proof(file, d):
    name = d["name"]
    return Issue(file, d["span"], "V303", "manual",
                 f"Run vox prove {file} to check proof_{name} with AnTT.",
                 function=name, goal="Code.Goal_" + name)


def static(program, budget, names):
    # A supplied proof has to be checked by the kernels. Keep looking
    # for concrete problems in this and subsequent functions.
    if isinstance(program, data_link.Library):
        program.code(budget, names)
        return next((pending_proof(program.file, d) for d in derive.marked(program.data)
                     if d["name"] in names), None)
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
            pending = pending_proof(program.file, d)
    return pending


def stale(plan, project, overrides):
    if not plan or project.file not in plan.targets:
        return None
    dest = project_store.latest(plan.folder)
    if dest is None:
        return None
    sources = capture.fingerprint(project.sources(partial=True, overrides=overrides))
    return project_store.changed(plan, project_store.record(dest), project.file, sources)


def diagnose(file, *, text=None, signature=None, companion=None, run=False, limit=4096, readers=None,
             max_elements=1_048_576, overlays=None, plan=None, project=None):
    if readers and run:
        raise ValueError("editor diagnostics cannot request native replay")
    if plan is None and readers is None:
        plan = project_manifest.read(file.parent, optional=True)
    target = plan.targets.get(file) if plan else None
    project = target or project or module_project.Project(file)
    if target:
        project_manifest.check_paths(target)
    disk = text is None
    if disk:
        text = file.read_bytes().decode()
    overrides = dict(overlays or {})
    overrides[file] = text.encode()
    if signature is not None:
        overrides[file.with_suffix(".mli")] = signature.encode()
    if companion is not None:
        overrides[file.with_suffix(".antt")] = companion.encode()
    names = user_program.manual(user_program.companion(file, overrides))
    warning = stale(plan, project, overrides)
    if warning and any(dep not in overrides and not dep.is_file() for library in project.closure
                       for dep in (library.file, library.file.with_suffix(".mli"))):
        return text, warning
    error = None
    try:
        with project.inspect(overrides, readers) as (root, report, artifacts):
            body = module_api.declarations(file.name, report)
            budget = derive.Budget(limit)
            program = machine_link.read(project, report, body)
            combined = isinstance(program, module_parts.Mixed)
            data = program.data if combined else body if not program and not project.closure else None
            if data is not None:
                if combined:
                    program.equations(budget, names)
                    program = program.native
                else:
                    lower.render(file.name, data, budget, manual=names)
                error = next((pending_proof(file.name, d) for d in derive.marked(data)
                              if d["name"] in names), None)
            if program:
                pending = error
                libraries = [program.provider] if program.provider else program.units.values()
                # Explain a broken library before the callers that rely on it.
                for library, unit in zip(project.closure, libraries, strict=True):
                    other = user_program.companion(library.file, overrides)
                    pending = pending or static(unit, budget, user_program.manual(other))
                try:
                    error = static(program, budget, names) or pending
                except Issue as issue:
                    if run and issue.code == "V110":
                        replay(root, file, program, report, artifacts, issue, max_elements)
                    error = issue
            elif project.closure:
                project.preview(report, limit)
            if run and data is not None and (error is None or error.category == "manual"):
                def execute(code):
                    return run_probe(root, file, report, artifacts, code)
                error = data_example.search(file.name, report["unit"], data, execute) or error
    except Issue as issue:
        error = issue
    if disk and file.read_bytes() != overrides[file]:
        raise ValueError("changed source during diagnosis")
    if error and error.path != file.name:
        error = Issue(file.name, START, error.code, error.category,
                      f"Cannot check this file while {error.path} fails. {error}",
                      dependency=error.record())
    if error is None or error.category == "manual":
        return text, warning or error
    return text, error
