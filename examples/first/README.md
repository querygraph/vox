# Who gets the last seat?

Ada’s invitation has expired. Ben has none. Cleo and Dana both
qualify. A worker can see Dana first, but the program must print
`Cleo`. [Write the decision](../../GUIDE.md#a-decision-with-an-independent-rule)
yourself, or run the three files here.

| File | What you write |
| --- | --- |
| [decision.ml](decision.ml) | The four outcomes, an independent rule and the property that they agree |
| [decision.antt](decision.antt) | A proof that a missing invitation rules someone out, whatever the expiration flag says |
| [main.ml](main.ml) | The queue, the call to the decision and the request for one name |

With [the library installed](../../GUIDE.md#install-the-library-and-the-command)
and [AnTT configured](../../GUIDE.md#choose-a-linux-host), run

```sh
cd examples/first
vox check decision.ml
dir=$(vox build decision.ml) &&
ocamlfind ocamlopt -package aurox -linkpkg \
  -I "$dir" "$dir/decision.cmx" main.ml -o first &&
./first
```

The executable links the object that Vox just checked. Aurox
supplies the separate ordering guarantee. You still need to check
that `main.ml` supplies the arguments in the right order. [The
test](test.t) also makes two deliberate mistakes.
