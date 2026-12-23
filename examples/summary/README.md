# What happened today?

[Follow the exercise](../../GUIDE.md#can-i-summarize-a-day-in-one-pass),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/summary
vox check summary.ml
dir=$(vox build summary.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/summary.cmx" main.ml -o summary &&
./summary
```

```text
from -1 to 31
latest 8
above 30: true, above 31: false
moved: true
```

[Three folds](summary.ml) keep a record, an option and a
Boolean. The last function compares two records with `<>`.
All of the proofs are automatic.

Replace `n < 0` by `n < -1` in `latest`. Run
`vox diagnose summary.ml --run` to see an array that ends
with an invalid reading. The [test](test.t) tries more
faults and shows which comparisons Vox refuses. It also
compares each function with a version on lists.
