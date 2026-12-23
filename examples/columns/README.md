# Which rows do the columns represent?

Read [the walkthrough](../../GUIDE.md#what-belongs-in-the-result)
or run this version with the [proof tools](../../GUIDE.md#configure-antt-once)
configured. From the checkout root, use a new directory for the
fresh proof.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/columns
vox model columns.ml --goal split
vox prove columns.ml --cases 2 --out checked
vox verify --module columns.ml checked
dir=$(vox build columns.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/columns.cmx" main.ml -o table &&
./table
```

Expect `oak, elm, oak = 4, 2, 7`. The [interface](columns.mli)
asks for a postcondition and a law. Vox proves the postcondition
by induction on the input to [the operation](columns.ml). The
[companion](columns.antt) proves that joining the two lists
reconstructs the input exactly.

From the repository root, `make vox-columns JOBS=4` runs the
[installed checks](test.t). They drop a value, exchange two
keys, test a handwritten replacement of the generated proof,
then link two clients against the checked object.

[Compare the two clients](../../benchmarks/programs/COLUMNS.md).
One reads both columns side by side. The other builds a new
list of pairs. Both check every key and value in order, even
when keys repeat.
