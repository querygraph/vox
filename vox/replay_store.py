"""Reuse a kernel run whose generated files are identical, byte for byte.

A private edit to a library still recompiles its callers. Their AnTT
usually stays the same, so both kernels have already checked it. The
caller of this module audits a stored log exactly like a new one.
"""
from dataclasses import dataclass
import json

import capture

FORMAT = "vox-replay-1"


@dataclass(frozen=True)
class Replay:
    origin: str
    files: dict
    output: str
    library: str

    def stage(self, folder):
        capture.write_snapshot(folder, self.files)
        (folder / "log").write_bytes(self.output.encode())
        return self.output, self.library


class Attempt:
    """Nothing is stored until the whole build has been audited."""

    def __init__(self, root, key):
        self.folder = root / "replays"
        self.origin = capture.identity(key)
        self.tools = {name: key[name] for name in ("driver", "policy", "rattle", "toolchain")}
        self.prior = self.candidate = None

    def request(self, files, claims):
        return dict(format=FORMAT, tools=self.tools, files=capture.fingerprint(files), claims=list(claims))

    def lookup(self, files, claims):
        request = self.request(files, claims)
        path = self.folder / (capture.identity(request) + ".json")
        if self.folder.is_symlink() or path.is_symlink():
            raise ValueError("unexpected link in the local replay store")
        if not path.is_file():
            return None
        saved = json.loads(path.read_bytes())
        if (set(saved) != {"request", "origin", "log", "output", "library"} or saved["request"] != request
                or capture.digest(saved["output"].encode()) != saved["log"]):
            raise ValueError("changed record in the local replay store")
        # A build that lost its own evidence needs a new proof.
        if saved["origin"] == self.origin:
            return None
        self.prior = Replay(saved["origin"], files, saved["output"], saved["library"])
        return self.prior

    def remember(self, files, claims, output, library):
        self.candidate = dict(request=self.request(files, claims), origin=self.origin,
                              log=capture.digest(output.encode()), output=output, library=library)

    def commit(self):
        if self.candidate:
            self.folder.mkdir(exist_ok=True)
            capture.publish(self.folder / (capture.identity(self.candidate["request"]) + ".json"), self.candidate)
