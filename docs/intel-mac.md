# Building ox9 on an Intel Mac

The [Mac setup in the Guide](../GUIDE.md#install-oxcaml) applies
this fix for you. The [installer](start/mac-oxcaml.sh) checks both
versions of the assembly file against known digests. Use the
following steps to reproduce the change by hand.

The Mac used to test this edition runs the x86-64 version of
`oxcaml-compiler.5.4.0-ox9`. Its runtime omits the ELF note recording
effect-handler offsets on Mach-O. Of the 13,154 regular files in
[the ox9 source archive](https://github.com/oxcaml/oxcaml/releases/tag/5.4.0-ox9),
only `runtime/amd64.S` differs in the local source tree.

Keep an existing working switch. On Linux use [the ordinary
instructions](../GUIDE.md#set-up-the-switch). To reproduce the Intel
Mac setup with a **new** switch, make an empty switch, take the
released compiler sources from opam and guard that one section. Keep
the source directory while the pin is installed.

```sh
set -eu
repo=git+https://github.com/oxcaml/opam-repository.git
rev=5ff118a6d20fc726ca45ec51f8b2d72428c096dd
opam switch create 5.4.0+ox --empty \
  --repositories="vox-ox=$repo#$rev,default"
export OPAMSWITCH=5.4.0+ox
src="$HOME/src/oxcaml-5.4.0-ox9-intel"
test ! -e "$src"
opam source oxcaml-compiler.5.4.0-ox9 --dir="$src"
file="$src/runtime/amd64.S"
echo "2515d4ceb25546efa5df8f686adb392ad8a7665b0572f47bb9721b6627c5e0d3  $file" | shasum -a 256 -c -
LC_ALL=C awk '
  /^\/\* Record effect machinery branch offsets/ { print "#ifndef SYS_macosx"; in_note=1 }
  { print }
  in_note && /^\.popsection$/ { print "#endif"; in_note=0 }
' "$file" > "$file.new"
echo "32bece96fb74502279c978273616be4f36ecb0529076ae497482121c77aa8b40  $file.new" | shasum -a 256 -c -
mv "$file.new" "$file"
opam pin add --no-action oxcaml-compiler.5.4.0-ox9 "$src"
opam install ocaml-variants.5.4.0+ox oxcaml-compiler.5.4.0-ox9
```

Then return to the Guide, select the switch and install the remaining
tools. This procedure targets the specific Intel Mac assembler issue
in ox9. The compiler, including this runtime change, is part of the
trusted computing base.
