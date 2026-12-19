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
"$antt" check --no-cache smoke/src
sed -i 's/ok = on/ok = Bit/' smoke/src/Lib.antt
if "$antt" check --no-cache smoke/src >negative 2>&1; then
  echo 'accepted the negative control' >&2
  exit 1
else
  status=$?
  cat negative
  test "$status" = 1
  grep -q 'TypeMismatch: expected type .*Bit' negative
fi
echo '{"name":"vox","mounts":{"std":"antt/lib"}}' >antt-project.json
export ANTT_CACHE_DIR="$work/cache"
"$antt" check -j "$jobs" src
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
cat checked
test "$binaries" = "$(sha256sum "$antt" "$core")"
