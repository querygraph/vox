# Which row contains this pixel?

[Follow the example in the Guide](../../GUIDE.md#which-row-contains-this-pixel).
With [the tools ready](../../GUIDE.md#build-and-run-vox), run
these commands from this directory.

```sh
vox prove rows.ml --out checked
vox verify --module rows.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx checked/aurox__Parallel.cmx checked/rows.cmx main.ml -o image
./image
```

The [caller](main.ml) has eight pixels and three columns.
The first line numbers each row. The second looks up
the color for that row.

```text
0 0 0 1 1 1 2 2
13 13 13 41 41 41 97 97
```

Read [the interface](rows.mli) first. The caller supplies
a positive width. Both [functions](rows.ml) owe an answer
at each position, including the short last row. In a copy
of the first callback, try `(i + 1) / width` and run
`vox diagnose rows.ml --run` on that trusted example.

From the repository root, `make vox-rows JOBS=4` runs the
[installed tests](check.py). The [reference loop](tests/native.ml)
counts columns without division.

[Compare numbering and coloring](../../benchmarks/programs/ROWS.md).
The two operations use the same width and row calculation.
The second uses the result as an index.

[Compare two versions of the runtime](../../benchmarks/programs/SLOTS.md).
Both run the same pixel functions. The experiment also tries
callbacks that can fail at many different positions.
