# Check your own program

These examples need the **development** command. The published
Aurox 0.3.0 command accepts a [decision project](../first/).
The [Guide chapter](../../GUIDE.md#a-module-of-your-own) starts
from a blank directory and explains each proof.

With the [compiler](../../GUIDE.md#set-up-the-switch),
[Aurox library](../../GUIDE.md#install-the-library-and-the-command)
and [AnTT binaries](../../GUIDE.md#configure-antt-once) available,
start at the Vox repository root.

```sh
set -eu
export PATH="$PWD/aurox:$PATH"
project=$(mktemp -d "${TMPDIR:-/tmp}/my-vox.XXXXXXXX")
cp examples/programs/*.ml examples/programs/shapes.antt "$project/"
(
  cd "$project"
  vox model signals.ml
  vox prove signals.ml --out automatic
  vox prove shapes.ml --out checked
  vox verify --module shapes.ml checked
  ocamlfind ocamlopt -package aurox -linkpkg -I checked \
    checked/shapes.cmx main.ml -o forest
  ./forest
)
cp examples/programs/signals.antt "$project/"
(cd "$project" && vox prove signals.ml --out mixed)
```

| What you own | What Vox checks |
| --- | --- |
| [signals.ml](signals.ml) | `cycles` returns true in three states. `hold_blocks` returns true on all six pairs of inputs |
| [signals.antt](signals.antt) | Prepending a held step preserves the result on any finite list of commands |
| [shapes.ml](shapes.ml) and [shapes.antt](shapes.antt) | Mirroring a tree twice restores it. Its rightmost leaf after mirroring was its leftmost leaf |
| [main.ml](main.ml) | A separate native test observes `c`, `a`, `d` in that order. The application wiring is outside the tree proof |

The paired files share a stem. A companion proof imports the
translation with `from vox.Code use …`. Write a signature on a new
line as `law_function : …` for each exported function of interest.
The conclusion must be a path equality mentioning that function.
Use helper lemmas for intermediate results. The exact conclusion
and its strength are the author's responsibility.

Use `--json` to read the result or a diagnostic. An existing output
directory is never reused. A successful proof leaves the original
files under `source/`, the captured typed operations in `native.json`,
the generated `Code.antt`, the imported proofs in `Lib.antt`, a
replay log and `result.json`. Link the corresponding `.cmx` and
keep its `.o` and `.cmi` alongside it. Recompiling the original
source produces a different build. The offline check detects
changes to the local inputs and evidence. It cannot authenticate
another machine’s files. Use a fresh proof for that.

## What the reader understands

- Ordinary implementations with inferred interfaces or adjacent
  [explicit signatures](signals.mli). A `val` can carry the request
  `[@@vox.check]` or require a corresponding `law_f` in AnTT with
  `[@@vox.law]`. Expose the full type of each exported function.
  The signature can hide helper functions. Omit the `.mli` for
  the first two steps of the tutorial.
- Named
  positional functions, Boolean and polymorphic data, ordinary
  variants with positional fields, lists, options and products.
- Local bindings, constructors, exhaustive patterns, conditionals,
  resolved `not`, `&&`, `||`, equality on Booleans and closed
  variants without fields, and full calls to earlier functions.
- [Pure unary callbacks](../pipeline/), named functions and
  closures over immutable data. A caller that supplies an
  abstract callback owes purity, termination and determinism.
- Direct structural recursion on a matched argument. Each recursive
  call must pass a strictly smaller bound part at that position.
  Use `function` or an outer `match` on one parameter.
- For `[@@vox.check]`, a Boolean result. Standalone modules can
  [use arbitrary payloads](../data/). Vox splits one outer
  constructor per input. For lists, expect `[]` and `head :: tail`.
  For `--using`, automatic inputs are Booleans or closed variants
  without fields. The total case budget defaults to 4,096.
  Set `--cases N` for larger products. A budget failure leaves
  the check open. For induction in a standalone module, take
  `vox model FILE.ml --goal f` into `FILE.antt`.
- Use distinct names from ASCII letters, digits and underscores,
  starting with a letter. Avoid collisions with imported AnTT
  names. Unsupported constructs are errors. In particular, calling
  arbitrary library functions, sharing mutable values, effects
  and general recursion require more semantics. For [machine
  arithmetic](../arithmetic/), Vox uses a separate model.

See [the trusted boundary](../../ARCHITECTURE.md#authored-oxcaml-modules).
Run `make vox-programs JOBS=4` to install the command in an isolated
prefix and run the [positive and negative checks](check.py).
