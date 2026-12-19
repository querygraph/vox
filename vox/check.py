"""One clean release check, or an offline consistency check of its evidence."""
import argparse
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

from capture import OUT, inputs, write_snapshot
import evidence
import policy


def run(command, cwd, env, log, timeout=None):
    """Stop the whole build process group on timeout or interruption."""
    with log.open("ab") as stream:
        process = subprocess.Popen(command, cwd=cwd, env=env, start_new_session=True,
                                   stdout=stream, stderr=subprocess.STDOUT)
        try:
            status = process.wait(timeout=timeout)
        except BaseException:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            process.wait()
            raise
    if status:
        raise RuntimeError(f"{command[2]} exited {status}")


def check(out, jobs, timeout=None):
    if jobs < 1 or timeout is not None and timeout <= 0:
        raise ValueError("expected positive jobs and timeout")
    start = time.monotonic()
    policy.reviewed()
    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    # This directory is never a verdict. Keep an interrupted attempt
    # and its log for inspection, without touching the previous reference.
    work = Path(tempfile.mkdtemp(prefix="attempt-", dir=out))
    log = work / "check.log"
    print("Checking in", work, flush=True)
    tree = work / "source"
    write_snapshot(tree, inputs())
    env = dict(os.environ, VOX_OUT=str(work), VOX_JOBS=str(jobs), LEANOX_CACHE="off")
    for key in ("LEANOX_IR", "LEANOX_AOT"):
        env.pop(key, None)
    commands = [
        ("Native capture", "vox/capture.py", "--model", "--mutations", "--reader",
         "--histogram", "--keep-artifacts"),
        ("Evidence and negative controls", "vox/test_replay.py", "-v"),
        *(("Kernel replay " + b, "vox/replay.py", b, "-j", str(jobs)) for b in evidence.BACKENDS),
    ]
    try:
        for label, *args in commands:
            print(label, flush=True)
            remaining = None if timeout is None else max(0, timeout - (time.monotonic() - start))
            run([sys.executable, "-B", *args], tree, env, log, remaining)
        policy.reviewed()
        if timeout is not None and time.monotonic() - start >= timeout:
            raise TimeoutError
        return evidence.commit(out, work, jobs)
    except (TimeoutError, subprocess.TimeoutExpired) as exc:
        raise TimeoutError(f"check timed out, no publication. See {log}") from exc
    except Exception:
        if log.exists():
            print(log.read_text(errors="replace")[-2600:], file=sys.stderr)
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", type=int, default=8)
    parser.add_argument("--timeout", type=float, help="total check budget in seconds")
    parser.add_argument("--verify", nargs="?", const="", metavar="ID",
                        help="validate a published bundle against current sources")
    args = parser.parse_args()
    try:
        if args.verify is None:
            folder = check(OUT, args.j, args.timeout)
            print("Published", folder, flush=True)
        else:
            folder = evidence.verify(OUT, args.verify or None)
            print("Consistent with this checkout", folder, flush=True)
        manifest = evidence.read(folder / "manifest.json")
        for name, result in manifest["results"].items():
            receipt = evidence.read(folder / result / "result.json")
            print(name, len(receipt["claims"]), "claims, axioms", receipt["axioms"])
    except KeyboardInterrupt:
        sys.exit("Vox interrupted. Check inconclusive.")
    except (ValueError, RuntimeError, KeyError, TypeError, OSError) as exc:
        sys.exit(f"Vox check failed. {exc}")


if __name__ == "__main__":
    main()
