# How far does a window reach?

Start with the [Guide](../../GUIDE.md#how-far-does-a-window-reach).
From a development checkout, [configure AnTT](../../GUIDE.md#configure-antt-once)
and put Vox on your path.

```sh
export PATH="$PWD/aurox:$PATH"
make vox-arithmetic JOBS=4
```

The test installs the package in isolation. It checks 23
statements with both kernels, including the scheduler, and
changes 32 source, target and evidence inputs. It compares the
native objects with an ordinary compilation. It also checks
65,536 signed pairs, 12,096 windows and 42 batches at domain
capacities 1, 2, 4 and 8 against a wider reference.

[Compare the cost of the proofs and the native batches](../../benchmarks/programs/ARITHMETIC.md).

## Try one at a time

```sh
cd examples/arithmetic
vox diagnose --module guard.ml --run
```

Expect exit status 1. [This guard](guard.ml) accepts a window
starting past the end of an empty array. Its sum wraps. Compare
the checks in [window.ml](window.ml). Each subtraction and sum
needs a proof even when the next expression would cancel it.

```sh
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-adjust.XXXXXXXX")
vox prove window.ml --out "$out/window"
vox prove adjust.ml --out "$out/adjust"
vox model share.ml --goal indivisible
vox prove share.ml --out "$out/share"
vox verify --module share.ml "$out/share"
```

| Program | What to inspect |
| --- | --- |
| [Window](window.ml) | Safety of the read, and the range of a clamped integer as a separate property |
| [Adjust](adjust.ml) | Two explicit wrapping operations, checked saturation, a parallel batch with missing adjustments |
| [Adjust’s interface](adjust.mli) | Reversibility and a property of every output bit |
| [Share](share.ml) | The missing integer case split in [share.antt](share.antt) |

To see the open goal, copy just `share.ml` into an empty
directory and run `vox prove share.ml` there. Expect V302. The
inequalities admit one half. A hand proof eliminates both
integer candidates. The [native client](main.ml) links all
three checked modules. [Additional tests](tests/native.ml)
exercise empty arrays, paired limits, shorter inputs and
aliased buffers.
