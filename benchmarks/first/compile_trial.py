"""Build independent trial binaries from a release and checked development units."""
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path("benchmarks/first")
VAULT = Path("examples/typesec/vault")

# Load the same linker and archive checks used by make vox-vault.
sys.path.insert(0, str(VAULT.resolve()))
import check as vault
from capture import digest, fingerprint

VERSIONS = {"aurox": "0.3.0", "typesec": "1.1.0", "typesec.memory": "1.1.0", "typesec.vox": "1.1.0"}
METER = Path("vox/bench/native.ml")


def inputs():
    sources = [HERE / file for file in ("clock.c", "timing.ml", "ground.ml", "current.ml",
                                       "released.ml", "trial.ml", "workloads.py", "measure.py",
                                       "compile_trial.py")]
    sources.extend(VAULT / file for file in ("fixture.ml", "check.py", "ranked_store.ml",
                                             "batch_vault.ml", "vault_adapter.ml"))
    sources.extend([METER, Path("vox/bench/trials.py"), Path("vox/bench/systems.py")])
    return fingerprint({p: p.read_bytes() for p in sources})


def installed():
    packages = {}
    for name, expected in VERSIONS.items():
        version, path = subprocess.check_output(
            ["ocamlfind", "query", "-format", "%v %d", name], text=True).strip().split(" ", 1)
        if version != expected:
            raise ValueError(f"expected {name} {expected}, found {version}")
        archives = {p.name: digest(p.read_bytes()) for p in Path(path).glob("*.a")}
        if not archives:
            raise ValueError("missing native library " + name)
        packages[name] = dict(version=version, archives=archives)
    return packages


def build(work, evidence=None):
    package = installed()
    bundle = vault.checked_bundle(evidence)
    template = work / "shared"
    template.mkdir()
    meter = METER.read_bytes()
    (template / "meter.ml").write_bytes(
        meter[meter.index(b"let allocations run ="):meter.index(b"let measure run runs =")])
    common = [HERE / "clock.c", HERE / "timing.ml", template / "meter.ml",
              VAULT / "fixture.ml", HERE / "ground.ml"]
    binaries = {}
    for name in ("released", "current"):
        target = work / name
        target.mkdir()
        engine = template / "engine.ml"
        shutil.copyfile(HERE / (name + ".ml"), engine)
        sources = [*common, engine, HERE / "trial.ml"]
        if name == "current":
            modules = [VAULT / file for file in ("vault_adapter.ml", "ranked_store.ml", "batch_vault.ml")]
            sources[0:0] = modules
            binaries[name] = vault.link(target, bundle, sources, "trial")
        else:
            for source in sources:
                shutil.copyfile(source, target / source.name)
            subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "unix,typesec.vox",
                            "-linkpkg", *(p.name for p in sources), "-o", "trial"], cwd=target, check=True)
            binaries[name] = target / "trial"
    identity = dict(packages=package, evidence=bundle.name, sources=inputs(),
                    executables={k: digest(path.read_bytes()) for k, path in binaries.items()})
    return binaries, identity
