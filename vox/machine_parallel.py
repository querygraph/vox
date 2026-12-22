"""Lower a typed Parallel.init and audit the scheduler it uses."""
from pathlib import Path
import re

import contracts
import data_map
import lower
import machine_pool
from machine_ir import visit
from machine_types import POSITION
from machine_search import Search
import parallel_runtime
import policy
import replay

ROOT = Path(__file__).parent
CLAIMS = {"Code.Parallel." + name: name for name in contracts.init.claims}
POOLED = {"Code.Parallel." + name: name for name in contracts.pool.claims}
RANGES = {"Code.Parallel." + name: name for name in contracts.ranges.claims}
IMPORTS = """pub mod Checked
pub mod Parallel
from std.List use [], ◌∷◌
from std.Nat use suc as suc₀, suc-le-suc, zero-le, ℕ, ◌+◌

abbrev twice₀ : ℕ → ℕ
twice₀ x = x + x"""


def claims(sites):
    if not sites:
        return {}
    if any("ranges" in site for site in sites):
        return RANGES
    return POOLED if any("pool" in site for site in sites) else CLAIMS


def support(file, report, sites, *, admissions=False):
    if not sites:
        # A selection still compiles and links the complete file. An
        # unselected worker contributes no scheduler theorem or call.
        if "parallel" in report and not report.get("selection", {}).get("outside"):
            raise ValueError("the imported scheduler has no checked call")
        return {}
    init = parallel_runtime.validate(file, report, sites)
    # Only visibility changes. These types occur in the caller's
    # contract and must be accessible in an authored proof.
    ranges = any("ranges" in site for site in sites)
    pooled = ranges or any("pool" in site for site in sites)
    exposed = [b"Phase", b"Trace", b"Outcome", b"Slot", b"FailureTree"]
    if pooled:
        exposed.append(b"Reports")
    for name in exposed:
        declaration = b"\ndata " + name + b" "
        if init.count(declaration) != 1:
            raise ValueError("unexpected scheduler declaration " + name.decode())
        init = init.replace(declaration, b"\npub data " + name + b" ")
    header, body = (ROOT / "parallel.in").read_bytes().split(b"\n\n", 1)
    # Keep the extra constructor, observation and proof together.
    # A fresh-only module needs no mailbox definitions or assumptions.
    body, n = re.subn(rb"-- BEGIN POOLED\n(.*?)-- END POOLED\n",
                      lambda part: part[1] if pooled else b"", body, flags=re.S)
    if n != 3:
        raise ValueError("expected three pooled scheduler clauses")
    if admissions:
        header += b"\nuse vox.Code.Guard\nuse vox.Code.Entry"
        body += b"\n" + (ROOT / "admission.in").read_bytes()
    if ranges:
        use, proof = (ROOT / "slices.in").read_bytes().split(b"\n\n", 1)
        header += b"\n" + use
        body += b"\n" + proof
    if any(map(machine_pool.configured, sites)):
        header += b"\nfrom std.Int use negsuc"
        body += b"\n" + (ROOT / "settings.in").read_bytes()
        if admissions:
            body += b"\n" + (ROOT / "scheduled.in").read_bytes()
        if any("ranges" in s and machine_pool.configured(s) for s in sites):
            body += b"\n" + (ROOT / "slice_settings.in").read_bytes()
    if any("mapping" in site for site in sites):
        body += b"\n" + (ROOT / "mapping.in").read_bytes()
    return {"Code/Checked.antt": (ROOT / "checked.in").read_bytes(),
            "Code/Parallel.antt": header + b"\n" + init + b"\n" + body}


def audit(statements, claims=CLAIMS):
    # Relocate the reviewed statements into the generated namespace.
    # A reference to a different module with the same basename fails.
    reviewed = policy.reviewed()["statements"]["antt"]
    for claim, name in claims.items():
        expected = reviewed[name].replace('"vox.', '"vox.Code.Parallel.')
        if statements.get(claim) != expected:
            raise ValueError(f"unreviewed scheduler statement {claim}")


def call(fn, body):
    """Summarize the closed set of inputs for each array traversal."""
    e = body.source
    source, callback = body.args[0], body.args[-1]
    reads, failures = set(), []
    for node in visit(callback):
        if node.op == "var":
            reads.add(node.atom)
        if node.op == "failure":
            failures.append(dict(span=node.source["span"], message=list(node.atom)))
    length = next(i for i, p in enumerate(fn["params"]) if p.get("slot") == source.atom)
    captures = []
    for index, p in enumerate(fn["params"]):
        if p.get("slot") in reads:
            captures.append(dict(parameter=index, name=p["name"], type=p["type"]))
    call = dict(declaration=e["uid"], span=e["span"], lengthParameter=length,
                captures=captures, failures=failures, requiresTrue=bool(fn["check"]))
    if "storage" in e:
        call.update(storage=e["storage"], initial=e["initial"])
        if "ranges" in e:
            return dict(call, operation="Aurox.Scheduler.map", ranges=e["ranges"],
                        jobs=e["jobs"], grain=e["grain"], **({"pool": e["pool"]} if "pool" in e else {}))
        return dict(call, operation="Array.set")
    if e["op"] == "fold" and "cell" in e:
        return dict(call, operation="for", cell=e["cell"])
    if e["op"] in ("tabulate", "fold", "search"):
        return dict(call, operation=e["operation"])
    if "pool" in e:
        call["pool"] = e["pool"]
    if callback.op == "mapped":
        call["mapping"] = callback.atom
    return dict(call, operation="Aurox.Parallel.init", jobs=e["jobs"], grain=e["grain"])


