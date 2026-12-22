"""Exercise the VSIX with VS Code in a clean, temporary user profile."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent


def isolated(profile):
    """For a bundled VSIX test, forbid accidental use of this developer's tools."""
    env = {k: v for k, v in os.environ.items() if not k.startswith(("ANTT", "VOX_", "RATTLE"))}
    directory = profile / "user/User"
    directory.mkdir(parents=True)
    closed = profile / "unavailable"
    closed.mkdir()
    for name in ("python3", "python", "git", "cargo", "lean", "leanchecker", "ssh", "antt", "antt-core",
                 "dune", "ocamlfind"):
        if os.environ.get("VOX_TEST_TYPESEC") and name in {"dune", "ocamlfind"}:
            env["VOX_TEST_TYPESEC"] = "1"
            continue
        blocker = closed / name
        blocker.write_text('#!/bin/sh\necho "$0" >> "${0%/*}/../unexpected"\nexit 98\n')
        blocker.chmod(0o700)
    tools = profile / "tools.json"
    tools.write_text(json.dumps(dict(binDirectories=[str(closed)], RATTLE=str(profile / "missing"))))
    (directory / "settings.json").write_text(json.dumps({"vox.toolsFile": str(tools),
                                                            "update.mode": "none",
                                                            "extensions.autoCheckUpdates": False}))
    return env


def main():
    code = os.environ.get("CODE") or shutil.which("code")
    if not code:
        raise SystemExit("Set CODE to the VS Code command line executable.")
    # The CLI can detach before the extension host has even opened.
    binary = Path(code).resolve()
    app = next((d for d in binary.parents if d.name == "Contents" and
                d.parent.suffix == ".app" and (d / "Info.plist").is_file()), None)
    if app:
        name = subprocess.check_output(["/usr/bin/plutil", "-extract", "CFBundleExecutable",
                                        "raw", "-o", "-", app / "Info.plist"], text=True).strip()
        launch = [app / "MacOS" / name]
    else:
        launch = [code, "--wait"]
    version = json.loads((HERE / "package.json").read_text())["version"]
    vsix = HERE.parents[1] / f"_build/vscode/vox-{version}.vsix"
    with tempfile.TemporaryDirectory(prefix="Vox editor ") as temp:
        profile = Path(temp).resolve()
        with ZipFile(vsix) as archive:
            archive.extractall(profile)
            bundled = json.loads(archive.read("extension/package.json")).get("voxBundle")
        workspace = profile / "Vox example"
        workspace.mkdir()
        command = [*launch, "--user-data-dir=" + str(profile / "user"),
                   "--extensions-dir=" + str(profile / "extensions"),
                   "--disable-extensions", "--disable-workspace-trust", "--disable-gpu",
                   "--skip-welcome", "--skip-release-notes", "--disable-telemetry",
                   "--extensionDevelopmentPath=" + str(profile / "extension"),
                   "--extensionTestsPath=" + str(HERE / "test/extension.js"),
                   str(workspace)]
        env = isolated(profile) if bundled and not os.environ.get("VOX_TEST_EXTERNAL") else None
        subprocess.run(command, check=True, timeout=1080 if os.environ.get("VOX_TEST_TYPESEC") else 420, env=env)
        if env:
            if (profile / "unexpected").exists():
                raise RuntimeError("Invoked external tools " + (profile / "unexpected").read_text())
            cache = profile / "user/User/globalStorage/querygraph.vox/runtimes"
            if not list(cache.glob("*/bin/python3.13")):
                raise RuntimeError("Missing the private Vox interpreter")
            print("Used private interpreter and pinned Docker image")
        if not (workspace / "success").exists():
            raise RuntimeError("The extension tests did not finish.")


if __name__ == "__main__":
    main()
