# Can a count overflow?

[Follow the exercise](../../GUIDE.md#can-a-count-overflow),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/letters
vox check box.ml
```

[The program](box.ml) counts letters. Vox proves that no count can
overflow, and four properties about the counts. The [test](test.t) has
counts that can overflow, which Vox refuses.
[The parcels](parcels.ml) are counted by a function that takes a test.
[The van](van.ml) adds up the weight and the number of the parcels in one record.
[The agenda](agenda.ml) merges calendars, and compares two of them event by event.
In [the lanes](lanes.ml), two lists swap places in every call.
[The route](route.ml) is a merge sort with proofs that it ends, puts the letters in order and keeps them all.
[The doors](doors.ml) are sorted by a quicksort, with the properties that its proof needs.
