"""Balanced interleaving for full reads, prepared selectors and store updates."""
from dataclasses import dataclass


@dataclass(frozen=True)
class Case:
    phase: str
    shape: str
    width: int
    side: str
    jobs: int
    mode: str
    runs: int

    @property
    def key(self):
        return f"{self.phase}-{self.shape}-{self.width}-{self.side}-{self.jobs}-{self.mode}"

    def command(self, binaries, measure):
        binary = binaries["released" if self.side in ("plain", "released") else "current"]
        return [binary, measure, self.side, self.phase, self.shape, str(self.jobs),
                self.mode, str(self.width), str(self.runs)]


INLINE = [("direct", 1, "inline"), ("group", 1, "inline")]
PARALLEL = [("group", jobs, mode) for mode in ("pool", "fresh") for jobs in (2, 4, 8)]
RELEASE = [("plain", 1, "inline"), ("released", 1, "inline"), ("released", 8, "pool")]


def groups():
    # Keep repetitions equal within each comparison, including the release.
    single = [*RELEASE, ("first", 1, "inline"), ("ranked", 1, "inline")]
    for phase, shape in [("read", "dense"), ("read", "sparse"), ("read", "hidden"),
                         ("cold", "miss"), ("cold", "sparse")]:
        yield [Case(phase, shape, 1, *variant, 12) for variant in single]

    grouped = [*RELEASE, ("ranked", 1, "inline"), ("reuse", 1, "inline"), *INLINE, *PARALLEL]
    for shape, width in (("dense", 16), ("sparse", 16), ("expired", 16), ("hidden", 64)):
        yield [Case("read", shape, width, *variant, 4) for variant in grouped]
    for shape, width in (("sparse", 16), ("hidden", 64)):
        yield [Case("prepared", shape, width, *variant, 24)
               for variant in [*RELEASE[1:], *INLINE, *PARALLEL]]

    # The VM's HPET makes single-write latency difficult to resolve.
    # Check timer overhead explicitly and time sustained blocks too.
    yield [Case("clock", "sparse", 1, "plain", 1, "inline", 1024)]
    yield [Case("write", "sparse", 1024, side, 1, "inline", 64)
           for side in ("plain", "ranked")]
    for jobs in (1, 2, 4, 8):
        for width, runs in ((1, 384), (512, 192)):
            yield [Case("contention", "sparse", width, side, jobs, "inline", runs)
                   for side in ("plain", "released", "first", "ranked")]


def schedule(rounds):
    if rounds < 2 or rounds % 2:
        raise ValueError("choose a positive even number of paired rounds, at least two")
    for index in range(rounds):
        for group in groups():
            shift = (index // 2) % len(group)
            order = group[shift:] + group[:shift]
            yield from ((index, case) for case in (reversed(order) if index % 2 else order))


def profiles():
    # Concurrent reads and writes use variable numbers of operations. Profile
    # each operation separately on the same fixture, with no competing thread.
    return [case for group in groups() for case in group if case.phase not in ("contention", "clock")]
