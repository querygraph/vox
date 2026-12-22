# Did the signal rise?

[Start in a blank directory](../../GUIDE.md#can-i-split-a-loop-without-changing-the-answer).
A reading higher than its predecessor gets a true flag.
The [original map](edges.ml) gives an answer for every
position. Keep the original when you change the loop.
The [public signature](edges.mli) names the reference
used for each replacement.

For the [seven readings](main.ml), `1`, `4` and `5`
are higher than their immediate predecessors. A worker
starting at 4 can read position 3 on the immutable input.
It writes only its own range of output flags.

Run `make vox-edges JOBS=4` in the repository environment.
The [installed tests](check.py) build the program, check
both kernels, change an interface and try a one-position
proof by hand. A deliberate bug loses the first rise of
the second range. Another example distinguishes the first
difference on a native run from a later proof failure.

[The native caller](tests/native.ml) compares a sequential
scan with all four implementations. It tries 1,152 schedules
at each of four capacities including empty inputs, a short
last range, equal values and both integer limits.

[Time the four versions](../../benchmarks/programs/EDGES.md).
Each timed batch checks all 262,144 flags against a separate
comparison of adjacent inputs.
