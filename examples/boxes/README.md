# Can a property have a condition?

[Follow the exercise](../../GUIDE.md#can-a-property-have-a-condition),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/boxes
vox check boxes.ml
dir=$(vox build boxes.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/boxes.cmx" main.ml -o boxes &&
./boxes
```

```text
large large medium small
```

[The program](boxes.ml) sorts boxes, so that none stands on a smaller
one. Vox proves that every stack is safe and has the same boxes. The
[second program](tickets.ml) sorts support tickets, which have a number
as well as a priority. The [third](films.ml) sorts films by any order
that you pass. The [test](test.t) breaks the program in two ways, and shows what is
missing without a helping property.
