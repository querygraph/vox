# Print a complete album

A single `album.ml` suffices for automatic induction. Its
property says that every tile is filled. The [interface](album.mli)
also requires an authored law. The [proof](album.antt) checks
that printing the pages gives the correct layout and the same
photos in order, with a default wherever one was missing.

[Start from scratch](../../GUIDE.md#can-vox-do-induction-for-me).
With [AnTT configured](../../GUIDE.md#configure-antt-once),
compare the two versions from the repository root.

```sh
export PATH="$PWD/aurox:$PATH"
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-album.XXXXXXXX")
cp examples/album/album.ml "$work/"
vox prove "$work/album.ml" --out "$work/automatic" --cases 3
vox model "$work/album.ml" --goal filled --split
cp examples/album/album.mli examples/album/album.antt examples/album/main.ml "$work/"
cd "$work"
vox prove album.ml --out checked
vox verify --module album.ml checked
dir=$(vox build album.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/album.cmx" main.ml -o album &&
./album
```

```text
complete false -> true
(oak, (sky, pine))
```

Try swapping the two recursive calls in `fill`. Every tile is
still filled. Only the preservation law catches this change.
See [how Vox chooses an induction variable](../../ARCHITECTURE.md#induction-over-one-input).

Run `make vox-album JOBS=4` from the checkout root. The
[installed test](check.py) checks both versions, verifies that
a failed proof publishes no native object, tests the optional
native counterexample and compares objects from both builds
of the completed album. The [native reference](tests/native.ml)
enumerates every shape through six tiles with three possible
contents per tile and two fallback values.

[Compare balanced and deep albums](../../benchmarks/programs/INDUCTION.md)
with identical photos in the same order. Each batch has
1,024 albums of 256 tiles each.
