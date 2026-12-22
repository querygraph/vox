#!/bin/sh
# Install the CLI and its AnTT checker from the complete Vox for VS Code download.
set -eu
umask 077
die() { printf '%s\n' "$*" >&2; exit 1; }
version='0.7.2'
expected='add29266c1b896d4d955245c21fcd97c29494b62ec05dbf64c8b7b8f53d25fe2'
url="https://querygraph.github.io/vox/vox-$version.vsix"
test "$#" -le 1 || die "Usage: sh install-cli.sh [path/to/vox-$version.vsix]"
case $(uname -s)-$(uname -m) in
  Darwin-arm64) host=darwin-arm64 ;;
  Darwin-x86_64)
    if test "$(/usr/sbin/sysctl -in sysctl.proc_translated 2>/dev/null || true)" = 1; then
      die "Open Terminal without Rosetta to install the Apple Silicon runtime."
    fi
    host=darwin-x64 ;;
  Linux-x86_64) host=linux-x64 ;;
  *) die "This release supports Apple Silicon, Intel Mac and Linux x86-64 with glibc." ;;
esac
for tool in unzip tar; do
  command -v "$tool" >/dev/null || die "Install $tool first."
done
hash() {
  if command -v shasum >/dev/null; then shasum -a 256
  elif command -v sha256sum >/dev/null; then sha256sum
  else die "Install shasum or sha256sum first."
  fi
}
base="$HOME/.local/share/vox"
bin="$base/bin/vox"
if test -L "$bin" || { test -e "$bin" && ! grep -qx '# Vox CLI managed launcher' "$bin"; }; then
  die "Preserving another command at $bin."
fi
mkdir -p "$base/bin" "$base/versions"
temp=$(mktemp -d "$base/.install.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
trap 'exit 1' HUP INT TERM
download="$temp/release.vsix"
if test "$#" -eq 1; then
  cat < "$1" > "$download"
else
  curl -fL --proto '=https' --proto-redir '=https' --retry 3 "$url" -o "$download"
fi
sum=$(hash < "$download")
test "${sum%% *}" = "$expected" || die "Wrong SHA-256. Download vox-$version.vsix again."
echo "Verified vox-$version.vsix"
stage="$temp/cli"
mkdir "$stage"
extract() { unzip -p "$download" "extension/$1" > "$2"; }
extract "runtime/$host.tar.gz" "$temp/python.tar.gz"
tar -xzf "$temp/python.tar.gz" -C "$stage"
mkdir "$stage/example"
extract bin/vox "$stage/bin/vox"
extract example/typesec.py "$stage/example/typesec.py"
extract example/typesec.zip "$stage/example/typesec.zip"
extract runtime/vox-antt-linux-amd64.tar.gz "$stage/vox-antt-linux-amd64.tar.gz"
for name in volume.ml privacy.ml; do
  extract "example/$name" "$stage/$name"
done
extract LICENSE.txt "$stage/LICENSE.txt"
(
  cd "$stage"
  actual=$(bin/python3.13 -I -B -S bin/vox --version)
  test "$actual" = "vox 0.7.2" || die "Unexpected Vox command version."
)
release="$version-$host-$expected"
dest="$base/versions/$release"
if test -e "$dest"; then
  diff -qr "$stage" "$dest" >/dev/null || die "Installation at $dest has changed. Move it aside to reinstall."
else
  mv "$stage" "$dest"
fi
cat > "$temp/vox" <<'LAUNCH'
#!/bin/sh
# Vox CLI managed launcher
set -eu
root="$HOME/.local/share/vox/versions/__RELEASE__"
export PATH="${OPAMROOT:-$HOME/.opam}/5.4.0+ox/bin:$HOME/.docker/bin:$PATH"
if test -z "${ANTT:-}${ANTT_CORE:-}${ANTT_BIN:-}${ANTT_CONTAINER:-}${ANTT_SSH:-}"; then
  export VOX_ANTT_IMAGE="${VOX_ANTT_IMAGE:-$root/vox-antt-linux-amd64.tar.gz}"
fi
if test "$#" = 1 && { test "$1" = --help || test "$1" = -h; }; then
  "$root/bin/python3.13" -I -B -S "$root/bin/vox" "$1"
  echo
  echo 'This download also includes the TypeSec demo.'
  echo 'Run vox typesec for the full demo or vox typesec --help for the native examples.'
  exit 0
fi
if test "${1:-}" = typesec; then
  shift
  exec "$root/bin/python3.13" -I -B -S "$root/example/typesec.py" "$@"
fi
exec "$root/bin/python3.13" -I -B -S "$root/bin/vox" "$@"
LAUNCH
sed "s/__RELEASE__/$release/" "$temp/vox" > "$temp/launch"
chmod 755 "$temp/launch"
for name in volume.ml privacy.ml; do
  if ! test -e "$base/$name" && ! test -L "$base/$name"; then
    cp "$dest/$name" "$temp/$name"
    mv -n "$temp/$name" "$base/$name"
  fi
done
mv -f "$temp/launch" "$bin"
echo "Installed Vox 0.7.2 for $host. In your terminal run"
echo 'export PATH="$HOME/.local/share/vox/bin:$PATH"'
echo 'vox doctor --editor'
