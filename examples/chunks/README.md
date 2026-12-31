# Break a formula

Follow [the exercise](../../GUIDE.md#break-a-formula). Check
[the formula](chunks.ml) in a fresh directory with the
[proof tools configured](../../GUIDE.md#configure-antt-once).

```sh
vox diagnose chunks.ml --run
vox check chunks.ml
```

The file has the safe way to count chunks. Write the formula that
everybody knows in its place, `(n + grain - 1) / grain`, and the first
command answers with an input for which the addition leaves the range of
an `int`.

Run `make vox-chunks JOBS=4` from the checkout to try
[these steps](test.t).
