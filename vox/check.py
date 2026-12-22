"""One clean release check, or an offline consistency check of its evidence."""
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

from capture import inputs, write_snapshot
import evidence
from diagnostics import Issue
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


def check(out, jobs, timeout=None, profile="vox"):
    if jobs < 1 or timeout is not None and timeout <= 0:
        raise ValueError("expected positive jobs and timeout")
    capacity = min(jobs, int(os.environ.get("LEANOX_MAX_DOMAINS", jobs)))
    if capacity < 1:
        raise ValueError("expected a positive LEANOX_MAX_DOMAINS")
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
    env = dict(os.environ, VOX_OUT=str(work), VOX_JOBS=str(jobs), LEANOX_CACHE="off",
               LEANOX_MAX_DOMAINS=str(capacity), LEAN_NUM_THREADS=str(jobs))
    env["VOX_CHECK_SCOPE"] = profile
    for key in ("LEANOX_IR", "LEANOX_AOT", "VOX_AUROX"):
        env.pop(key, None)
    extra = ["--reader", "--recall"] if profile == "vox" else []
    commands = [
        ("Native capture", "vox/capture.py", "--model", "--mutations", *extra,
         "--library", "--keep-artifacts"),
        ("Evidence and negative controls", "vox/test_replay.py", "-v"),
        ("AnTT control scheduling", "vox/test_antt_controls.py", "-v"),
        ("Portable image checks", "vox/test_portable.py", "-v"),
        ("Compiler-only reader", "vox/test_compiler_build.py", "-v"),
        ("Editor diagnostics", "vox/test_editor.py", "-v"),
        ("Editor setup and progress", "vox/test_editor_setup.py", "-v"),
        ("Authored modules", "vox/test_programs.py", "-v"),
        ("Claims by function", "vox/test_file_check.py", "-v"),
        ("Editor functions", "vox/test_outline.py", "-v"),
        ("Selected definitions", "vox/test_focus.py", "-v"),
        ("Selected exports", "vox/test_library_focus.py", "-v"),
        ("Public expectations", "vox/test_expectations.py", "-v"),
        ("Reviewed predicate definitions", "vox/test_reviews.py", "-v"),
        ("Properties over data", "vox/test_properties.py", "-v"),
        ("Integer fields", "vox/test_signed_data.py", "-v"),
        ("Record parameters", "vox/test_machine_records.py", "-v"),
        ("Record results", "vox/test_record_results.py", "-v"),
        ("Record arrays", "vox/test_record_arrays.py", "-v"),
        ("Machine operations", "vox/test_machine.py", "-v"),
        ("Option values", "vox/test_options.py", "-v"),
        ("Direct arrays", "vox/test_traversal.py", "-v"),
        ("Immutable folds", "vox/test_fold.py", "-v"),
        ("Private loop counters", "vox/test_counter.py", "-v"),
        ("Private array writes", "vox/test_fill.py", "-v"),
        ("Disjoint worker writes", "vox/test_slices.py", "-v"),
        ("Equivalent worker writes", "vox/test_replace.py", "-v"),
        ("First matching index", "vox/test_search.py", "-v"),
        ("First matching value", "vox/test_found.py", "-v"),
        ("Boolean searches", "vox/test_decision.py", "-v"),
        ("Universal preconditions", "vox/test_universal.py", "-v"),
        ("Validated callers", "vox/test_entry.py", "-v"),
        ("Guarded parallel callers", "vox/test_admission.py", "-v"),
        ("Configured callers", "vox/test_scheduled_entry.py", "-v"),
        ("Named contracts", "vox/test_conditions.py", "-v"),
        ("Polymorphic predicates", "vox/test_instances.py", "-v"),
        ("Data postconditions", "vox/test_postconditions.py", "-v"),
        ("Mixed units", "vox/test_parts.py", "-v"),
        ("Data preconditions", "vox/test_domains.py", "-v"),
        ("Machine imports", "vox/test_machine_link.py", "-v"),
        ("Assumed library rules", "vox/test_promise.py", "-v"),
        ("Structural induction", "vox/test_induction.py", "-v"),
        ("Pure callbacks", "vox/test_callbacks.py", "-v"),
        ("Pattern alternatives", "vox/test_data_patterns.py", "-v"),
        ("Match guards", "vox/test_guards.py", "-v"),
        ("Immutable records", "vox/test_records.py", "-v"),
        ("Signed arithmetic", "vox/test_arithmetic.py", "-v"),
        ("Project builds", "vox/test_projects.py", "-v"),
        ("Private project reader", "vox/test_project_reader.py", "-v"),
        ("Identical generated proofs", "vox/test_replay_store.py", "-v"),
        ("Parallel callers", "vox/test_parallel.py", "-v"),
        ("Direct reference", "vox/test_reference.py", "-v"),
        *(("Kernel replay " + b, "vox/replay.py", b, "-j", str(jobs)) for b in evidence.PROFILES[profile]),
    ]
    try:
        for label, *args in commands:
            print(label, flush=True)
            remaining = None if timeout is None else max(0, timeout - (time.monotonic() - start))
            run([sys.executable, "-B", *args], tree, env, log, remaining)
        policy.reviewed()
        if timeout is not None and time.monotonic() - start >= timeout:
            raise TimeoutError
        return evidence.commit(out, work, jobs, profile)
    except (TimeoutError, subprocess.TimeoutExpired) as exc:
        raise TimeoutError(f"check timed out, no publication. See {log}") from exc
    except Exception:
        issue = work / "issue.json"
        if issue.exists():
            raise Issue(**evidence.read(issue)) from None
        if log.exists():
            print(log.read_text(errors="replace")[-2600:], file=sys.stderr)
        raise
