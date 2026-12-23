# What goes on the badge?

[Follow the exercise](../../GUIDE.md#what-goes-on-the-badge),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/badges
vox check badges.ml
dir=$(vox build badges.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/badges.cmx" main.ml -o badges &&
./badges
```

```text
Welcome, Ada 
Welcome back, Acme **
Welcome back, Guest ***
```

[The badges](badges.ml) always have a title, even if a guest
gives no name. The [test](test.t) makes four mistakes,
compares the compiled program with a direct answer for 210
guests, and checks a photo that keeps its pixels in a record.
