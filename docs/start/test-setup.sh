#!/bin/sh
# Exercise the installed command against a local Docker engine.
# Use the compiler in OPAMROOT. Keep every new user file under a private HOME.
set -eu
test "$#" = 1 || { echo "Usage: sh docs/start/test-setup.sh DIRECTORY" >&2; exit 1; }
site=$(cd "$1" && pwd)
case $(uname -s)-$(uname -m) in
  Darwin-arm64) host=darwin-arm64 ;; Darwin-*) host=darwin-x64 ;; *) host=linux-x64 ;;
esac
set -- "$site"/vox-*-"$host".vsix
test "$#" = 1 && test -s "$1" || { echo "Expected one VSIX." >&2; exit 1; }
root=${OPAMROOT:-$HOME/.opam}
compiler="$root/5.4.0+ox/bin"
test -x "$compiler/ocamlopt.opt" || { echo "Missing the OxCaml switch." >&2; exit 1; }
docker=$(command -v docker)
socket=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
case "$socket" in
  unix://*) test -S "${socket#unix://}" ;;
  *) echo "This test requires a local Docker socket." >&2; exit 1 ;;
esac

temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
home="$temp/Vox user"
mkdir -p "$home/work" "$home/bin"
# Fail even if an accidental call to a developer tool is silently ignored.
for name in python python3 git cargo lean lake leanchecker ssh antt antt-core; do
  printf '%s\n' '#!/bin/sh' 'echo "$0" >> "$HOME/unexpected"' 'exit 98' > "$home/bin/$name"
  chmod 700 "$home/bin/$name"
done
env -i HOME="$home" DOCKER_HOST="$socket" OPAMROOT="$root" \
  PATH="$home/bin:$compiler:$(dirname "$docker"):/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
  sh -eu -s "$site" "$1" <<'TEST'
cd "$HOME/work"
sh "$1/install-cli.sh" "$2"
export PATH="$HOME/.local/share/vox/bin:$PATH"
test "$(command -v vox)" = "$HOME/.local/share/vox/bin/vox"
vox --version
vox doctor --editor
cp "$HOME/.local/share/vox/volume.ml" .
vox check volume.ml --only limit
sed 's/then 100 else level/then 99 else level/' volume.ml > changed.ml
if vox check changed.ml --only limit > failure 2>&1; then exit 1; else test "$?" = 1; fi
grep V110 failure
grep -q 101 failure
cp volume.ml changed.ml
vox check changed.ml --only limit
starter="$HOME/.local/share/vox/privacy.ml"
cp "$starter" .
vox check privacy.ml --only search > checked
grep -F 'search ensures correct' checked
proof=$(sed -n 's/^Proof directory //p' checked)
grep -q 'contract_search' "$proof/Code.antt"
sed 's/disclosure within false/disclosure within true/' "$starter" > privacy.ml
if vox check privacy.ml --only search > pending 2>&1; then exit 1; else test "$?" = 1; fi
grep 'V302.*search false' pending
if vox diagnose --module privacy.ml --run > replay 2>&1; then exit 1; else test "$?" = 1; fi
grep -F 'V110 Privacy.correct false (Privacy.search false) returned false' replay
cp "$starter" .
vox check privacy.ml --only search > repaired
grep -F 'search ensures correct' repaired
if test -f "$HOME/unexpected"; then cat "$HOME/unexpected"; exit 1; fi
TEST
