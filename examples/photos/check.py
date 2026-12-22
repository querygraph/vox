"""Accept, decline, and run the next frame on the very same pool."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "photos.ml").read_text()
CLAIMS = ["Code.safe_pixels", "Code.safe_inverted", "Code.contract_loop", "Code.entry_direct",
          "Code.contract_frame", "Code.entry_fresh", "Code.contract_next", "Code.entry_reuse"]


def faults(p):
    for name, old, new, code in (
            ("foreign", "reuse workers", "reuse (p : Aurox.Parallel.pool) workers", "V201"),
            ("late", "reuse workers (xs : int iarray)", "reuse (xs : int iarray) workers", "V201"),
            ("alias", "next workers xs", "next (let p = workers in p) xs", "V201"),
            ("changed", "next workers xs", "next workers (Iarray.map succ xs)", "V201"),
            ("weaker", "x <= 255) xs", "x <= 256) xs", "V110"),
            ("off-by-one", "255 - Iarray.get xs i", "254 - Iarray.get xs i", "V110")):
        p.write("bad.ml", SOURCE.replace(old, new))
        p.reject("bad", name, code)


def check(p):
    for name in ("photos.ml", "photos.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = prove(p, "photos", CLAIMS, scheduler=POOL)
    route = result["entryPoints"]["reuse"]
    site = result["parallel"]["calls"]["next"]
    if (site["pool"]["name"] != "pool" or route["pool"]["name"] != "workers"
            or route["pool"]["parameter"] != 0 or route["arguments"] != [1]
            or route["worker"]["name"] != "next" or route["validator"]["name"] != "pixels"
            or "pool" in result["entryPoints"]["fresh"]
            or '"vox.Code.Parallel.Admitted"' not in result["statements"]["Code.entry_reuse"]
            or '"vox.Code.inverted"' not in result["statements"]["Code.entry_reuse"]):
        raise ValueError("the public report lost an input, a capability or a predicate")
    p.edits("photos", "photos", ["photos.ml", "photos.mli", "photos/Code/Entry.antt",
                                  "photos/Code/Parallel.antt", "photos/photos.o", "photos/result.json"])
    compare(p, "photos", ("photos",))
    run(p, "photos", ("photos",), "main", "negative 255 127 0\ninvalid frame\nnegative 0 128 255\n")
    run(p, "photos", ("photos",), "native", "219 frame calls checked\n")
    print("219 public calls passed at 1, 2, 4 and 8.", flush=True)
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-photos-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
