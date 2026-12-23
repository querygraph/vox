# Pick an item from each available bin

[Build from a blank directory](../../GUIDE.md#do-two-reads-agree)
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and run from the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/inventory
vox model bins.ml --goal batch
vox check bins.ml
dir=$(vox build bins.ml -j 4) &&
vox verify --module bins.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/bins.cmx" main.ml -o inventory &&
./inventory
```

```text
3 -> 2
3 -> 3
1 -> 1
```

Each worker uses [a record at its array position](bins.ml).
A successful pick leaves at least the floor. The
[postcondition](bins.mli) and [law](bins.antt) both
protect locked bins. To see the difference between them,
remove `not b.locked &&` from `available`.

[The test](test.t) also shows why we prove
equality only for reads of the same field from the same
array at equal indices. From the repository root, run
`make vox-inventory JOBS=4` to check 162 bins and 26,896
index pairs with one, two, four and eight domains.

[Compare the two parallel calls](../../benchmarks/programs/BINS.md).
One returns records and one checks the pick in the worker.
Both clients inspect every answer.
