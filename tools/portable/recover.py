"""Recover the reviewed payloads from downloads without executing downloaded code."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import tempfile
from zipfile import ZipFile


def recover(extension, sources, output):
    pins = json.loads((Path(__file__).resolve().parents[2] / "vox/portable.json").read_bytes())["files"]
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(extension) as archive, tempfile.TemporaryDirectory(dir=output.parent) as temp:
        for name, pin in pins.items():
            if name == "vox-antt-debian-sources.tar":
                if sources.stat().st_size != pin["size"]:
                    raise ValueError("unexpected size of " + name)
                data = sources.read_bytes()
            else:
                path = "extension/runtime/" + name
                if archive.namelist().count(path) != 1 or archive.getinfo(path).file_size != pin["size"]:
                    raise ValueError("unexpected VSIX entry " + name)
                data = archive.read(path)
            if sha256(data).hexdigest() != pin["sha256"]:
                raise ValueError("wrong digest for " + name)
            (Path(temp) / name).write_bytes(data)
        output.mkdir(exist_ok=True)
        for name in pins:
            (Path(temp) / name).replace(output / name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("extension", type=Path)
    parser.add_argument("sources", type=Path)
    parser.add_argument("output", type=Path)
    recover(**vars(parser.parse_args()))
