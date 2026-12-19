# The Rattle histogram control

The [driver](src/main.rt) asks Rattle to verify a Rust-dialect program.
It splits the input recursively between the given number of threads,
gives each leaf 256 private counters and merges after each join. The
driver reads the input once and prints all 256 counts on every run,
as do the other application controls. It may panic. Its unconfined
entry point can perform I/O. It makes no theorem about frequencies or
termination. The harness independently checks every bin.

## Use an existing compiler

On Linux x86-64, set `RATTLE` to the repository root of
[3237c149](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56)
and put Bazel 9.3.1 on the path. The compiled toolchain must already be
in `$RATTLE/rattle/build`. From the Vox root, copy this small Bazel
project to a temporary workspace so the build cannot change the checkout.

```sh
set -eu
test -x "$RATTLE/rattle/build/rattle"
work=$(mktemp -d)
cp -R vox/bench/rattle/. "$work/"
(
  cd "$work"
  ln -s "$RATTLE/rattle" rattle
  bazel build --lockfile_mode=error --jobs=6 //:histogram
  cmp bazel-bin/histogram bazel-bin/histogram.verdict
  sha256sum bazel-bin/histogram bazel-bin/histogram.theorem
)
export VOX_RATTLE_HISTOGRAM="$work/bazel-bin/histogram"
make vox-bench-apps JOBS=8 ROUNDS=6 VOX_RUNS=16
```

Use the same Linux system, CPU budget and input files for all timed
executables. A compiled binary may be copied to the measurement host
after comparing its digest. A full `make vox-bench` honors the same
environment variable. It also compares annotated and ordinary OxCaml
builds. The [measurements](../../../VOX_BENCHMARKS.md) give details of
the comparison and the separate obligations checked for Vox.
