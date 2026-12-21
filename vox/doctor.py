"""Probe tools without running a bootstrap or installing dependencies."""
import json
import os
from pathlib import Path
import shutil
import subprocess

import policy
from replay import antt_tools
from capture import OUT


def environment():
    # Explicit environment overrides the machine-local record. Both
    # are outside version control. Never evaluate a shell configuration.
    settings = OUT / "tools.json"
    if settings.is_file():
        config = json.loads(settings.read_bytes())
        for key in ("RATTLE", "ANTT_CONTAINER", "ANTT", "ANTT_CORE", "ANTT_BIN", "VOX_SWITCH"):
            if key in config:
                os.environ.setdefault(key, config[key])
    paths = []
    compiler = shutil.which("ocamlopt.opt")
    version = subprocess.check_output([compiler, "-version"], text=True).strip() if compiler else ""
    if (version != "5.4.0+ox" or not shutil.which("dune") or "VOX_SWITCH" in os.environ) and shutil.which("opam"):
        switch = os.environ.get("VOX_SWITCH", "5.4.0+ox")
        opam = subprocess.run(["opam", "var", "--switch", switch, "bin"], text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        if not opam.returncode:
            paths.append(opam.stdout.strip())
    if not shutil.which("lean"):
        paths.append(str(Path.home() / ".elan/bin"))
    os.environ["PATH"] = os.pathsep.join([*paths, os.environ.get("PATH", "")])


def tools(profile):
    checks = {}

    def probe(name, command, expected=""):
        try:
            p = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20)
            detail = (p.stdout or p.stderr).strip()
            ok = p.returncode == 0 and expected in detail
        except (OSError, subprocess.TimeoutExpired) as e:
            ok, detail = False, str(e)
        checks[name] = dict(ok=ok, detail=detail.splitlines()[0] if detail else "unavailable")

    probe("OxCaml", ["ocamlopt.opt", "-version"], "5.4.0+ox")
    probe("Dune", ["dune", "--version"])
    if checks["Dune"]["ok"]:
        parts = checks["Dune"]["detail"].split(".")[:2]
        checks["Dune"]["ok"] = all(x.isdigit() for x in parts) and tuple(map(int, parts)) >= (3, 20)
    for package in ["yojson", "zarith", "compiler-libs.frontend"]:
        probe(package, ["ocamlfind", "query", package])
    if profile == "vox":
        probe("Lean", ["lean", "--version"], policy.LEAN_COMMIT)
        path = shutil.which("leanchecker")
        checks["leanchecker"] = dict(ok=bool(path), detail=path or "missing")
    checkout, command, front, core = antt_tools()
    probe("Rattle sources", ["git", "-C", checkout, "rev-parse", "--verify",
                             policy.RATTLE + "^{commit}"], policy.RATTLE)
    probe("AnTT host", [*command, "uname", "-sm"], "Linux x86_64")
    for name, exe in [("antt", front), ("antt-core", core)]:
        probe(name, [*command, "sh", "-ec", 'test -x "$1" && printf "%s" "$1"', "vox", exe], exe)
        if not checks[name]["ok"]:
            checks[name]["detail"] = "expected executable " + exe
    return checks
