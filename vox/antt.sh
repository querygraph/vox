#!/bin/sh
# Run on Linux (locally or via docker exec). stdin is the pinned library
# and generated module. No host cache or prebuilt interfaces are read.
set -eu
test "$(uname -sm)" = "Linux x86_64"
antt=$1
core=$2
jobs=$3
shift 3
# Keep the binaries fixed even if a concurrent bootstrap installs a new one.
binaries=$(sha256sum "$antt" "$core")
printf '%s\n' "$binaries"
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
cd "$work"
tar xf -
# Run independent controls in their own projects. They write no files
# in the proof directory. Always collect every status before leaving
# the workspace and print the original sequence of diagnostics.
sample() (
  mkdir sample
  cd sample
  mkdir smoke smoke/src
  echo '{"name":"smoke"}' >smoke/antt-project.json
  printf 'data Bit : Type 0 where\n  on : Bit\nok : Bit\nok = on\n' >smoke/src/Lib.antt
  "$antt" check --no-cache -j 1 smoke/src
  sed 's/ok = on/ok = Bit/' smoke/src/Lib.antt >broken
  mv broken smoke/src/Lib.antt
  if "$antt" check --no-cache -j 1 smoke/src >negative 2>&1; then
    echo 'accepted the negative control' >&2
    exit 1
  else
    status=$?
    cat negative
    test "$status" = 1
    grep -q 'TypeMismatch: expected type .*Bit' negative
  fi
)

reject() (
  kind=$1
  mkdir "$kind"
  cd "$kind"
  mkdir invalid invalid/src
  echo '{"name":"negative"}' >invalid/antt-project.json
  if test "$kind" = hole; then
    printf 'data Bit : Type 0 where\n  on : Bit\nok : Bit\nok = ?\n' >invalid/src/Lib.antt
    frontend_error='1 with holes (1 hole)'
    core_error='says that its module has holes'
  else
    printf 'data Bit : Type 0 where\n  on : Bit\naxiom forge : Bit\nok : Bit\nok = forge\n' >invalid/src/Lib.antt
    frontend_error='AxiomNotAccepted: this check does not accept the axiom `negative.forge`'
    core_error='does not name them: "negative.forge"'
  fi
  export ANTT_CACHE_DIR="$work/$kind/cache"
  if "$antt" check -j 1 invalid/src >negative 2>&1; then
    echo "accepted $kind in frontend" >&2
    exit 1
  else
    status=$?
    cat negative
    test "$status" = 1
    grep -Fq "$frontend_error" negative
  fi
  if "$core" --kernel both -j 1 --show negative.ok "$ANTT_CACHE_DIR" >negative 2>&1; then
    echo "accepted $kind in kernel" >&2
    exit 1
  else
    status=$?
    cat negative
    test "$status" = 1
    grep -Fq "$core_error" negative
    echo "rejected $kind"
  fi
)

export ANTT_CACHE_DIR="$work/cache"
prove() (
  echo '{"name":"vox","mounts":{"std":"antt/lib"}}' >antt-project.json
  echo '----- Vox elaboration -----'
  "$antt" check -j "$proof_jobs" src
  echo '----- Vox elaborated -----'
  "$core" --kernel both -j "$proof_jobs" "$@" "$ANTT_CACHE_DIR" >checked || { cat checked; exit 1; }
)

proof_jobs=$jobs
case "$jobs" in
  1)
    sample
    reject hole
    reject axiom
    prove "$@"
    ;;
  *)
    # One worker per group, with all remaining jobs for the module.
    if test "$jobs" = 2; then
      proof_jobs=1
      (sample; reject hole) >checks 2>&1 &
      controls=$!
      (reject axiom; prove "$@") >result 2>&1 &
      proof=$!
    else
      sample >checks 2>&1 &
      controls=$!
      if test "$jobs" = 3; then
        proof_jobs=1
        (reject hole; reject axiom) >bad 2>&1 &
        controls="$controls $!"
      else
        proof_jobs=$((jobs - 3))
        reject hole >bad 2>&1 &
        controls="$controls $!"
        reject axiom >assumed 2>&1 &
        controls="$controls $!"
      fi
      prove "$@" >result 2>&1 &
      proof=$!
    fi
    # A failed control cannot be hidden by a successful proof. Wait
    # for the other children before removing their work directories.
    failed=0
    for process in $controls; do
      wait "$process" || failed=1
    done
    status=0
    wait "$proof" || status=$?
    cat checks
    if test "$jobs" -ge 3; then cat bad; fi
    if test "$jobs" -ge 4; then cat assumed; fi
    test "$failed" = 0
    cat result
    test "$status" = 0
    ;;
esac
# The checked cache is private to this run. Test counterexamples only
# after replay. They cannot contribute any declarations to its verdict.
# A failed surface elaboration produces no runnable module. For changes
# to the decision also check each kernel directly. Print the successful
# module, check that text, then change only a constructor on the defining
# line, keeping the theorem and its proof exactly as printed.
if test -f reject/decisions; then
  "$antt" print -j "$jobs" src/Lib.antt > clean.core.antt
  mv cache/vox.oantt .
  "$core" --kernel both -j "$jobs" cache clean.core.antt > clean
  grep -qx passed clean
  while read -r claim name before after; do
    awk -v name="$name" -v a="$before" -v b="$after" '
      function replace(s, old, new, i) {
        i = index(s, old)
        if (!i) return s
        return substr(s, 1, i-1) new substr(s, i+length(old))
      }
      $1 == "\"vox." name "\"" && $2 == "=" {
        n++
        a = "\"" a "\""; b = "\"" b "\""
        # The first token may be the only occurrence (false to true).
        # The pair swaps instead when both occur in that definition.
        if (!index($0, a)) exit 1
        $0 = replace(replace(replace($0, a, "@swap@"), b, a), "@swap@", b)
      }
      { print }
      END { if (n != 1) exit 1 }' clean.core.antt > changed.core.antt
    for kernel in new proved; do
      if "$core" --kernel "$kernel" -j "$jobs" cache changed.core.antt >negative 2>&1; then
        echo "$kernel accepted invalid $claim" >&2
        exit 1
      else
        status=$?
        cat negative
        test "$status" = 1
        grep -Fq "TypeMismatch: in the check of \`vox.$claim.@unfolding\`" negative
        echo "refused $kernel $claim"
      fi
    done
  done <reject/decisions
  mv vox.oantt cache/
fi
for bad in reject/*.antt; do
  test -f "$bad" || continue
  claim=$(basename "$bad" .antt)
  cp "$bad" src/Lib.antt
  if "$antt" check -j "$jobs" src >negative 2>&1; then
    echo "accepted invalid $claim" >&2
    exit 1
  else
    status=$?
    cat negative
    test "$status" = 1
    grep -Fq "TypeMismatch: in \`$claim\`" negative
    echo "rejected $claim"
  fi
done
echo '----- Vox kernel replay -----'
cat checked
test "$binaries" = "$(sha256sum "$antt" "$core")"