def contract(functions, selected):
    extra, calls, direct, folds, searches = {}, {}, {}, {}, {}
    for name, (d, body) in functions.items():
        if body.op == "search":
            searches[name] = call(d, body)
        if body.op == "fold":
            folds[name] = call(d, body)
        if "task" not in d:
            continue
        if d["body"]["op"] == "tabulate" and "ranges" not in d["body"]:
            direct[name] = d["task"]
        else:
            calls[name] = machine_pool.public(d["task"])
    if searches:
        assumptions = [
            "immutable inputs with stable contents, including any shared aliases",
            "successful allocation and no asynchronous cancellation",
        ]
        used = {Search(s["operation"]) for s in searches.values()}
        assumptions.extend(s.assumption() for s in Search if s in used)
        extra["searches"] = dict(calls=searches, assumptions=assumptions)
    if folds:
        assumptions = [
            "immutable inputs with stable contents, including any shared aliases",
            "successful allocation and no asynchronous cancellation",
        ]
        if any("cell" in f for f in folds.values()):
            assumptions.append("a fresh int ref is private and the for loop visits its inclusive range in order")
        if any("cell" not in f for f in folds.values()):
            assumptions.append("Iarray.fold_left returns the seed on empty input and threads each result in increasing index order")
        extra["folds"] = dict(calls=folds, assumptions=assumptions)
    if direct:
        assumptions = [
            "immutable inputs with stable contents, including any shared aliases",
            "successful allocation and no asynchronous cancellation",
        ]
        if any("storage" in c for c in direct.values()):
            assumptions.extend([
                "Array.make allocates private storage and Array.set changes only its named slot",
                "the for loop visits its inclusive range in order and Iarray.of_array copies the final contents",
            ])
        if any("storage" not in c for c in direct.values()):
            assumptions.append("Iarray.init, map and mapi return one callback value at each corresponding index")
        extra["traversals"] = dict(calls=direct, assumptions=assumptions)
    if not calls:
        return extra
    assumptions = [
        "immutable inputs with stable contents, including any shared aliases",
        "successful allocation and domain creation, with a valid runtime capacity",
        "linearizable cursor increments and visibility at join",
        *contracts.SLOT_ASSUMPTIONS,
        "terminating workers, no asynchronous cancellation",
        "execution follows the checked protocol and projects to per-position traces",
        "only values or the first exception are observable, excluding timing and backtraces",
    ]
    if selected is RANGES:
        assumptions.extend([
            "Array.make creates fresh private storage and writes to distinct slots do not interfere",
            "a completed range executes each iteration of its inclusive for loop once",
            "worker stores project to the checked interleaving and Iarray.of_array copies the joined contents",
        ])
    if any("pool" in c for c in calls.values()):
        assumptions.extend([
            "a live pool inside with_pool, one active batch on its owning coordinator",
            "mutex release/acquire visibility and atomic condition waits",
            "one worker report per return, projected onto the checked mailbox transitions",
        ])
    extra["parallel"] = dict(calls=calls, scheduler=list(selected), assumptions=assumptions,
                             runtime=parallel_runtime.link(selected is RANGES))
    return extra


def law_name(*, dynamic=False, direct=False, fill=False, slices=False):
    """Use the same theorem in generated goals and the manual claim audit."""
    if slices:
        return "Parallel.AllSlices" if dynamic else "Parallel.Slices"
    if fill:
        return "Fill.Verified"
    if direct:
        return "Direct.Verified"
    return "Parallel.AllSettings" if dynamic else "Parallel.Verified"


def law(end, function, **settings):
    # A mention in the property cannot identify the compiled
    # program. Skip exactly one top-level type argument.
    head = f'"vox.Code.{law_name(**settings)}" '
    if not end.startswith(head):
        return False
    tail = end[len(head):]
    depth = 0
    for token in re.finditer(r'"[^"]*"|[(){} ]', tail):
        if token[0] in ("(", "{"):
            depth += 1
        elif token[0] in (")", "}"):
            depth -= 1
        elif token[0] == " " and depth == 0:
            return tail[token.end():].startswith(f'("vox.Code.{function}" ')
    return False


def number(n):
    return replay.numeral(n).replace("twiceNat", "twice₀").replace("zero", "zero₀").replace("suc", "suc₀")


def positive(n):
    # Expose the successor so zero < n follows by construction
    # without expanding a large binary numeral.
    return f"(suc₀ {number(n - 1)})"


def failure(index, message):
    words = " ∷ ".join([*map(number, message), "[]"])
    return f"(Parallel.failure {index} ({words}))"


def run(name):
    return "run₀_" + name


def plan(body, render):
    e = body.source
    position = e["index"]
    binder = lower.indexed("x", position["slot"]) if position["op"] == "bind" else POSITION
    source, reply = body.args
    buffer = lower.indexed("x", source.atom)
    length = buffer + ".0"
    if reply.op == "mapped":
        callback = f"(Parallel.mapAt {data_map.term(reply.atom)} {buffer})"
    else:
        callback = f"(λ {binder}. {render(reply, 'Checked', binder)})"
    if e["op"] == "search":
        search = Search(e["operation"])
        test = lower.product([buffer if search is Search.ITEM else length, callback])
        return lower.product([str(search.stop).lower(), test]) if search.decision else test
    if e["op"] == "tabulate" or machine_pool.configured(e):
        return lower.product([length, callback])
    return lower.product([length, positive(e["jobs"]), positive(e["grain"]), callback])
