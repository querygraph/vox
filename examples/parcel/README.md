# Which address wins?

With [AnTT configured](../../GUIDE.md#configure-antt-once),
start in the checkout.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/parcel
vox model parcel.ml --goal ready --split
vox check parcel.ml
vox prove parcel.ml --out checked --cases 11
vox verify --module parcel.ml checked
ocamlopt.opt -O3 -I checked checked/parcel.cmx main.ml -o send
./send
```

Expect a line with `Ada, Grace, return` and a second line
with `Deliver first to Ada`. The [Guide](../../GUIDE.md#which-address-wins)
explains the two generated properties and three additional
laws. Try exchanging the alternatives in `priority`.

From the root run `make vox-parcel JOBS=4` to test the
installed command. The test replays a missed stamp on a
compiled input and compares the verified object with a direct
build. The native client also checks physical sharing, which
is outside the proof.

[Measure the two batches](../../benchmarks/programs/STAMPING.md).
The sender keeps the address whether the parcel is already
stamped or has to be changed.
