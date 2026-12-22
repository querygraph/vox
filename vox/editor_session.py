"""One selected proof request per line from a single trusted editor process."""
from contextlib import closing
import json
import os
from pathlib import Path
import signal
import sys

import diagnostics
import file_check
import project_reader
import reviews


def request(data, origin, readers, progress=None):
    if not isinstance(data, dict) or set(data) - {"review"} != {"file", "provider", "only", "jobs"}:
        raise ValueError("expected a file, an optional provider, one function and a job count")
    rule = data.get("review")
    if rule is not None and not isinstance(rule, str):
        raise ValueError("expected one contract to review")
    requested = reviews.parse([rule] if rule is not None else [])

    def local(value):
        if not isinstance(value, str):
            raise ValueError("expected an OxCaml file")
        path = (origin / value).resolve()
        if not path.is_relative_to(origin) or path.suffix != ".ml" or not path.is_file():
            raise ValueError("expected an OxCaml file in the editor snapshot")
        return path

    file = local(data["file"])
    provider = local(data["provider"]) if data["provider"] is not None else None
    if provider and provider.parent != file.parent:
        raise ValueError("expected the provider beside the client")
    name, jobs = data["only"], data["jobs"]
    if not isinstance(name, str) or not name or type(jobs) is not int or jobs < 1:
        raise ValueError("expected one function and a positive number of jobs")
    os.environ["VOX_JOBS"] = str(jobs)
    try:
        result = file_check.check(file, provider, origin / "_build/vox", 4096, jobs,
                                  only=name, readers=readers, progress=progress)
        if readers.attempt is not None:
            readers.replay = readers.attempt.accept(result)
        # The proof stands on its own. A changed rule keeps it for the next review.
        if requested:
            result["reviews"] = reviews.compare(requested, [result], file.name)
        return result
    finally:
        readers.attempt = None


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
