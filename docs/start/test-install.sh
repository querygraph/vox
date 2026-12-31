#!/bin/sh
# Exercise the real installer under a temporary HOME without the network,
# an OxCaml switch, a running Docker engine or a user's existing tools.
set -eu
test "$#" -eq 1 || { echo "Usage: sh docs/start/test-install.sh DIRECTORY" >&2; exit 1; }
site=$(cd "$1" && pwd)
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
export HOME="$folder/First Vox"
mkdir -p "$HOME/bin"
cd "$HOME"
export PATH="$HOME/bin:/usr/bin:/bin:/usr/sbin:/sbin"
case $(uname -s)-$(uname -m) in
  Darwin-arm64) host=darwin-arm64 ;; Darwin-*) host=darwin-x64 ;; *) host=linux-x64 ;;
esac
set -- "$site"/vox-*-"$host".vsix
test "$#" = 1 && test -s "$1"
export VSIX="$1"
script="$site/install-cli.sh"
base="$HOME/.local/share/vox"
vox="$base/bin/vox"

# Substitute only the transport. Insist on the correct versioned download.
cat > bin/curl <<'CURL'
#!/bin/sh
set -eu
while test "$#" -gt 3; do shift; done
test "$1" = "https://querygraph.github.io/vox/${VSIX##*/}"
test "$2" = -o
if test "${TRUNCATE:-no}" = yes; then
  echo partial > "$3"
  exit 18
fi
cp "$VSIX" "$3"
CURL
chmod 755 bin/curl

# A failed first download leaves no command or example to confuse a reader.
if TRUNCATE=yes sh "$script"; then exit 1; else test "$?" = 18; fi
test ! -e "$vox"
test ! -e "$base/volume.ml"
test ! -e "$base/privacy.ml"
test -z "$(find "$base" -name '.install.*')"

sh "$script"
"$vox" --version
cp "$vox" first
test -s "$base/volume.ml"
test -s "$(dirname "$(find "$base/versions" -name LICENSE.txt)")/THIRD-PARTY.txt"
grep -Fq 'disclosure within false' "$base/privacy.ml"
echo 'let mine = true' > "$base/volume.ml"
echo 'let mine = false' > "$base/privacy.ml"
sh "$script" "$VSIX"

# A bad archive, a partial transfer and a locally changed command
# must never replace a working installation or overwrite user edits.
echo changed > bad.vsix
if sh "$script" bad.vsix 2>error; then exit 1; fi
grep -F 'Wrong SHA-256' error
if TRUNCATE=yes sh "$script"; then exit 1; else test "$?" = 18; fi
cmp first "$vox"
"$vox" --version
mv "$vox" saved
echo 'user launcher' > "$vox"
if sh "$script" "$VSIX" 2>error; then exit 1; fi
grep -F 'Preserving another command' error
grep -qx 'user launcher' "$vox"
grep -qx 'let mine = true' "$base/volume.ml"
grep -qx 'let mine = false' "$base/privacy.ml"
test -z "$(find "$base" -name '.install.*')"
echo 'Checked offline install, transfer failure, reinstall and user edits.'
