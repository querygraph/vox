"""Join a selected provider to an ordinary verified client."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


ARGS = ("player.ml", "--using", "timeline.ml")
CLAIMS = ["Code.safe_next", "Code.check_wraps"]
LIBRARY = ["Code.safe_valid", "Code.safe_at_end", "Code.safe_follows", "Code.contract_advance", "keeps_advance"]


def check_scope(p):
    model = p.vox("model", *ARGS)
    proof = p.vox("prove", *ARGS, "--out", "cinema", "-j", p.jobs)
    if (proof["format"] != "vox-machine-graph-1" or proof["claims"] != CLAIMS
            or proof["axioms"] or proof["kernels"] != ["new", "proved"]
            or proof != p.vox("verify", "--module", *ARGS, "cinema")
            or [entry["name"] for entry in proof["libraries"]["Timeline"]["operations"]] != ["valid", "advance"]):
        raise ValueError("incomplete proof of the two modules")
    report = p.vox("check", *ARGS, "-j", p.jobs)
    summary = p.vox("check", *ARGS, "--summary", "-j", p.jobs)
    supplied, = report["libraries"]
    if (supplied["evidence"]["claims"] != LIBRARY or proof["assumes"] != dict(next=["Timeline.advance"],
                                                                               wraps=["Timeline.advance"])
            or proof["relies"] != supplied["evidence"]["offers"]):
        raise ValueError("the caller and its library disagree on the interface")
    for row in (model, report["evidence"], summary["targets"][1]):
        if row.get("selections") != proof["selections"]:
            raise ValueError("different boundaries on the same provider")
    scope = proof["selections"]["Timeline"]
    if (scope["included"] != ["valid", "at_end", "follows", "advance"]
            or [e["name"] for e in scope["exports"] if not e["included"]] != ["display", "trace"]
            or [e["name"] for e in scope["exports"] if e["included"]] != ["valid", "follows", "advance"]):
        raise ValueError("wrong selection or visibility")
    library, = supplied["files"]
    client, = report["files"]
    functions = library["functions"]
    if ([f["name"] for f in functions if not f["public"]] != ["at_end"]
            or [f["name"] for f in functions if not f["claims"]] != ["display", "trace"]
            or len(client["functions"]) != 2 or summary["counts"]["direct"] != 6
            or summary["counts"]["functions"] != 8):
        raise ValueError("the client and its provider need their own coverage")
    print("Two unchecked exports and one private helper identified.", flush=True)


def edits(p):
    p.edits("player", "cinema", ["player.ml", "timeline.ml", "timeline.mli", "cinema/timeline.cmti",
                                 "cinema/timeline.cmi", "cinema/timeline.o", "cinema/player.o",
                                 "cinema/Interface/Of_Timeline.antt",
                                 "cinema/libraries/Timeline/Code.antt", "cinema/native.json", "cinema/result.json"],
            *ARGS[1:])
    record = p.root / "cinema/result.json"
    original = record.read_bytes()
    data = json.loads(original)
    data["selections"]["Timeline"]["exports"][0]["included"] = True
    record.write_text(json.dumps(data))
    p.vox("verify", "--module", *ARGS, "cinema", status=1)
    record.write_bytes(original)
    for name, text, replacement in [
        ("timeline.ml", "frame %d", "frame is %d"),
        ("timeline.mli", "val trace", "(* identity with output *)\nval trace"),
        ("timeline.mli", " [@@vox.ensures follows]", "")]:
        src = (HERE / name).read_text()
        p.write(name, src.replace(text, replacement))
        p.vox("verify", "--module", *ARGS, "cinema", status=1)
        p.write(name, src)
    p.vox("verify", "--module", *ARGS, "cinema")


def failures(p):
    player = (HERE / "player.ml").read_text()
    p.write("player.ml", player + "\nlet log frame = Timeline.trace frame\n")
    fault = p.reject("player", "logger", "V301", *ARGS[1:])
    if "Timeline.trace is exported but outside the proof" not in fault["message"]:
        raise ValueError("expected a diagnostic for the unchecked logger")
    p.write("player.ml", player.replace("Timeline.valid frame last", "frame >= 0"))
    p.reject("player", "unguarded", "V110", *ARGS[1:])
    p.write("player.ml", player)
    spec = (HERE / "timeline.mli").read_text()
    p.write("timeline.mli", spec.replace("val trace : int -> int", "val trace : int -> int [@@vox.law]"))
    issue = p.reject("player", "hidden", "V201", *ARGS[1:])
    if issue["path"] != "timeline.mli" or issue["span"][0][0] != 2:
        raise ValueError("expected an error at the hidden request")
    p.write("timeline.mli", spec)
    implementation = (HERE / "timeline.ml").read_text()
    p.write("timeline.ml", implementation.replace("then 0 else frame + 1", "then 1 else frame + 1"))
    p.reject("player", "wrong", "V110", *ARGS[1:])


def check(p):
    for name in ("timeline.ml", "timeline.mli", "player.ml", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    check_scope(p)
    edits(p)
    p.run_plain(p.root / "cinema", ("timeline", "player"),
                [("main", "frame 5\nframe 0\nno frame\nframe 0\n"),
                 ("native", "66355 frame checks passed\n")])
    failures(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-cinema-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
