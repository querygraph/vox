"""Use the same input units and require the same proofs in both timing drivers."""
from dataclasses import dataclass, replace
from pathlib import Path

from contracts import init


@dataclass(frozen=True)
class Program:
    folder: Path
    units: tuple
    claims: list
    driver: str
    expected: list
    arguments_at_run: tuple = ()
    runtime: tuple = ()

    def arguments(self, root):
        client = root / (self.units[-1] + ".ml")
        if len(self.units) == 1:
            return [client]
        return [client, "--using", root / (self.units[0] + ".ml")]


FOREST = Program(Path("examples/programs"), ("shapes",), ["law_mirror", "law_rightmost"],
                 "forest.ml", [1024, 8])
CIRCUIT = Program(Path("examples/circuit"), ("polarity", "circuit"),
                  ["Link.Provider.law_convert", "Proof.law_restored", "Link.linked_restored"],
                  "routes.ml", [32768, 14])
CURSOR = Program(Path("examples/bounds"), ("cursor",),
                 ["Code.safe_advance", "Code.safe_retreat", "Code.check_forward",
                  "Code.safe_next", "Code.safe_cycle", "Code.safe_previous",
                  "Code.check_reversible", "law_advance"], "positions.ml", [262144, 128], ("1",))
GROUPED = replace(CURSOR, expected=[1024, 128], arguments_at_run=("256",))

SAMPLES = Program(Path("examples/parallel"), ("samples",),
                  ["Code.safe_raise_one", "Code.safe_adjust", "Code.check_monotone",
                   "Code.safe_peaks", "Code.safe_accept", "Code.safe_copy", "law_copy",
                   *("Code.Parallel." + n for n in init.claims)],
                  "readings.ml", [262144, 0], ("0",), ("aurox", "aurox__Parallel"))
INVALID = replace(SAMPLES, expected=[262144, 1], arguments_at_run=("1",))

BUILDS = {"circuit": CIRCUIT, "cursor": CURSOR, "samples": SAMPLES}
WORKLOADS = {"forest": FOREST, "inverting": CIRCUIT, "straight": CIRCUIT,
             "cursor": CURSOR, "grouped": GROUPED, "samples": SAMPLES, "invalid": INVALID}
