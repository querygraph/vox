"""Exercise the VSIX with VS Code in a clean, temporary user profile."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent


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
        workspace = profile / "Vox example"
        workspace.mkdir()
        command = [*launch, "--user-data-dir=" + str(profile / "user"),
                   "--extensions-dir=" + str(profile / "extensions"),
                   "--disable-extensions", "--disable-workspace-trust", "--disable-gpu",
                   "--skip-welcome", "--skip-release-notes", "--disable-telemetry",
                   "--extensionDevelopmentPath=" + str(profile / "extension"),
                   "--extensionTestsPath=" + str(HERE / "test/extension.js"),
                   str(workspace)]
        subprocess.run(command, check=True, timeout=420)
        if not (workspace / "success").exists():
            raise RuntimeError("The extension tests did not finish.")


if __name__ == "__main__":
    main()
