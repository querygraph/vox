"""Check the VSIX command and record fresh, edited and reused proof times."""
from pathlib import Path
import json
import os
import select
import subprocess
import sys
import tempfile
import time
from zipfile import ZipFile

import vox_vsix


def check_example(root, driver, example, jobs):
    source = root / "volume.ml"
    edit = example.replace("then 100 else level", "then 99 else level")
    if edit == example:
        raise ValueError("the volume example no longer has the expected edit")
    request = dict(file=source.name, provider=None, only="limit", jobs=jobs)
    line = json.dumps(request) + "\n"
    timings, keys, modules = {}, {}, {}
    env = dict(os.environ, VOX_OUT=str(root / "driver"))

    def ask(name, text, *, reuse=False, broken=False):
        source.write_text(text)
        begin = time.monotonic()
        worker.stdin.write(line)
        worker.stdin.flush()
        if not select.select([worker.stdout], [], [], 180)[0]:
            raise TimeoutError(f"editor check timed out at {name}")
        report = json.loads(worker.stdout.readline())
        timings[name] = time.monotonic() - begin
        if text != source.read_text():
            raise ValueError("the sample program changed during verification")
        if broken:
            failure, = report["diagnostics"]
            if (report["proof"] is not False or failure["code"] != "V110"
                    or failure["inputs"] != [101] or failure["observed"]["value"] != 99):
                raise ValueError("missing counterexample to the changed example")
            return
        proof = report["evidence"]
        if name == "edited":
            if (report.get("replaySource") != keys["fresh"] or report["key"] == keys["fresh"]
                    or proof["modules"] != modules["fresh"]):
                raise ValueError("the edit should recompile without changing the proof")
        elif "replaySource" in report:
            raise ValueError("unexpected reuse of a session proof")
        keys[name], modules[name] = report["key"], proof["modules"]
        boundary = proof["selections"]["Volume"]
        if (report["proof"] is not True or report["reused"] is not reuse
                or proof["kernels"] != ["new", "proved"] or proof["axioms"]
                or boundary["request"] != "limit"
                or boundary["included"] != ["nonnegative", "correct", "limit"]
                or "Code.contract_limit" not in proof["claims"]):
            raise ValueError("unexpected proof scope or result for " + name)
        return proof["statements"]

    with subprocess.Popen([sys.executable, "-I", driver, "editor"], cwd=root,
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env) as worker:
        try:
            original = ask("fresh", example)
            repeated = ask("repeat", example, reuse=True)
            ask("counterexample", edit, broken=True)
            repaired = ask("repair", example, reuse=True)
            changed = ask("edited", example + "(* Checked again. *)\n")
            if not all(facts == original for facts in (repeated, repaired, changed)):
                raise ValueError("the example changed its statements between checks")
            worker.stdin.close()
            if worker.wait(timeout=15):
                raise RuntimeError("Vox failed while closing the editor session")
        finally:
            if worker.poll() is None:
                worker.terminate()
    return timings


def test_installed(path, expected_driver):
    """Test the local release with its own runtime, reader and offline checker."""
    with tempfile.TemporaryDirectory(prefix="vox-vsix-") as tmp:
        with ZipFile(path) as archive:
            vox_vsix.check(archive, expected_driver)
            if not json.loads(archive.read("extension/package.json")).get("voxBundle"):
                raise ValueError("expected a VSIX with the private runtime and Docker image")
            archive.extractall(tmp)
        output = subprocess.check_output(["node", vox_vsix.HERE / "test/portable.js",
                                          Path(tmp) / "extension"], text=True, timeout=420)
    return json.loads(output)


def test_package(path, expected_driver, jobs=2):
    # Only execute our locally built command after comparing every source
    # and tool byte. The release download comparison never executes a VSIX.
    with tempfile.TemporaryDirectory(prefix="vox-editor-") as tmp:
        root = Path(tmp)
        with ZipFile(path) as archive:
            vox_vsix.check(archive, expected_driver)
            driver = root / "vox"
            driver.write_bytes(archive.read("extension/bin/vox"))
            example = archive.read("extension/example/volume.ml").decode()
        return check_example(root, driver, example, jobs)


if __name__ == "__main__":
    from capture import OUT

    path = vox_vsix.OUTPUT / vox_vsix.filename()
    run = test_installed if "--portable" in sys.argv else test_package
    print(json.dumps(run(path, OUT / "distribution/aurox/vox"), sort_keys=True))
