#!/bin/sh
# Install the Vox compiler in an opam switch. Keep other switches and shell setup intact.
set -eu
die() { printf '%s\n' "$*" >&2; exit 1; }

case "$#:${1:-}" in
  0:) typesec=no ;;
  1:--typesec) typesec=yes ;;
  *) die "Usage: sh mac-oxcaml.sh [--typesec]" ;;
esac

switch=5.4.0+ox
compiler=oxcaml-compiler.5.4.0-ox9
repo=git+https://github.com/oxcaml/opam-repository.git
rev=5ff118a6d20fc726ca45ec51f8b2d72428c096dd
root=${OPAMROOT:-"$HOME/.opam"}
export OPAMROOT="$root" OPAMJOBS=${OPAMJOBS:-4}
unset OPAMSWITCH OCAMLLIB OCAMLPARAM CAML_LD_LIBRARY_PATH
test "$(uname -s)" = Darwin || die "This installer is for macOS."
case $(uname -m) in
  arm64) intel=no ;;
  x86_64)
    if test "$(/usr/sbin/sysctl -in sysctl.proc_translated 2>/dev/null || true)" = 1; then
      die "Reopen Terminal without Rosetta and run this script again."
    fi
    intel=yes ;;
  *) die "Vox supports Apple Silicon and Intel Macs." ;;
esac
xcrun --find clang >/dev/null || die "Run xcode-select --install first."
for tool in opam git make autoconf rsync; do
  command -v "$tool" >/dev/null || die "Missing $tool. See https://querygraph.github.io/vox/."
done

check_compiler() {
  prefix=$(opam var --switch="$switch" prefix)
  test "$("$prefix/bin/ocamlopt.opt" -version)" = "$switch" &&
    test -x "$prefix/bin/ocamlc.opt" && test -x "$prefix/bin/ocamlrun" &&
    test -f "$prefix/lib/ocaml/compiler-libs/ocamlfrontend.cma" ||
    die "Existing switch $switch is incomplete or incompatible. Keep it and check opam switch list."
  if test "$typesec" = yes; then
    opam install --switch="$switch" --yes 'dune>=3.22' re yojson zarith
  fi
  echo "OxCaml $switch is ready in $prefix/bin"
  echo 'To use the switch in this terminal, run'
  echo 'eval "$(opam env --switch=5.4.0+ox --set-switch)"'
}

if test ! -f "$root/config"; then
  opam init --bare --no-setup --yes
fi
if opam switch list --short | grep -Fxq "$switch"; then
  check_compiler
  exit 0
fi
opam switch create "$switch" --empty --no-switch --yes \
  --repositories="vox-ox=$repo#$rev,default"
export OPAMSWITCH="$switch"
if test "$intel" = yes; then
  # ox9 uses an ELF note that the Intel Mac assembler cannot emit.
  # Keep this copy for opam's pin. Refuse any unreviewed input or output.
  parent="$root/vox-sources"
  mkdir -p "$parent"
  src="$parent/5.4.0-ox9-intel"
  test ! -e "$src" || die "Preserving the existing source tree at $src."
  opam source "$compiler" --dir="$src" --yes
  (
    cd "$src"
    file=runtime/amd64.S
    echo "2515d4ceb25546efa5df8f686adb392ad8a7665b0572f47bb9721b6627c5e0d3  $file" | shasum -a 256 -c -
    LC_ALL=C awk '
      /^\/\* Record effect machinery branch offsets/ { print "#ifndef SYS_macosx"; in_note=1 }
      { print }
      in_note && /^\.popsection$/ { print "#endif"; in_note=0 }
    ' "$file" > "$file.new"
    echo "32bece96fb74502279c978273616be4f36ecb0529076ae497482121c77aa8b40  $file.new" | shasum -a 256 -c -
    mv "$file.new" "$file"
  )
  opam pin add --no-action --yes "$compiler" "$src"
fi
opam switch set-invariant --yes --packages="ocaml-variants.5.4.0+ox,$compiler"
check_compiler
