# A project of 44 library modules

Use [the workbook chapter](../../GUIDE.md#which-functions-have-proofs)
to compare automatic properties, hand proofs and laws across
the Guide. Start from the repository root with
[AnTT configured](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
sh examples/workbook/assemble.sh workbook
cd workbook
vox check . --summary -j 4
vox check .
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o run &&
./run
```

[The script](https://github.com/querygraph/vox/blob/v0.7.2/examples/workbook/assemble.py) creates a directory. It never
updates an existing one. Edit your copy of `wire.antt`
and check again to see the effect on the two modules
that use it. The linked [native caller](main.ml) is
an ordinary program outside the project manifest.

[The test](test.t) checks the whole project, a change to a
shared proof and an incomplete proof. From the repository root run `make vox-workbook JOBS=4`.

[Measure the project check](../../benchmarks/programs/WORKBOOK.md).
Change one proof and follow the change through the two
callers without modifying any OxCaml.

[Compare sharing the reader](../../benchmarks/programs/PREPARATION.md).
Two driver revisions check the same 44 targets. A fresh
check has one reader per invocation. An entirely reused
check needs none.
