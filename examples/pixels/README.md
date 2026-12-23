# Read the blue channel

[Start with the two calculations in the Guide](../../GUIDE.md#which-channel-did-we-read).
`rgb.ml` finds a channel by multiplying a pixel number by
three and adding two. `rgb.mli` requires agreement with a
specification that uses addition. A valid pixel may still
have no byte at that position. The read checks the row length.

Run from the repository root with [AnTT configured](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
vox check examples/pixels/rgb.ml
vox model examples/pixels/rgb.ml --goal blue
make vox-pixels JOBS=4
```

The [test](test.t) checks all 65,536 offsets, thirteen row
lengths and six settings per row. It also asks both kernels
to check opposite products with factors 257 and −257 and a
stride of 1,024. It replays three native failures. The wrong
but safe green offset fails the postcondition. An unrestricted
product overflows. An overflowing operand of a zero product
still needs to be safe.

The scheduler proof assumes an active pool on its owning
coordinator without another batch running. The proof of
`gather` covers safe access and the checked parallel call.
The native test compares the selected bytes. `audit` proves
the offset calculation itself for every request.

[Compare gathering and checking](../../benchmarks/programs/PIXELS.md).
The benchmark sends the same pixel requests to a worker
that returns readings and a worker that checks offsets.
