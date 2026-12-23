# Open an account and reserve a slot

[Build the example from scratch](../../GUIDE.md#what-should-a-reservation-change)
or configure [AnTT](../../GUIDE.md#configure-antt-once) and
run from the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/quotas
vox model quota.ml --goal reserve
vox check quota.ml
dir=$(vox build quota.ml -j 4) &&
vox verify --module quota.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/quota.cmx" main.ml -o open_slots &&
./open_slots
```

```text
0/-1
0/0
1/1
1/3
```

The caller keeps the old record. If a slot is available, the
returned record has one more slot in use. [The postcondition](quota.mli)
and the [implementation](quota.ml) share a guard. Remove
`not q.paused &&` and check the file again. The guard still
agrees with itself but [the law](quota.antt) should fail.

From the root, run `make vox-quotas JOBS=4`. The [installed
exercise](test.t) also reproduces an increment beyond
`max_int` and a missing reservation. The native test compares
all three fields of a reservation at both machine limits.

[Measure the two parallel calls](../../benchmarks/programs/QUOTAS.md).
Both open accounts with the same limits. Only one caller
keeps the new records.
