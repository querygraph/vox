"""A private reader for a project invocation or an editor connection."""
from contextlib import ExitStack, contextmanager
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


class Session:
    """One in-memory reader identity per interactive connection.

    No caller can nominate an existing executable. The interpreter builds
    the reader from the same snapshot it will audit and owns its lifetime.
    """
    def __init__(self):
        self.stack = ExitStack()
        self.version = self.reader = None
        self.replay = self.attempt = None

    def close(self):
        self.version = self.reader = None
        self.replay = self.attempt = None
        self.stack.close()

    def get(self, key, jobs):
        version = key["driver"], key["toolchain"]
        if self.version != version:
            self.close()
            self.reader = self.stack.enter_context(private(key["driver"], jobs))
            self.version = version
        try:
            self.reader.validate(capture.inputs())
        except (OSError, ValueError):
            self.close()
            raise
        return self.reader


@contextmanager
def prepare(misses, driver, jobs):
    if misses < 2:
        yield None
        return
    with private(driver, jobs) as reader:
        yield reader


@contextmanager
def private(driver, jobs):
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
