#!/bin/sh
# Install the CLI and its AnTT checker from the complete Vox for VS Code download.
set -eu
umask 077
die() { printf '%s\n' "$*" >&2; exit 1; }
version='0.8.1'
case $(uname -s)-$(uname -m) in
  Darwin-arm64) host=darwin-arm64; expected='b15014d1a51e0fe40384bd92a1a98d48f4c6d19c1a45ce244deb92968a09d727' ;;
  Darwin-x86_64)
    if test "$(/usr/sbin/sysctl -in sysctl.proc_translated 2>/dev/null || true)" = 1; then
      die "Open Terminal without Rosetta to install the version for Apple silicon."
    fi
    host=darwin-x64; expected='f54796d14c3c08f54428b1005dcc715bfe25f7f87bcdedefccb7668df788859f' ;;
  Linux-x86_64) host=linux-x64; expected='9eeb8d0e0ee1ad09e05099718d782aefa428e82c31643135567f9a53c16e667f' ;;
  *) die "This release supports Apple Silicon, Intel Mac and Linux x86-64 with glibc." ;;
esac
name="vox-$version-$host.vsix"
url="https://querygraph.github.io/vox/$name"
test "$#" -le 1 || die "Usage: sh install-cli.sh [path/to/$name]"
test "$expected" != none || die "This release has no download for $host."
command -v unzip >/dev/null || die "Install unzip first."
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
test "${sum%% *}" = "$expected" || die "Wrong SHA-256. Download $name again."
echo "Verified $name"
stage="$temp/cli"
mkdir "$stage"
extract() { unzip -p "$download" "extension/$1" > "$2"; }
mkdir "$stage/bin"
extract tool/bin/vox "$stage/bin/vox"
chmod 755 "$stage/bin/vox"
extract tool/vox-antt-linux-amd64.tar.gz "$stage/vox-antt-linux-amd64.tar.gz"
for name in volume.ml privacy.ml; do
  extract "example/$name" "$stage/$name"
done
for name in LICENSE.txt NOTICE.txt THIRD-PARTY.txt; do
  extract "$name" "$stage/$name"
done
test "$("$stage/bin/vox" --version)" = "vox $version" || die "Unexpected Vox command version."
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
exec "$root/bin/vox" "$@"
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
echo "Installed Vox $version for $host. In your terminal run"
echo 'export PATH="$HOME/.local/share/vox/bin:$PATH"'
echo 'vox doctor --editor'
