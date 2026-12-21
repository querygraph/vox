"""Copy the Linux runtime and accompany it with its corresponding sources."""
import io
from pathlib import Path
import subprocess
import tarfile

from artifacts import SOURCES, archive, pinned

LIBS = ("libc.so.6", "libm.so.6", "libresolv.so.2", "libgcc_s.so.1")
APPLETS = ("awk basename cat cp grep mkdir mktemp mv rm sed sh sha256sum sleep tar uname").split()


def packages(root):
    for url, expected in SOURCES["debian"].items():
        path = root / "deb-13" / Path(url).name
        yield path.name, pinned(path, expected)


def debian(root):
    """Extract only the Linux runtime. No package scripts are executed."""
    keep = {"usr/bin/busybox": "bin/busybox",
            "usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2": "lib64/ld-linux-x86-64.so.2"}
    for name in LIBS:
        keep["usr/lib/x86_64-linux-gnu/" + name] = "lib/x86_64-linux-gnu/" + name
    executables = set(keep.values())
    for name in ("busybox", "libc6"):
        path = "usr/share/doc/" + name + "/copyright"
        keep[path] = path
    result, sources = {}, {}
    for name, data in packages(root):
        if not name.endswith(".deb"):
            sources[name] = data
            continue
        payload = subprocess.check_output(["ar", "p", root / "deb-13" / name, "data.tar.xz"])
        with tarfile.open(fileobj=io.BytesIO(payload)) as deb:
            for member in deb:
                path = member.name.removeprefix("./")
                if path in keep and member.isfile():
                    result[keep[path]] = deb.extractfile(member).read()
    if set(result) != set(keep.values()):
        raise ValueError("Debian runtime is incomplete")
    for leaf, expected in SOURCES["debianNotices"].items():
        name = ("doc/gcc-14-base/copyright" if leaf == "gcc-14-copyright"
                else "common-licenses/" + leaf)
        result["usr/share/" + name] = pinned(root / "deb-13/licenses" / leaf, expected)
    links = {"bin/" + name: "bin/busybox" for name in APPLETS}
    return result, executables, links, archive(sources)
