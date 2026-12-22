"""Keep one successful AnTT run in memory for an editor connection."""
from dataclasses import dataclass

import capture


def environment(key):
    """Only implementation bytes may differ. Even the names of those files stay fixed."""
    if not key.get("only"):
        raise ValueError("expected a selected function")
    sources = {name: None if name.endswith(".ml") else digest for name, digest in key["sources"].items()}
    return capture.identity(dict(key, sources=sources))


@dataclass(frozen=True)
class Replay:
    origin: str
    environment: str
    files: tuple
    claims: tuple
    output: str
    library: str

    def stage(self, folder):
        capture.write_snapshot(folder, dict(self.files))
        (folder / "log").write_bytes(self.output.encode())
        return self.output, self.library


class Attempt:
    """Uncommitted until publication, audit and the selection's rules all succeed."""

    def __init__(self, key, previous):
        self.origin = capture.identity(key)
        self.environment = environment(key)
        self.previous = previous
        self.candidate = None

    def lookup(self, files, claims):
        prior = self.previous
        if (prior and prior.origin != self.origin and self.environment == prior.environment
                and tuple(claims) == prior.claims
                and tuple(files.items()) == prior.files):
            self.candidate = prior
            return prior
        return None

    def remember(self, files, claims, output, library):
        self.candidate = Replay(self.origin, self.environment, tuple(files.items()),
                                tuple(claims), output, library)

    def accept(self, report):
        if not self.candidate or report["key"] != self.origin or not report["proof"] or report["reused"]:
            raise ValueError("editor proof and replay request disagree")
        proof = report["evidence"]
        run = self.candidate
        if (capture.digest(run.output.encode()) != proof["log"] or run.library != proof["library"]
                or tuple(proof["claims"]) != run.claims or proof["kernels"] != ["new", "proved"]
                or proof["axioms"]):
            raise ValueError("editor replay differs from the audited proof")
        if run is self.previous:
            report["replaySource"] = run.origin
        return run
