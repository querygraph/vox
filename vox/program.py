"""Validate straight-line protocol sites emitted by the typed recognizers."""
from pathlib import Path
import re


def sites(fragment, datatype, part):
    # Only nullary constructors in the reviewed datatype may cross from
    # JSON to AnTT syntax. Arity, ordering and completeness are rechecked
    # by the indexed code type in the prover.
    module = Path(__file__).parent / "proofs" / (fragment + ".antt")
    _, mark, body = module.read_text().partition(f"data {datatype} : Type 0 where\n")
    if not mark:
        raise ValueError(f"missing protocol type {datatype}")
    allowed = set(re.findall(r"^  ([A-Za-z]+) : " + datatype + "$",
                             body.partition("\n\n")[0], re.MULTILINE))
    ops = []
    for item in part["events"]:
        if item["op"] not in allowed:
            raise ValueError(f"unknown {datatype} at {item['span']}")
        ops.append(item["op"])
    if not ops:
        raise ValueError(f"no {datatype} sites")
    return ops


def range_protocols(adapter):
    return {section: sites("Adapters", "ScheduleOp", adapter["scheduler"][section])
            for section in ("ranges", "fresh", "pooled")}


def protocols(capture):
    programs = {}
    if "pool" in capture:
        for section in ("dispatcher", "adapter"):
            programs[section] = sites("Pool", "PoolOp", capture["pool"][section])
    if "reader" in capture:
        for section in ("copy", "source", "decoder", "driver"):
            programs[section] = sites("Reader", "ReadOp", capture["reader"]["stream"][section])
    if "aurox" in capture:
        app = capture["aurox"]
        programs.update(range_protocols(app["scheduler"]))
        for section in ("histogram", "reuse"):
            programs[section] = sites("Histogram", "CountOp", app["client"][section])
        programs["selection"] = sites("Selection", "SelectOp", app["ordered"]["selection"])
    if "recall" in capture:
        for section in ("decision", "search"):
            programs[section] = sites("Recall", "RecallOp",
                                      capture["recall"]["client"]["recall"][section])
    return programs
