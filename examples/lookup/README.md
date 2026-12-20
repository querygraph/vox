# Read the requested item

[Follow the exercise](../../GUIDE.md#did-i-read-the-right-item) in
a blank directory. Everything the programmer writes is in
[lookup.ml](lookup.ml) and [lookup.mli](lookup.mli).

With the [tools configured](../../GUIDE.md#configure-antt-once),
run these commands from the repository root.

```sh
vox check examples/lookup/lookup.ml
make vox-first JOBS=4
```

The installed test starts with a safe read that always selects
element zero. Adding the signature and the predicate exposes a
two-element counterexample. The test replays it on native code,
repairs the implementation, checks both claims and verifies the
saved evidence. It runs in an empty directory with Lean blocked.
