# Can a record mix a choice with a number?

[Follow the exercise](../../GUIDE.md#can-a-record-mix-a-choice-with-a-number),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/crossing
vox check signal.ml
dir=$(vox build signal.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/signal.cmx" main.ml -o crossing &&
./crossing
```

```text
amber for 3 seconds
red for 30 seconds
green for 25 seconds
amber for 3 seconds
red and amber true, green and amber false
```

[The signal](signal.ml) has a light and the seconds left.
`tick` counts one second, and `follows` says what that
means. The [test](test.t) breaks each part of it, and runs
the compiled program through all 58 seconds.
