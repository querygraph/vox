# Who still owns the badge?

[Start from scratch](../../GUIDE.md#two-flags-with-the-same-type)
or use the examples here with [AnTT configured](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/aurox:$PATH"
cd examples/records
vox check badge.ml
vox model badge.ml --goal closed
vox prove badge.ml --cases 36 --out checked
vox verify --module badge.ml checked
dir=$(vox build badge.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/badge.cmx" main.ml -o badges &&
./badges
```

```text
before true false, after false
Alice, Bob, Alice
new owner 42
```

There are two Boolean fields, one role and an owner of any
type. Each automatic proof covers twelve combinations.
Try [swapping the flags](badge.ml) in `issue`. Run
`vox diagnose badge.ml --run` to see a compiled call that
violates `correct`. Undo that edit.

[The first handwritten proof](badge.antt) says that after
suspension nobody in the result can enter. A function that
loses every badge can still have that property. The last
proof requires the owners of the result to agree with the
owners of the input in the same order, including duplicates.

Run `make vox-records JOBS=4` from the repository root.
The [installed test](check.py) tries four faulty programs
and one unfinished proof, verifies the evidence offline and
compares native objects and short lists. See
[how the fields are selected](../../ARCHITECTURE.md#immutable-records).

[Compare two batches](../../benchmarks/programs/RECORDS.md)
with the same 262,144 badges and a shared pool. One client
compares every field and the other uses `closed`.
