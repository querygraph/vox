# How to read a Vox program benchmark

The question is how much time it takes to get a checked object and
how fast that object runs. Each report identifies the measured
commit, the example, the timed inputs and its own checks. These
are measurements on one Mac and its Linux guest. We run the two
experiments separately. Both use OxCaml 5.4.0+ox. The Mac has 18
physical Xeon cores. It runs the two AnTT kernels in the same
Colima guest used for Linux measurements. The guest had eight
virtual CPUs for the earlier reports. Starting with the repeated
[latency experiment](LATENCY.md) in V55, it has sixteen. The
native comparisons still use at most eight domains. Compare
alternatives within each experiment, especially across this
change in the guest configuration.

## Check the program

The [build driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/build_cost.py) makes an initial build. Each
of ten rounds starts five separate commands. Rotate the order
every two rounds and reverse it in the second round of each pair.

| Command | What it does |
| --- | --- |
| `prove` | Compile the module and check its proof in a new directory with four jobs. |
| First build | Also identify the installed tools and publish into an empty local store. |
| Repeat | Ask for the original inputs with one or four workers reading tool files. Reuse a matching entry. |
| `verify` | Check the saved result offline against its inputs and the driver. |

An empty proof store can still benefit from cached files in the OS.
Repeat and offline checks trust the local record. Only the repeat
compares the installed tools. They both skip proof replay.

Check the requested claims and require both AnTT kernels without
axioms. Reject any unexpected change in the selected source,
capture, generated code, statements, proof tools or linkable
objects within the run. Test reuse on every call. The times in
the build table include process startup, output and store access.

The build table gives the minimum and median in seconds, then
four **ratios to a fresh proof**. For each metric divide by the
cost of `prove` in the same round. Report the median of those
ratios. Lower means less time, CPU, peak memory or instructions.

## Execute the object

The [native driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/trees.py) obtains a fresh proof for each
executable, verifies the evidence and independently compiles the
same files with `ocamlopt.opt -O3 -bin-annot`. Compare the
`.cmi`, `.cmx` and `.o` files before timing. Link the objects
from the verified build into the [client](runner.ml). The
provers play no part in this executable.

Each of twelve rounds rotates and reverses five configurations
by the same rule as for builds. The direct version is the
sequential baseline. One domain uses the library inline.
The remaining samples use capacities of two, four and eight.
A program report states when workers start and which result
checks are timed.

When a command uses `--pair`, two choices of arguments run
back to back for every domain count. Both use one executable.
Switch which comes first in alternate rounds. Require the same
checked code, driver and runtime. A pair of files records a
common experiment identifier and the sequence number of each
process. Reported speedups still compare a configuration with
its own direct baseline.

The [harness](runner.ml) prepares the inputs, exercises one
warm-up batch and runs a major collection. A timed loop then
executes sixteen batches, including the answer checks. Divide
the time by sixteen. The table gives minimum and median wall
milliseconds per batch. **Speed** is the reciprocal of the
median paired time ratio to direct execution. Higher is faster.
CPU and instruction counts are ratios to direct execution in
the same round. Lower is less work.

Peak memory is the median peak resident set of the process
in MiB. Allocated MiB are observed by [Gc.Memprof](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/native.ml)
in a separate untimed run with sampling rate one. Each worker
inherits the profile. That run includes one batch and worker
setup and teardown. These two memory figures measure different
things. An object allocated and freed repeatedly contributes
to the total every time.

## Counters and limits

Wall time includes the wait for Docker on Mac. CPU and
instructions on that host exclude work in Docker services.
For native clients wall and CPU cover the loop, peak resident
size and instructions cover the process. Peak sizes never
sum concurrent workers. A dash marks an unavailable instruction
counter. We keep every measured round. A different input,
workload, allocation rate or machine can change the ordering.

Each report links the observations and a command to rebuild
its tables. [The report tool](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/report.py) checks the order,
recomputes paired summaries and requires a common Vox driver.
On each host, workloads over the same recorded source must
agree on the checked statements, generated proof code, native
objects and runtime. This is a consistency check of local
measurements. To check the software independently, rerun the
experiment at its recorded commit.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/test_report.py
```
