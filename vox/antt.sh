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
mkdir smoke smoke/src
echo '{"name":"smoke"}' >smoke/antt-project.json
printf 'data Bit : Type 0 where\n  on : Bit\nok : Bit\nok = on\n' >smoke/src/Lib.antt
"$antt" check --no-cache -j "$jobs" smoke/src
sed -i 's/ok = on/ok = Bit/' smoke/src/Lib.antt
if "$antt" check --no-cache -j "$jobs" smoke/src >negative 2>&1; then
  echo 'accepted the negative control' >&2
  exit 1
else
  status=$?
  cat negative
  test "$status" = 1
  grep -q 'TypeMismatch: expected type .*Bit' negative
fi
# Each invalid project has its own cache. Both the frontend and the
# standalone core checker must reject incomplete or assumed declarations.
mkdir invalid invalid/src
echo '{"name":"negative"}' >invalid/antt-project.json
for kind in hole axiom; do
  if test "$kind" = hole; then
    printf 'data Bit : Type 0 where\n  on : Bit\nok : Bit\nok = ?\n' >invalid/src/Lib.antt
    frontend_error='1 with holes (1 hole)'
    core_error='says that its module has holes'
  else
    printf 'data Bit : Type 0 where\n  on : Bit\naxiom forge : Bit\nok : Bit\nok = forge\n' >invalid/src/Lib.antt
    frontend_error='AxiomNotAccepted: this check does not accept the axiom `negative.forge`'
    core_error='does not name them: "negative.forge"'
  fi
  export ANTT_CACHE_DIR="$work/$kind"
  if "$antt" check -j "$jobs" invalid/src >negative 2>&1; then
    echo "accepted $kind in frontend" >&2
    exit 1
  else
    status=$?
    cat negative
    test "$status" = 1
    grep -Fq "$frontend_error" negative
  fi
  if "$core" --kernel both -j "$jobs" --show negative.ok "$ANTT_CACHE_DIR" >negative 2>&1; then
    echo "accepted $kind in kernel" >&2
    exit 1
  else
    status=$?
    cat negative
    test "$status" = 1
    grep -Fq "$core_error" negative
    echo "rejected $kind"
  fi
done
echo '{"name":"vox","mounts":{"std":"antt/lib"}}' >antt-project.json
export ANTT_CACHE_DIR="$work/cache"
echo '----- Vox elaboration -----'
"$antt" check -j "$jobs" src
echo '----- Vox elaborated -----'
"$core" --kernel both -j "$jobs" "$@" "$ANTT_CACHE_DIR" >checked || { cat checked; exit 1; }
# The checked cache is private to this run. Test counterexamples only
# after replay. They cannot contribute any declarations to its verdict.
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
