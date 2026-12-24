# Can one property help another?

[Follow the exercise](../../GUIDE.md#can-one-property-help-another),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/filter
vox check filter.ml
dir=$(vox build filter.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/filter.cmx" main.ml -o filter &&
./filter
```

```text
4 steps: true false
```

[The program](filter.ml) compiles a mail filter to steps for a small
machine. Vox proves that the steps give the answer of the filter, for
every filter and every mail. The [test](test.t) breaks the compiler, and
it has laws about lists and numbers that build on each other.
[The screen](screen.ml) of a mail program needs no laws about lists,
because Vox writes them. [The outbox](outbox.ml) shows that a fast
function does the same as a simple one.
