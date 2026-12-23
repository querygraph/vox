# Is this a name?

[Follow the exercise](../../GUIDE.md#is-this-a-name),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/names
vox check name.ml
dir=$(vox build name.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/name.cmx" main.ml -o names &&
./names
```

```text
x86_64 starts with x and has 4 digits
"let" is not a name
"64bit" is not a name
"two words" is not a name
"" is not a name
```

[The validator](name.ml) matches on characters and strings,
reads the first byte and scans the rest. Vox proves that
no read goes out of bounds and that the scan agrees with
`allowed` at every position.

Take `String.length s > 0 &&` out of `starts`. Run
`vox diagnose name.ml --run`. The empty string breaks it.
The [test](test.t) tries more faults, and compares every
function with a simple version on all 256 bytes and on
short strings.
