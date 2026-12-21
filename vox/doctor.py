"""Probe tools without running a bootstrap or installing dependencies."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

import policy
import portable
from replay import antt_tools
from capture import OUT


def align_switch(env, compiler):
    """Use the selected compiler's libraries even in a shell on another switch."""
    previous = env.get("OPAM_SWITCH_PREFIX")
    if not previous or not compiler:
        return
    prefix = Path(compiler).parent.parent
    if prefix == Path(previous) or not (prefix / ".opam-switch").is_dir():
        return
    # Dune gives the inherited switch prefix precedence over PATH.
    # Preserve external packages, including an installed Aurox.
    env["OPAM_SWITCH_PREFIX"] = str(prefix)
    env.pop("OPAMSWITCH", None)
    for key in ("CAML_LD_LIBRARY_PATH", "OCAML_TOPLEVEL_PATH", "OCAMLTOP_INCLUDE_PATH",
                "OCAMLPATH", "OCAMLFIND_CONF", "OCAMLLIB", "OCAML_STDLIB_DIR"):
        if key in env:
            paths = [p for p in env[key].split(os.pathsep)
                     if p and not Path(p).is_relative_to(previous)]
            if paths:
                env[key] = os.pathsep.join(paths)
            else:
                del env[key]


def local_settings(output, home, env):
    # A per-build record keeps its previous precedence. The user's
    # default is only for local tools. Never enable remote transport
    # or change PATH from a file in a checkout.
    settings = output / "tools.json"
    if not settings.is_file():
        if any(key in env for key in ("ANTT_CONTAINER", "ANTT", "ANTT_CORE", "ANTT_BIN", "ANTT_SSH")):
            return
        settings = home / ".config/vox/tools.json"
        if not settings.is_file():
            return
    config = json.loads(settings.read_bytes())
    if not isinstance(config, dict):
        raise ValueError(f"expected an object in {settings}")
    if config.get("ANTT_SSH"):
        return
    for key in ("RATTLE", "ANTT_CONTAINER", "ANTT", "ANTT_CORE", "ANTT_BIN", "VOX_SWITCH"):
        if key in config:
            if not isinstance(config[key], str):
                raise ValueError(f"expected a string for {key} in {settings}")
            env.setdefault(key, config[key])


def environment(*, compiler_only=False):
    if not portable.active():
        local_settings(OUT, Path.home(), os.environ)
    paths = []
    compiler = shutil.which("ocamlopt.opt")
    version = subprocess.check_output([compiler, "-version"], text=True).strip() if compiler else ""
    need_build_tools = not compiler_only and not shutil.which("dune")
    if (version != "5.4.0+ox" or need_build_tools or "VOX_SWITCH" in os.environ) and shutil.which("opam"):
        switch = os.environ.get("VOX_SWITCH", "5.4.0+ox")
        opam = subprocess.run(["opam", "var", "--switch", switch, "bin"], text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        if not opam.returncode:
            paths.append(opam.stdout.strip())
    if not compiler_only and not shutil.which("lean"):
        paths.append(str(Path.home() / ".elan/bin"))
    os.environ["PATH"] = os.pathsep.join([*paths, os.environ.get("PATH", "")])
    align_switch(os.environ, shutil.which("ocamlopt.opt"))


def compiler_probe(root):
    """Compile one fixed input to bytecode and native code in a private directory."""
    import compiler_build
    import module_tools

    _, paths, _ = module_tools.native()
    (root / "setup.ml").write_text("let accepted = true\n")
    for command in (["ocamlc.opt", "-I", "+compiler-libs", *compiler_build.LIBRARIES,
                     "-o", "setup.bc", "setup.ml"],
                    ["ocamlrun", "setup.bc"], ["ocamlopt.opt", "-c", "setup.ml"]):
        subprocess.run(command, cwd=root, check=True, text=True, timeout=30,
                       stdin=subprocess.DEVNULL, capture_output=True)
    if not (root / "setup.o").is_file():
        raise ValueError("OxCaml produced no native object")
    return "5.4.0+ox · " + paths["ocamlopt.opt"]


def proof_probe(root):
    """Use the normal library, transport, controls and audit for one known judgement."""
    import replay

    source = b"data Bit : Type 0 where\n  on : Bit\nready : Bit\nready = on\n"
    output, _ = replay.kernel_run(root, source, 2, ["ready"], {})
    statements, _ = policy.checked_claims(output, ["ready"], {})
    if statements != {"ready": '"vox.Bit"'}:
        raise ValueError("unexpected statement in the setup proof")
    return "antt and antt-core · both kernels accepted ready · no axioms"


def editor():
    import diagnostics

    checks = {}
    for name, test in (("OxCaml", compiler_probe), ("AnTT", proof_probe)):
        with tempfile.TemporaryDirectory(prefix="vox-setup-") as temp:
            try:
                checks[name] = dict(ok=True, detail=test(Path(temp)))
            except (OSError, RuntimeError, ValueError, KeyError, diagnostics.Issue,
                    subprocess.SubprocessError) as exc:
                message = getattr(exc, "stderr", None) or str(exc) or "setup check failed"
                if isinstance(message, bytes):
                    message = message.decode(errors="replace")
                checks[name] = dict(ok=False, detail=message.strip())
    return checks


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
    if checkout is None:
        portable.library()
        checks["AnTT library"] = dict(ok=True, detail=policy.RATTLE)
    else:
        probe("Rattle sources", ["git", "-C", checkout, "rev-parse", "--verify",
                                 policy.RATTLE + "^{commit}"], policy.RATTLE)
    probe("AnTT host", [*command, "uname", "-sm"], "Linux x86_64")
    for name, exe in [("antt", front), ("antt-core", core)]:
        probe(name, [*command, "sh", "-ec", 'test -x "$1" && printf "%s" "$1"', "vox", exe], exe)
        if not checks[name]["ok"]:
            checks[name]["detail"] = "expected executable " + exe
    return checks
