# What is left after a division?

[Follow the exercise](../../GUIDE.md#what-is-left-after-a-division),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/clock
vox check clock.ml
dir=$(vox build clock.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/clock.cmx" main.ml -o clock &&
./clock
```

```text
00:00:00
12:34:56
00:34:56
```

[The clock](clock.ml) turns seconds into hours, minutes and
seconds, and back again. Two properties say that nothing is
lost in either direction. The [test](test.t) breaks four parts of
it, and compares the compiled program with a count through
all 86,400 seconds of a day.
