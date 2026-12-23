# How much does a shared proof change the wait?

The greenhouse [station](../../examples/station/) has a parallel
sensor and two controllers. The fan and the lamp use the same
wire. Editing the lamp leaves the fan and the sensor untouched.
Editing the wire's law requires two new proofs. How much longer
does the second edit take?

Changing the shared proof took longer in all 32 pairs.
The median difference within a round was 1.30 seconds on the
Mac and 2.19 seconds in the Linux VM. The second proof nearly
doubles CPU time. The two controllers can run at the same time.
On the clock it cost 17% more on the Mac and 25% more in the VM.

## What changed in each run?

[Mac observations](data/station-mac.json) · [Linux observations](data/station-linux.json)

Use [96ab1de](https://github.com/querygraph/vox/commit/96ab1dea08a0dc487ed95eda3359e8978c76bfb5),
OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac has 18 physical
Xeon cores and runs AnTT in an eight-vCPU Colima guest. The Linux
experiment ran entirely inside that guest. We ran the experiments
separately on the same machine.

The [driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/project_cost.py) starts with one complete build in
a local store. Each of sixteen rounds launches eight processes,
one at a time, from the same checkout. Rotate the order of each
successive pair of rounds and reverse the order within each pair.

- A clean build runs `vox build` with one, two, four or eight jobs
  in a new output directory. These are cold proof stores on a
  running system. The OS can still cache files.
- A repeat asks for the exact same sources in the original store.
  It checks the tools and the evidence for all three modules.
- The client edit appends a unique comment to `lamp.ml`. The
  provider edit appends one to `wire.antt`. Each edit starts
  from the original sources. These changes force cache misses
  while keeping the meaning and the intended proof fixed.
- Offline `verify` checks the first selection against its
  saved evidence, current sources and driver. It assumes a
  trusted store and does not recompile or rerun either kernel.

Repeat and edit builds use eight jobs. Time the whole command
including process startup and JSON output. The wall, CPU and
instruction columns give medians of ratios to the **clean
eight-job** build in the same round. Smaller is better. Peak
memory is median maximum resident size reported by `/usr/bin/time`
in MiB. It does not sum concurrent workers. Local process
counters on the Mac exclude Docker service work, which is
included in wall time. The VM has no instruction counter here.

| System | Command | s min / median | Wall | CPU | Peak MiB | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | clean -j 1 | 35.267 / 35.813 | 2.95 | 0.84 | 207.9 | 0.99 |
| Mac | clean -j 2 | 25.625 / 26.377 | 2.17 | 0.88 | 279.8 | 0.99 |
| Mac | clean -j 4 | 15.765 / 16.003 | 1.32 | 0.94 | 247.5 | 1.00 |
| Mac | clean -j 8 | 11.937 / 12.175 | 1.00 | 1.00 | 301.2 | 1.00 |
| Mac | repeat | 1.020 / 1.049 | 0.09 | 0.06 | 85.9 | 0.19 |
| Mac | lamp.ml | 7.341 / 7.473 | 0.61 | 0.33 | 183.5 | 0.46 |
| Mac | wire.antt | 8.433 / 8.896 | 0.72 | 0.64 | 281.4 | 0.74 |
| Mac | verify | 0.437 / 0.441 | 0.04 | 0.01 | 34.7 | 0.04 |
| Linux VM | clean -j 1 | 36.156 / 36.783 | 2.65 | 0.85 | 167.6 | — |
| Linux VM | clean -j 2 | 26.726 / 27.540 | 1.97 | 0.89 | 219.3 | — |
| Linux VM | clean -j 4 | 16.514 / 16.921 | 1.21 | 0.94 | 256.8 | — |
| Linux VM | clean -j 8 | 13.396 / 13.903 | 1.00 | 1.00 | 231.4 | — |
| Linux VM | repeat | 1.697 / 1.772 | 0.13 | 0.07 | 122.3 | — |
| Linux VM | lamp.ml | 8.269 / 8.502 | 0.62 | 0.34 | 131.8 | — |
| Linux VM | wire.antt | 10.399 / 10.819 | 0.77 | 0.64 | 225.1 | — |
| Linux VM | verify | 0.473 / 0.497 | 0.04 | 0.01 | 36.1 | — |

On a clean build, going from one job to eight gave a median
paired speedup of 2.95× on the Mac and 2.65× in the VM.
An unchanged build was 11.63× and 7.89× faster than a fresh
eight-job build. The offline check was quicker still. Only the
build compares installed tool identities.

During round eleven in the VM, an unrelated compilation on
the host was using several cores. We kept every observation.
The median eight-job time was 13.78 s across rounds 1–10 and
16.21 s across 11–16. The paired speedup over one job moved
from 2.65× to 2.51×. The provider to client time ratio held
at 1.26× and 1.25× respectively. The cost of a shared edit
remained visible in both groups. Treat the speedup as specific
to this machine and load.

## Check what each timing bought

Reject a result unless exactly the expected modules rebuilt,
the source digests match the actual files, and each proof
reports both kernels with no axioms. Compare the statements,
dependency lists, proof tools, link order and native object
digests with the initial build on that host. There are fifteen
claims on the sensor and two on each controller. Both
controllers check the same provider law.

The [test](../../examples/station/test.t) separately
changes behavior. It replaces the wire, checks native clients
at four domain capacities, tests failures and compares incremental
results with a fresh rebuild. The measurement loop checks object
identity and omits client execution.

## Reproduce

[Set up OxCaml and AnTT](../../GUIDE.md#configure-antt-once).
From a clean checkout of that revision, run the following on
each host with the same Rattle tree and compiler switch.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-station.XXXXXXXX")
python3 -B benchmarks/programs/project_cost.py "$out/station.json" \
  --rounds 16
```
