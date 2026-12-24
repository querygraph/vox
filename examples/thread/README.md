# Can I count what is in a tree?

[Follow the exercise](../../GUIDE.md#can-i-count-what-is-in-a-tree),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/thread
vox check thread.ml
dir=$(vox build thread.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/thread.cmx" main.ml -o thread &&
./thread
```

```text
5 99+ 1
```

In [the program](thread.ml), a comment has a list of replies, and each
reply is a comment too. Vox proves that the count stays between 1 and
100, however deep the thread is. The [test](test.t) leaves out a limit
and counts in other trees as well.
