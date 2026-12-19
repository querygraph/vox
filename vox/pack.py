"""Prepare a standalone Aurox Dune package including a portable vox driver."""
import os
from pathlib import Path
import shutil
import tempfile
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from capture import OUT, inputs, write_snapshot
import policy


def package():
    policy.reviewed()
    source = inputs()
    stage = OUT / "distribution"
    stage.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=stage) as d:
        client = Path(d) / "aurox"
        write_snapshot(client, {p.relative_to("aurox"): b for p, b in source.items()
                               if p.parent == Path("aurox")})
        shutil.copy("aurox/README.md", client)
        shutil.copy("LICENSE", client)
        command = client / "vox"
        command.write_bytes(b"#!/usr/bin/env python3\n")
        with ZipFile(command, "a") as archive:
            def add(path, data):
                archive.writestr(ZipInfo(path), data, compress_type=ZIP_DEFLATED)
            add("__main__.py", source[Path("aurox/vox")])
            for p, data in sorted(source.items()):
                add("source/" + p.as_posix(), data)
        command.chmod(0o755)
        # Preserve previous output if packaging fails. Replace only
        # files that the package owns, including materialized parallel.ml.
        dest = stage / "aurox"
        dest.mkdir(exist_ok=True)
        for path in client.iterdir():
            os.replace(path, dest / path.name)
        print(dest)


if __name__ == "__main__":
    package()
