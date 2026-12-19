# Who gets the last seat?

Ada’s invitation has expired. Ben has none. Cleo and Dana both
qualify. A worker can see Dana first, but the program must print
`Cleo`. [Start from a blank directory](../../GUIDE.md#getting-started-from-a-blank-directory)
to write the example yourself, or run the four files here.

| File | What you write |
| --- | --- |
| [decision.ml](decision.ml) | The four outcomes of the OxCaml decision |
| [Spec.antt](Spec.antt) | An independent specification using conjunction and negation |
| [Law.antt](Law.antt) | A proof that a missing invitation rules someone out, whatever the expiration flag says |
| [main.ml](main.ml) | The queue, the call to the decision and the request for one name |

With [the library installed](../../GUIDE.md#install-the-library-and-the-command)
and [AnTT configured](../../GUIDE.md#choose-a-linux-host), run this
from the Vox root. The subshell leaves the checkout clean.

```sh
export PATH="$PWD/aurox:$PATH"
(
  set -eu
  demo=$(mktemp -d "${TMPDIR:-/tmp}/first-vox.XXXXXXXX")
  cp examples/first/*.ml examples/first/*.antt "$demo/"
  cd "$demo"
  vox prove "$PWD" --out "$PWD/checked" -j 4
  cat checked/Lib.antt
  ocamlfind ocamlopt -package aurox -linkpkg -I checked \
    checked/decision.cmx main.ml -o first
  ./first
)
```

In `Lib.antt`, find the generated `keep` and `agrees`. Each clause
of `agrees` checks that one row of the compiled decision gives the
answer in your specification. Your law applies that theorem to
`false` and an arbitrary expiration flag. Both AnTT kernels check
the result. This path uses no Lean.

The executable links the object that Vox just checked. Aurox
supplies the separate ordering guarantee. You still need to check
that `main.ml` supplies the arguments in the right order. Run
`make vox-first JOBS=4` at the root to exercise the example and
three [deliberate errors](check.py).
