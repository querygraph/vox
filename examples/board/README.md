# Where is that square?

[Follow the exercise](../../GUIDE.md#where-is-that-square),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/board
vox check board.ml
dir=$(vox build board.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/board.cmx" main.ml -o board &&
./board
```

```text
(2, 0) holds x
(2, 1) holds !
(3, 0) holds ?
```

[The board](board.ml) keeps its rows in one string, and
multiplies to find a square. A property says that no two
squares share a position. The [test](test.t) makes four
mistakes, and compares the compiled program with a list of
rows.
