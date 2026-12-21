"""One private reader for the misses of a single project invocation."""
from contextlib import contextmanager
import json
from pathlib import Path
import subprocess
import tempfile
from threading import Lock

import capture
import module_build


class ProjectReader(module_build.Inspector):
    def __init__(self, tool, inputs):
        super().__init__(tool, inputs)
        self.identity = capture.file_digest(tool)
        self.lock = Lock()
        self.saved = None

    def validate(self, inputs):
        if inputs != self.inputs or capture.file_digest(self.tool) != self.identity:
            raise ValueError("changed project reader or driver inputs")

    def parallel(self, root, jobs):
        # Most modules need no scheduler. On the first typed request,
        # capture it from this invocation's sources and preserve only
        # bytes. Each caller gets its own report and private link files.
        with self.lock:
            if self.saved is None:
                report, objects = super().parallel(root, jobs)
                self.validate(self.inputs)
                self.saved = json.dumps(report), objects
            data, objects = self.saved
        return json.loads(data), objects.copy()


@contextmanager
def prepare(misses, driver, jobs):
    if misses < 2:
        yield None
        return
    inputs = capture.inputs()
    if capture.identity(capture.fingerprint(inputs)) != driver:
        raise ValueError("driver inputs changed before building project reader")
    with tempfile.TemporaryDirectory(prefix="vox-reader-") as temp:
        root = Path(temp).resolve()
        capture.write_snapshot(root, inputs)
        try:
            tool = module_build.reader(root, jobs)
        except subprocess.CalledProcessError as error:
            raise RuntimeError(error.stderr or str(error)) from error
        yield ProjectReader(tool, inputs)
