"""Non-evaluating top-level function discovery, using OxCaml's own parser."""
from pathlib import Path
import subprocess
import sys
import tempfile

import capture
import diagnostics
import module_build
import project_manifest


def read(file, *, stdin=False):
    if file.suffix != ".ml":
        raise ValueError("provide an OxCaml .ml file")
    source = sys.stdin.buffer.read() if stdin else file.read_bytes()
    # This small reader needs no Dune project, workspace settings, proof
    # assistant or project dependencies. Compile only our own parser.
    with tempfile.TemporaryDirectory(prefix="vox-functions-") as tmp:
        root = Path(tmp)
        program = Path(__file__).with_name("outline.ml")
        (root / program.name).write_bytes(program.read_bytes())
        compiler = module_build.native()
        module_build.compiler_info(compiler)
        env = module_build.environment()
        command = [compiler.with_name("ocamlc.opt"), "-I", "+compiler-libs", "ocamlcommon.cma",
                   program.name, "-o", "functions"]
        subprocess.run(command, check=True, cwd=root, env=env)
        parsed = subprocess.run([root / "functions", file.name], cwd=root, env=env,
                                input=source, capture_output=True)
    if parsed.returncode:
        raise diagnostics.typing(file.name, parsed.stderr.decode(errors="replace"))
    functions = []
    for row in parsed.stdout.decode().splitlines():
        start, stop, name_start, name_stop, name = row.split(" ", 4)
        functions.append(dict(name=name, bytes=[int(start), int(stop)],
                              nameBytes=[int(name_start), int(name_stop)]))
    result = dict(format="vox-functions-1", proof=False, source=capture.digest(source),
                  file=file.name, functions=functions)
    plan = project_manifest.read(file.parent, optional=True)
    if plan:
        result["manifest"] = plan.digest
        target = plan.targets.get(file)
        if target and target.closure:
            result["using"] = [p.file.name for p in target.closure]
    return result
