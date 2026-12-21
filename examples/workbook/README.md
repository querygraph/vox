# A project of 44 library modules

Use [the workbook chapter](../../GUIDE.md#which-functions-have-proofs)
to compare automatic properties, hand proofs and laws across
the Guide. Start from the repository root with
[AnTT configured](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/aurox:$PATH"
python3 -B examples/workbook/assemble.py workbook
cd workbook
vox check . --summary -j 4
vox check .
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o run &&
./run
```

[The script](assemble.py) creates a directory. It never
updates an existing one. Edit your copy of `wire.antt`
and check again to see the effect on the two modules
that use it. The linked [native caller](main.ml) is
an ordinary program outside the project manifest.

[The installed exercise](check.py) compares the summary
with every function in the full report. It checks a change
to a shared proof, an incomplete proof and the restored
version. From the repository root run `make vox-workbook JOBS=4`.

[Measure the project check](../../benchmarks/programs/WORKBOOK.md).
Change one proof and follow the change through the two
callers without modifying any OxCaml.

[Compare sharing the reader](../../benchmarks/programs/PREPARATION.md).
Two driver revisions check the same 44 targets. A fresh
check has one reader per invocation. An entirely reused
check needs none.
