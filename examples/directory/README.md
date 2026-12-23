# Can a function call itself?

[Follow the exercise](../../GUIDE.md#can-a-function-call-itself),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/directory
vox check directory.ml
dir=$(vox build directory.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/directory.cmx" main.ml -o directory &&
./directory
```

```text
Edsger
Ada
Unknown
```

[The search](directory.ml) halves a sorted list until it finds
a number. Its rule says that the position is right, and the
proof also says that the search ends. The [test](test.t) makes
four mistakes, and compares the compiled program with a scan.
