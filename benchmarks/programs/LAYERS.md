# What does a private edit cost under three layers?

The [checkout](../../examples/checkout/) has four modules. The cart
relies on the price, the checkout on the cart, and the receipt on
both the price and the cart. Change how the price is computed and
its callers keep their proofs. How much waiting does that save?

Very little here. The median private edit took 0.91× as long as a
first build on the Mac and 0.99× in the Linux VM. The callers skip
both kernels, but the price still needs its own proof, and the
kernels had been checking all four modules side by side anyway.
A build with no change took 0.20× as long on both.

| System | Build | s min / median | Wall | CPU | Instructions |
| --- | --- | --- | ---: | ---: | ---: |
| Mac | first build -j 4 | 18.06 / 18.75 | 1.00 | 1.00 | 1.00 |
| Mac | first build -j 1 | 36.98 / 40.82 | 2.14 | 0.93 | 0.99 |
| Mac | repeat | 3.51 / 3.84 | 0.20 | 0.16 | 0.23 |
| Mac | private edit | 15.82 / 17.13 | 0.91 | 0.95 | 0.98 |
| Mac | changed rule | 17.80 / 20.17 | 1.02 | 1.03 | 1.15 |
| Linux VM | first build -j 4 | 21.38 / 24.46 | 1.00 | 1.00 | 1.00 |
| Linux VM | first build -j 1 | 39.34 / 50.42 | 1.94 | 0.95 | — |
| Linux VM | repeat | 4.45 / 5.17 | 0.20 | 0.12 | — |
| Linux VM | private edit | 20.13 / 25.59 | 0.99 | 0.82 | — |
| Linux VM | changed rule | 20.24 / 31.83 | 1.43 | 1.29 | — |

Each ratio compares a build with the **first build at four jobs** in
the same round, and is the median over four rounds. Smaller is better.
Four jobs gave a paired speedup of 2.14× over one job on the Mac and
1.94× in the VM. CPU and instructions on the Mac leave out the kernels,
which run in a container. The VM has no instruction counter here.

[Mac observations](data/layers-mac.json) · [Linux observations](data/layers-linux.json)

## What changed in each run?

- A first build starts with an empty store, at one or four jobs.
- A repeat asks for the same sources again.
- The private edit moves the quantity at which the discount starts.
  The rule stays the same. Vox recompiles the three callers and
  reuses their kernel runs, because their AnTT is identical.
- The changed rule lowers the limit and both prices. All four
  modules need new proofs.

The last three use four jobs and one store. Every edit has new bytes,
so no earlier build can answer it. The [driver](layer_cost.py) refuses
a round unless exactly the expected modules were proved or recompiled,
both kernels passed with no axioms, and only the changed rule altered
what a caller proved.

We used Vox at 4b2987de, OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac
has 18 physical Xeon cores. The VM runs on the same machine, and we
measured the two one after the other.

## Why did some rule changes take much longer?

In the last two rounds the changed rule took 6 to 26 seconds longer
than the private edit, on both hosts. In the first two they were
within 5 seconds of each other. We kept every round.

We can explain only part of it. We proved `cart.ml` on its own on the
Mac three times for each edit, against prices already lowered.

| Prices | Whole proof, s | Arithmetic search, s | Kernels, s |
| --- | ---: | ---: | ---: |
| 49 and 48 | 7.4 to 8.2 | 0.6 | 3.3 to 3.9 |
| 48 and 47 | 8.1 to 9.1 | 0.3 | 4.2 to 4.8 |
| 47 and 46 | 9.2 to 12.1 | 1.6 to 1.9 | 3.9 to 6.0 |
| 46 and 45 | 8.8 to 10.4 | 1.2 to 1.4 | 4.0 to 4.7 |

So the numbers in a rule change the work by a second or two for one
module. That is too little for the longest builds, and we haven't found
the rest. Another 3 to 4 seconds of every run went to compiling, most
of it to build Vox's own reader of typed code.

Four rounds are enough to see that a private edit saves little here.
They are too few to say what a typical rule change costs.

## Reproduce

[Set up OxCaml and AnTT](../../GUIDE.md#configure-antt-once).
From a clean checkout, run this on each host.

```sh
set -eu
export PATH="$PWD/aurox:$PATH"
export PYTHONPATH="$PWD/vox"
make vox-package JOBS=4
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-layers.XXXXXXXX")
python3 -B benchmarks/programs/layer_cost.py "$out/layers.json" --rounds 4
```

Check the saved observations and print the table with

```sh
PYTHONPATH="$PWD/vox" python3 -B benchmarks/programs/test_layer_report.py
PYTHONPATH="$PWD/vox" python3 -B benchmarks/programs/layer_report.py
```
