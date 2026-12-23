"""Copy the editor core that Vox shares with Rox, and record what was copied.

The core lives in the Rox repository. Change it there. core.json names
the revision and the hash of each file. The editor tests compare them.
"""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess

HERE = Path(__file__).resolve().parents[1] / "editors/vscode"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rox", type=Path, help="a Rox checkout without local changes to the core")
    source = parser.parse_args().rox / "editors/core"

    def git(*args):
        return subprocess.check_output(["git", "-C", source, *args], text=True).strip()

    if git("status", "--porcelain", "--", "."):
        raise SystemExit("commit the core in Rox first")
    copy = HERE / "core"
    copy.mkdir(exist_ok=True)
    for old in copy.glob("*.js"):
        old.unlink()
    files = {}
    for path in sorted(source.glob("*.js")):
        data = path.read_bytes()
        (copy / path.name).write_bytes(data)
        files[path.name] = sha256(data).hexdigest()
    record = dict(revision=git("log", "-1", "--format=%H", "--", "."), files=files)
    (HERE / "core.json").write_text(json.dumps(record, indent=2) + "\n")
    print("Copied", len(files), "files from", record["revision"])


if __name__ == "__main__":
    main()
