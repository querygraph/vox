"""Check eligibility, the duty to test presence and the first result."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


def priority(client):
    # This is deliberately ambiguous to the eye. The first alternative
    # binds b. A false guard skips the entire arm, even if the second
    # alternative would have made the guard true.
    text = """let primary = function
  | Some b, _ | _, Some b when b -> true
  | _ -> false
let both x y = primary (Some x, Some y) = x [@@vox.check]
let backup b = primary (None, Some b) = b [@@vox.check]
"""
    client.write("service.ml", text)
    client.prove("service", "ordered", ["Code.check_both", "Code.check_backup"])
    client.write("overlap.ml", """let () =
  List.iter (fun a ->
    assert (Service.backup a);
    List.iter (fun b -> assert (Service.both a b)) [false; true]) [false; true]
""")
    client.run_plain(client.root / "ordered", ["service"], [("overlap", "")])
    changed = text.replace("Some b, _ | _, Some b", "_, Some b | Some b, _")
    client.write("service.ml", changed)
    client.reject("service", "reordered", "V302")


def obligations(client):
    text = (HERE / "shift.ml").read_text()
    client.write("shift.ml", text)
    client.write("shift.mli", (HERE / "shift.mli").read_text().replace(" [@@vox.law]", ""))
    model = client.vox("model", "shift.ml", "--cases", "10")
    site, = model["callSites"]["select"]
    if (site["name"], site["requires"]) != ("released", "present"):
        raise ValueError("missing guard obligation")
    client.reject("shift", "budget", "V402", "--cases", "9")
    client.write("shift.ml", text.replace("  | Vacant -> None\n  | job", "  | job"))
    issue = client.reject("shift", "unchecked", "V302")
    if "admit₀select" not in issue["message"] or "Vacant" not in issue["message"]:
        raise ValueError(f"expected the call on Vacant, got {issue}")
    client.write("shift.ml", text.replace("when ok -> true", "when not ok -> true"))
    client.reject("shift", "reversed", "V302")
    bad, = client.vox("diagnose", "shift.ml", "--run", status=1)["diagnostics"]
    if bad["code"] != "V110" or bad["data"]["native"] != {"value": False}:
        raise ValueError(f"wrong witness {bad}")
    print("Witness", bad["data"]["call"], flush=True)


def laws(client):
    for name in ("shift.mli", "shift.antt", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, client.root / Path(name).name)
    text = (HERE / "shift.ml").read_text()
    # The presence and eligibility proofs still hold. The first eligible
    # ticket can be lost even though every job is classified correctly.
    last = "(match scan rest with None -> found | Some _ as later -> later)"
    client.write("shift.ml", text.replace("-> found", "-> " + last))
    issue = client.reject("shift", "skip", "V302")
    if issue["path"] != "shift.antt" or "law_scan" not in issue["message"]:
        raise ValueError(f"expected a failed scan law, got {issue}")
    client.write("shift.ml", text)
    client.prove("shift", "checked", ["Code.calls_select", "Code.check_eligible",
                                      "law_select", "law_scan"])
    client.tamper("shift", "checked")
    first = client.vox("build", "shift.ml", "-j", client.jobs)
    again = client.vox("build", "shift.ml", "-j", client.jobs)
    if first["reused"] or not again["reused"]:
        raise ValueError("expected a single fresh build")
    client.run_plain(Path(first["directory"]), ["shift"], [
        ("main", "Next up is Ari\n"),
        ("native", "66430 short queues and two long waits passed\n"),
    ])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-shift-") as tmp:
        client = Project(Path(tmp), sys.argv[1])
        priority(client)
        obligations(client)
        laws(client)
