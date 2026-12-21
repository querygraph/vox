# Word boundaries in parallel

[Try this example from a blank directory](../../GUIDE.md#can-two-workers-fill-the-same-array).
The [program](words.ml) receives one Boolean per character.
A space is true. A word starts when a non-space follows a
space or is the first character of the input.

At a boundary, two workers may need the same input bit.
Each writes only its own positions. `mark` divides a
private array between workers, waits for them and returns
an immutable copy. `direct` uses an immutable map.
`per_item` lets the parallel initializer collect each
callback's result. All three have the same [rule](words.mli).

Run `make vox-words JOBS=4` in the repository environment.
[The installed test](check.py) checks the exact scheduler
objects, alters the range endpoints, replays an unsafe read
and shows how a plausible change invents an extra word.
It also checks a fresh batch with an explicit AnTT proof.
[The native comparison](tests/native.ml) uses a running
previous-character flag to check 2,119 arrays at each of
four domain counts.

[Measure the two ways to return an array](../../benchmarks/programs/WORDS.md).
Each timing includes checking the result against an independent scan.
