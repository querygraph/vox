"""Create a reproducible release from previously authenticated inputs."""
import gzip
from hashlib import sha256
import io
import json
from pathlib import Path
import tarfile

HERE = Path(__file__).resolve().parent
SOURCES = json.loads((HERE / "inputs.json").read_bytes())


def digest(data):
    return sha256(data).hexdigest()


def pinned(path, expected):
    data = path.read_bytes()
    if digest(data) != expected:
        raise ValueError(f"wrong SHA-256 for {path}")
    return data


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def archive(files, executables=(), links=None):
    """All paths below the root, no inherited host metadata or extended attributes."""
    result = io.BytesIO()
    links = links or {}
    with tarfile.open(fileobj=result, mode="w") as out:
        for name in [*sorted(files), *sorted(links)]:
            if Path(name).is_absolute() or ".." in Path(name).parts:
                raise ValueError(f"unexpected path {name}")
            entry = tarfile.TarInfo(name)
            if name in links:
                if name in files or links[name] not in files:
                    raise ValueError(f"unexpected link {name}")
                entry.type = tarfile.LNKTYPE
                entry.linkname = links[name]
                entry.mode = 0o755 if entry.linkname in executables else 0o644
                out.addfile(entry)
            else:
                entry.mode = 0o755 if name in executables else 0o644
                data = files[name]
                entry.size = len(data)
                out.addfile(entry, io.BytesIO(data))
    return result.getvalue()


def compress(data):
    result = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=result, mtime=0, compresslevel=6) as stream:
        stream.write(data)
    return result.getvalue()
