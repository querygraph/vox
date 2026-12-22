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
python3 - "$src/runtime/amd64.S" <<'PY'
from pathlib import Path
import sys
path = Path(sys.argv[1])
text = path.read_text()
start = text.index("/* Record effect machinery branch offsets")
end = text.index(".popsection\n", start) + len(".popsection\n")
if not text[start:end].count(".note.ocaml_eff") == 1 or text[:start].endswith("#ifndef SYS_macosx\n"):
    raise ValueError("Check the ox9 source and patch status")
path.write_text(text[:start] + "#ifndef SYS_macosx\n" + text[start:end] + "#endif\n" + text[end:])
PY
opam pin add --no-action oxcaml-compiler.5.4.0-ox9 "$src"
opam install ocaml-variants.5.4.0+ox oxcaml-compiler.5.4.0-ox9
```

Then return to the Guide, select the switch and install the remaining
tools. This procedure targets the specific Intel Mac assembler issue
in ox9. The compiler, including this runtime change, is part of the
trusted computing base.
