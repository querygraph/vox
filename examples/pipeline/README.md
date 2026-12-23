# One traversal or two?

[Start from a blank directory](../../GUIDE.md#can-one-pass-replace-two)
or run the example in this checkout after
[configuring AnTT](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/pipeline
vox model pipeline.ml --goal keeps_length
vox prove pipeline.ml --cases 2 --out checked
vox verify --module pipeline.ml checked
dir=$(vox build pipeline.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/pipeline.cmx" main.ml -o example &&
./example
```

Expect `off, on, on`. Use a fresh proof directory on another run.
The [interface](pipeline.mli) requests a length property and
a hand proof about [the implementation](pipeline.ml). Read
[the equality](pipeline.antt) to see that it quantifies over
all three types and both functions. A client supplying callbacks
must ensure they are pure, total and deterministic. A function
that prints, raises or diverges would fall outside the proof.

Try a broken implementation with a trusted source.

```sh
sed 's/f x :: map/f x :: f x :: map/' pipeline.ml |
  vox diagnose pipeline.ml --stdin --run
```

The identity function and a one-element list suffice to
demonstrate failure. [The test](test.t) also
exchanges the first two results. Only the equality catches
that mistake. From the checkout root, use `make vox-pipeline JOBS=4`.

[Compare one pass with two](../../benchmarks/programs/FUSION.md)
when processing 262,144 optional readings. Both versions
use the same two total callbacks.
