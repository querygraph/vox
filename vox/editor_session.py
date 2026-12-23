"""One selected proof request per line from a single trusted editor process."""
from contextlib import closing
import json
import os
from pathlib import Path
import signal
import sys

import diagnostics
import file_check
import project_manifest
import project_reader
import reviews


def describe(result, name, source):
    """Add the rule of a public function, so that a person can approve it.

    The editor compares its digest with the approved one. A rule that
    Vox cannot describe leaves the proof alone and says why.
    """
    client = result["files"][-1]
    fn = next(f for f in client["functions"] if f["name"] == name)
    if fn.get("public") and fn.get("promise"):
        try:
            result["reviews"] = reviews.compare({f"{client['unit']}.{name}": None},
                                                [*result.get("libraries", ()), result], source)
        except diagnostics.Issue as issue:
            result["unreviewed"] = issue.message
    return result


def request(data, origin, readers, progress=None):
    if not isinstance(data, dict) or set(data) != {"file", "only", "jobs"}:
        raise ValueError("expected a file, one function and a job count")

    def local(value):
        if not isinstance(value, str):
            raise ValueError("expected an OxCaml file")
        path = (origin / value).resolve()
        if not path.is_relative_to(origin) or path.suffix != ".ml" or not path.is_file():
            raise ValueError("expected an OxCaml file in the editor snapshot")
        return path

    file = local(data["file"])
    name, jobs = data["only"], data["jobs"]
    if not isinstance(name, str) or not name or type(jobs) is not int or jobs < 1:
        raise ValueError("expected one function and a positive number of jobs")
    os.environ["VOX_JOBS"] = str(jobs)
    # The editor copies the project file with the sources of its libraries.
    project = project_manifest.select(file, only=name)
    result = file_check.check(project, origin / "_build/vox", 4096, jobs, readers=readers, progress=progress)
    return describe(result, name, file.name)


def serve(origin, source, target, *, progress=False):
    def send(data):
        target.write(json.dumps(data, ensure_ascii=False) + "\n")
        target.flush()

    def phase(name):
        send({"phase": name})

    with closing(project_reader.Session()) as readers:
        for line in source:
            try:
                result = request(json.loads(line), origin.resolve(), readers, phase if progress else None)
            except (diagnostics.Issue, ValueError, RuntimeError, KeyError, TypeError, OSError) as exc:
                _, result = diagnostics.failure(exc, "check")
            send(result)


def start(origin, *, progress=False):
    # Cancellation terminates the entire process group. Unwind the private
    # reader and the temporary driver directory even on an interrupted build.
    def stop(*_):
        raise SystemExit(1)

    signal.signal(signal.SIGTERM, stop)
    serve(origin, sys.stdin, sys.stdout, progress=progress)
