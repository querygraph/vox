#!/bin/sh
# Run both command-line provers inside one Linux system. All working
# directories, including the AnTT cache, are private to this experiment.
set -eu
test "$(uname -sm)" = "Linux x86_64"
antt=$1 core=$2 leanbin=$3 workers=$4 rounds=$5
shift 5
if test -z "$leanbin"; then leanbin=$(lean --print-prefix)/bin; fi
export PATH="$leanbin:$PATH"
lean="$leanbin/lean"
checker="$leanbin/leanchecker"
binaries=$(sha256sum "$antt" "$core" "$lean" "$checker")
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
cd "$work"
tar xf -
cc -O2 -std=c11 -Wall -Wextra -Werror measure.c -o measure
printf '%s\n' "$binaries"
"$lean" --version
uname -srmo
nproc
grep -m1 'model name' /proc/cpuinfo || :
grep -E 'MemTotal' /proc/meminfo
mkdir src
echo '{"name":"vox","mounts":{"std":"antt/lib"}}' >antt-project.json

trial() {
  backend=$1
  shift
  # A fresh proof cache for both the unmodified program and the matched
  # edit sequence. The body edit builds on clean, the interface on body.
  for edit in original clean unchanged body interface; do
    case "$edit" in
      original|clean) dir=$(mktemp -d "$work/sample.XXXXXXXX") ;;
    esac
    printf '\n@@sample %s %s %s %s\n' "$jobs" "$round" "$backend" "$edit"
    if test "$backend" = lean; then
      (
        cd "$dir"
        if test "$edit" != unchanged; then cp "$work/$edit.lean" Vox.lean; fi
        export LEAN_PATH="$PWD"
        "$work/measure" frontend "$lean" -j "$jobs" -o Vox.olean Vox.lean
        "$work/measure" kernel "$checker" -v Vox
      )
    else
      if test "$edit" != unchanged; then cp "$edit.antt" src/Lib.antt; fi
      export ANTT_CACHE_DIR="$dir/cache"
      ./measure frontend "$antt" check -j "$jobs" src
      ./measure kernel "$core" --kernel both -j "$jobs" "$@" "$ANTT_CACHE_DIR"
    fi
  done
}

allowed=$(awk '/Cpus_allowed_list/ {
  count = split($2, groups, ",")
  for (i = 1; i <= count; i++) {
    n = split(groups[i], ends, "-")
    for (cpu = ends[1]; cpu <= ends[n]; cpu++) print cpu
  }
}' /proc/self/status)
for jobs in $workers; do
  test "$jobs" -le "$(echo "$allowed" | wc -l)"
  cores=$(echo "$allowed" | head -n "$jobs" | paste -sd, -)
  taskset -pc "$cores" $$ >/dev/null
  export LEAN_NUM_THREADS="$jobs"
  round=0
  while test "$round" -le "$rounds"; do
    if test "$((round % 2))" = 1; then order='lean antt'; else order='antt lean'; fi
    for name in $order; do trial "$name" "$@"; done
    round=$((round + 1))
  done
done
test "$binaries" = "$(sha256sum "$antt" "$core" "$lean" "$checker")"
echo '@@finished'
