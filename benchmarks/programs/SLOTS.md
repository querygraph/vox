# What does it cost to return an answer in order?

When two callbacks fail, the caller sees the exception
from the smaller input index. Workers can finish in either
order. How much storage do we need for this guarantee?

The new runtime wins every multi-domain pair in this
experiment. At eight domains it roughly halves allocation
for the four checked programs. It also saves time when a
batch fails. The direct loop still wins many of the races
that matter to a caller.

## What changed

The [baseline](https://github.com/querygraph/vox/blob/039e5a2ee4b2d653b682987ddc16990a45f38d89/lib/parallel.ml)
allocates a success or error block for each callback.
[This version](../../lib/parallel.ml) uses one private
array. The first successful worker creates it with a real
answer. Later successes on that worker need no lock. All
the workers use the same table and fill disjoint cells.

Each worker keeps the least index where it saw a failure
and the exception it caught there. It reports at most once
under the batch mutex. Another minimum across the reports
finds the exception that a sequential loop would have raised.
Only a successful batch copies the array. The inline branch
still calls `Iarray.init`.

[Slots.antt](../../vox/proofs/Slots.antt) relates arbitrary
groupings of the same failures to the sequential result.
It checks the empty case, the upper limit, the exception
itself and the contents of the copied array. The typed
reader checks the bindings of the lock, table and reductions
and insists on one callback at the current index.
[The runtime assumptions](../../vox/suite/contract.ml)
include array operations, exception handling, disjoint
writes, completion and visibility. The proof trusts the
translation, compiler and memory model.

An [earlier attempt](https://github.com/querygraph/vox/blob/e2ee7dc4c7324f8723dfe98aac0814b906d6d3c0/lib/parallel.ml)
used one table for evaluated answers and another for
exceptions. That saved allocation on integer results.
At eight domains on the Linux guest the median paired
times for paint, ticks and fetch were 1.213, 1.099 and
1.093 times the original. We dropped that design. Both
comparisons used the same baseline.

## What we compared

[The harness](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/slot_cost.py) takes the two runtimes as
separate inputs. It builds and verifies two clients against
each one. It requires identical client contracts, calls,
interfaces, tools and test inputs. The runtime object and
the code binding for the scheduler must change. It also
checks the exact changes in the assumptions.

- [lines and paint](images.ml) number 262,144 pixels and
  paint them using a palette. The first starts new domains
  in every batch, the second keeps the pool.
- [ticks and fetch](meters.ml) increment optional readings
  and look up entries in a table. Both reuse a pool and
  produce 262,144 integers.
- [Six additional native tests](slot_probes.ml) link the same
  runtime used by the pixel example. They exercise chunks
  of one element (`tiny`), uneven work (`skew`), optional
  integers, floats and two distributions of exceptions.
  The sparse test fails at 65,000, 65,280 and 65,535. The
  dense test fails at every position from 257 on. These
  tests exercise 65,536 elements. They sit outside the
  source fragment checked by Vox.

Each successful batch checks every result. Each failing
batch checks the index on the exception. A direct loop and
the single-domain implementation stop when the callback
raises. The multi-domain implementation can finish later
callbacks before it reports a failure.

## Choosing a loop

There are 720 comparisons with more than one domain.
That is ten workloads, three capacities and twelve
pairs on each of two systems. Every one favored the
new runtime. Focus first on the four checked programs.
For each one, take the median of the paired time ratios.
The middle of those four ratios at two, four and eight
domains was 0.475, 0.559 and 0.601 on the Mac and
0.516, 0.657 and 0.793 on Linux.

At eight domains, a batch of paint went from 7.433 ms
minimum and 7.713 ms median to 3.802 and 4.125 ms on
the Mac. The Linux minimum and median went from 9.945
and 10.242 ms to 7.544 and 7.761 ms. Paint allocated
4.006 MiB, down from 8.006 MiB, on both systems.
The corresponding ratios for CPU time and peak resident
memory were 0.47 and 0.65 on the Mac, 0.69 and 0.70
in the guest. The Mac retired 36% as many instructions.
The guest did not provide instruction counts.

A speedup over an earlier pool gives only half the answer.
The new Mac medians for four and eight domains were
4.127 and 4.125 ms. Direct paint took 4.433 ms. The
Linux direct loop took 4.259 ms and beat every pool.
Direct ticks and fetch also beat every parallel run on
both hosts. An application can have a good reason to
keep a direct implementation.

The two failure workloads both raise at least once.
At eight domains, the sparse case allocated 0.506 MiB
instead of 2.006 MiB on either host. Even when many
callbacks raised, the batch needed just one record of
the earliest failure per worker. For that dense case,
the new runtime was 4.67 times as fast on the Mac and
2.92 times as fast in the guest. The sequential loop
can stop at 257 and skip almost the entire input.

## Why time a loop that bypasses the scheduler?

The direct float control on this Intel Mac got 6.1%
slower and the single-domain version got 7.3% slower.
A longer run of 24 pairs with 128 batches per sample
reproduced both slowdowns (9.7% and 8.9%). The direct
probe never calls `Parallel.init`. Both versions spent
almost exactly the same number of instructions.

To test how much the surrounding binary mattered, we
linked the same object files three ways. The table gives
median paired elapsed time, new divided by old. Smaller
than one means the new binary was faster.

| Link order | Direct | One domain | Eight domains |
| --- | ---: | ---: | ---: |
| probe | 1.089 | 1.085 | 0.374 |
| ordered | 0.913 | 0.898 | 0.329 |
| compare | 0.999 | 1.007 | 0.342 |

The first pair has the same executable hashes as the
main experiment. For the second pair the linker placed
the probe and selected library routines first. For the
third it also placed the runtime's internal comparison
routine at the same address in both executables.
The equality test visits the entire float array after
every batch. The direct slowdown reversed with the first
change and fell below 1% with the second. That shows
sensitivity to layout. It does not establish which CPU
effect is responsible. The parallel speedup survived both
experiments. The ordinary build uses the default link order.

[Rebuild the six executables](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/slot_layout.py) or inspect
[all three pairs](data/slots-layout-mac.json). These
orders are diagnostic controls specific to this host.

## Reading the numbers

In the main experiment each pair runs the old and new
binaries next to each other.
The order reverses on alternate rounds. A timed sample
contains 16 batches after one warm-up and a major collection.
The two main time columns are minimum and median milliseconds
per batch over 12 rounds. Wins count faster batches of 16.
Speed is the reciprocal of the median paired after/before
time ratio. Larger is faster. CPU, peak resident memory
and instructions are paired ratios with the new value in
the numerator. A dash means the host did not report that
counter. Allocation is measured separately, before and
after, for one cold batch including pool creation.

Direct runs bypass the scheduler. The one-domain runs use
the public API with a capacity of one. Both are controls.
These tables compare revisions at a fixed domain count.
They cannot tell you whether adding domains helps unless
you also compare with the direct time.

| System | Workload | Domains | Before ms | After ms | Wins | Speed | CPU | Peak RSS | Instructions | MiB allocated |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Darwin | lines | direct | 4.303 / 4.407 | 4.217 / 4.359 | 8/12 | 1.01× | 0.99 | 1.00 | 1.00 | 2.000 / 2.000 |
| Darwin | lines | 1 | 4.468 / 4.620 | 4.351 / 4.465 | 8/12 | 1.04× | 0.96 | 1.00 | 1.00 | 2.000 / 2.000 |
| Darwin | lines | 2 | 11.976 / 12.412 | 4.948 / 5.085 | 12/12 | 2.42× | 0.40 | 0.76 | 0.30 | 8.001 / 4.001 |
| Darwin | lines | 4 | 9.621 / 9.856 | 3.827 / 4.136 | 12/12 | 2.36× | 0.40 | 0.73 | 0.31 | 8.002 / 4.002 |
| Darwin | lines | 8 | 9.045 / 9.379 | 4.007 / 4.307 | 12/12 | 2.17× | 0.44 | 0.77 | 0.31 | 8.004 / 4.004 |
| Darwin | paint | direct | 4.399 / 4.538 | 4.280 / 4.433 | 10/12 | 1.03× | 0.97 | 1.00 | 1.00 | 2.000 / 2.000 |
| Darwin | paint | 1 | 4.446 / 4.609 | 4.577 / 4.719 | 3/12 | 0.98× | 1.02 | 1.00 | 1.00 | 2.001 / 2.001 |
| Darwin | paint | 2 | 11.194 / 12.018 | 4.926 / 5.197 | 12/12 | 2.30× | 0.43 | 0.80 | 0.32 | 8.002 / 4.002 |
| Darwin | paint | 4 | 8.015 / 8.319 | 3.804 / 4.127 | 12/12 | 2.00× | 0.45 | 0.63 | 0.35 | 8.003 / 4.003 |
| Darwin | paint | 8 | 7.433 / 7.713 | 3.802 / 4.125 | 12/12 | 1.87× | 0.47 | 0.65 | 0.36 | 8.006 / 4.006 |
| Darwin | ticks | direct | 5.931 / 6.032 | 5.890 / 5.982 | 8/12 | 1.01× | 0.99 | 1.00 | 1.00 | 2.000 / 2.000 |
| Darwin | ticks | 1 | 5.787 / 5.935 | 5.814 / 5.876 | 8/12 | 1.00× | 1.00 | 1.00 | 1.00 | 2.001 / 2.001 |
| Darwin | ticks | 2 | 14.091 / 14.518 | 7.263 / 7.508 | 12/12 | 1.94× | 0.47 | 0.81 | 0.47 | 8.002 / 4.002 |
| Darwin | ticks | 4 | 10.952 / 11.146 | 6.617 / 6.939 | 12/12 | 1.62× | 0.50 | 0.71 | 0.52 | 8.003 / 4.003 |
| Darwin | ticks | 8 | 10.088 / 10.367 | 6.552 / 6.930 | 12/12 | 1.50× | 0.50 | 0.71 | 0.53 | 8.006 / 4.006 |
| Darwin | fetch | direct | 6.727 / 6.829 | 6.698 / 6.797 | 7/12 | 1.00× | 1.00 | 1.00 | 1.00 | 2.000 / 2.000 |
| Darwin | fetch | 1 | 6.728 / 6.839 | 6.691 / 6.773 | 9/12 | 1.01× | 0.99 | 1.00 | 1.00 | 2.001 / 2.001 |
| Darwin | fetch | 2 | 15.345 / 15.627 | 7.879 / 8.234 | 12/12 | 1.91× | 0.49 | 0.81 | 0.48 | 8.002 / 4.002 |
| Darwin | fetch | 4 | 11.657 / 11.732 | 6.957 / 7.321 | 12/12 | 1.62× | 0.54 | 0.66 | 0.52 | 8.003 / 4.003 |
| Darwin | fetch | 8 | 10.075 / 10.885 | 6.939 / 7.426 | 12/12 | 1.46× | 0.53 | 0.68 | 0.53 | 8.006 / 4.006 |
| Darwin | tiny | direct | 0.641 / 0.651 | 0.673 / 0.680 | 2/12 | 0.95× | 1.05 | 1.00 | 1.00 | 0.500 / 0.500 |
| Darwin | tiny | 1 | 0.627 / 0.652 | 0.659 / 0.668 | 1/12 | 0.98× | 1.03 | 1.00 | 1.00 | 0.501 / 0.501 |
| Darwin | tiny | 2 | 6.008 / 6.199 | 4.187 / 4.345 | 12/12 | 1.42× | 0.71 | 0.49 | 0.40 | 2.002 / 1.002 |
| Darwin | tiny | 4 | 6.219 / 6.733 | 4.187 / 4.286 | 12/12 | 1.57× | 0.64 | 0.55 | 0.40 | 2.003 / 1.003 |
| Darwin | tiny | 8 | 6.486 / 6.717 | 3.829 / 3.872 | 12/12 | 1.73× | 0.57 | 0.51 | 0.41 | 2.006 / 1.006 |
| Darwin | skew | direct | 10.948 / 11.023 | 10.971 / 11.124 | 4/12 | 0.99× | 1.01 | 1.00 | 1.00 | 0.500 / 0.500 |
| Darwin | skew | 1 | 10.983 / 11.113 | 11.006 / 11.154 | 4/12 | 1.00× | 1.00 | 1.20 | 1.00 | 0.501 / 0.501 |
| Darwin | skew | 2 | 7.436 / 7.647 | 6.127 / 6.264 | 12/12 | 1.23× | 0.83 | 0.47 | 0.81 | 2.002 / 1.002 |
| Darwin | skew | 4 | 4.480 / 4.561 | 3.522 / 3.555 | 12/12 | 1.29× | 0.82 | 0.52 | 0.81 | 2.003 / 1.003 |
| Darwin | skew | 8 | 3.243 / 3.389 | 2.400 / 2.501 | 12/12 | 1.36× | 0.79 | 0.55 | 0.81 | 2.006 / 1.006 |
| Darwin | option | direct | 1.525 / 1.553 | 1.552 / 1.576 | 2/12 | 0.99× | 1.01 | 1.00 | 1.00 | 1.000 / 1.000 |
| Darwin | option | 1 | 1.540 / 1.569 | 1.545 / 1.566 | 6/12 | 1.00× | 1.00 | 1.00 | 1.00 | 1.001 / 1.001 |
| Darwin | option | 2 | 3.118 / 3.208 | 1.876 / 1.948 | 12/12 | 1.67× | 0.59 | 0.68 | 0.61 | 2.502 / 1.502 |
| Darwin | option | 4 | 2.471 / 2.628 | 1.394 / 1.494 | 12/12 | 1.77× | 0.58 | 0.63 | 0.62 | 2.503 / 1.503 |
| Darwin | option | 8 | 2.389 / 2.561 | 1.509 / 1.626 | 12/12 | 1.59× | 0.57 | 0.67 | 0.64 | 2.506 / 1.506 |
| Darwin | float | direct | 0.523 / 0.545 | 0.546 / 0.583 | 1/12 | 0.94× | 1.06 | 1.00 | 1.00 | 1.500 / 1.500 |
| Darwin | float | 1 | 0.521 / 0.542 | 0.562 / 0.581 | 2/12 | 0.93× | 1.07 | 1.00 | 1.00 | 1.501 / 1.501 |
| Darwin | float | 2 | 2.898 / 2.963 | 0.608 / 0.704 | 12/12 | 4.15× | 0.19 | 0.50 | 0.20 | 3.002 / 2.002 |
| Darwin | float | 4 | 2.036 / 2.162 | 0.660 / 0.743 | 12/12 | 2.86× | 0.22 | 0.52 | 0.21 | 3.003 / 2.003 |
| Darwin | float | 8 | 1.865 / 1.959 | 0.702 / 0.761 | 12/12 | 2.52× | 0.21 | 0.46 | 0.22 | 3.006 / 2.006 |
| Darwin | sparse | direct | 0.590 / 0.617 | 0.580 / 0.603 | 9/12 | 1.02× | 0.98 | 1.00 | 1.00 | 0.500 / 0.500 |
| Darwin | sparse | 1 | 0.595 / 0.612 | 0.572 / 0.591 | 12/12 | 1.04× | 0.96 | 1.00 | 1.00 | 0.501 / 0.501 |
| Darwin | sparse | 2 | 2.098 / 2.296 | 0.553 / 0.605 | 12/12 | 3.74× | 0.27 | 0.33 | 0.30 | 2.002 / 0.502 |
| Darwin | sparse | 4 | 1.664 / 1.702 | 0.418 / 0.431 | 12/12 | 3.95× | 0.26 | 0.32 | 0.31 | 2.003 / 0.503 |
| Darwin | sparse | 8 | 1.517 / 1.585 | 0.359 / 0.413 | 12/12 | 3.88× | 0.25 | 0.34 | 0.31 | 2.006 / 0.506 |
| Darwin | dense | direct | 0.128 / 0.135 | 0.129 / 0.140 | 4/12 | 0.98× | 1.02 | 1.00 | 1.00 | 0.500 / 0.500 |
| Darwin | dense | 1 | 0.124 / 0.138 | 0.125 / 0.137 | 6/12 | 1.00× | 1.00 | 1.00 | 1.00 | 0.501 / 0.501 |
| Darwin | dense | 2 | 2.921 / 3.050 | 0.748 / 0.771 | 12/12 | 3.95× | 0.25 | 0.39 | 0.30 | 3.496 / 1.996 |
| Darwin | dense | 4 | 2.071 / 2.157 | 0.442 / 0.457 | 12/12 | 4.74× | 0.24 | 0.40 | 0.29 | 3.497 / 1.998 |
| Darwin | dense | 8 | 1.568 / 1.703 | 0.343 / 0.371 | 12/12 | 4.67× | 0.25 | 0.45 | 0.30 | 3.500 / 2.001 |

| System | Workload | Domains | Before ms | After ms | Wins | Speed | CPU | Peak RSS | Instructions | MiB allocated |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Linux | lines | direct | 4.254 / 4.317 | 4.194 / 4.305 | 8/12 | 1.00× | 1.00 | 1.00 | — | 2.000 / 2.000 |
| Linux | lines | 1 | 4.040 / 4.160 | 4.211 / 4.242 | 1/12 | 0.98× | 1.02 | 1.00 | — | 2.000 / 2.000 |
| Linux | lines | 2 | 12.124 / 12.779 | 6.031 / 6.648 | 12/12 | 1.88× | 0.50 | 0.61 | — | 8.001 / 4.001 |
| Linux | lines | 4 | 10.338 / 10.704 | 5.721 / 6.099 | 12/12 | 1.75× | 0.55 | 0.82 | — | 8.002 / 4.002 |
| Linux | lines | 8 | 10.985 / 11.540 | 7.681 / 8.152 | 12/12 | 1.42× | 0.65 | 0.97 | — | 8.004 / 4.004 |
| Linux | paint | direct | 4.158 / 4.325 | 4.129 / 4.259 | 6/12 | 1.00× | 1.00 | 1.00 | — | 2.000 / 2.000 |
| Linux | paint | 1 | 4.726 / 4.869 | 4.354 / 4.607 | 12/12 | 1.05× | 0.95 | 1.00 | — | 2.001 / 2.001 |
| Linux | paint | 2 | 11.734 / 12.263 | 5.288 / 5.530 | 12/12 | 2.24× | 0.45 | 0.69 | — | 8.002 / 4.002 |
| Linux | paint | 4 | 8.755 / 8.902 | 5.431 / 5.645 | 12/12 | 1.58× | 0.57 | 0.56 | — | 8.003 / 4.003 |
| Linux | paint | 8 | 9.945 / 10.242 | 7.544 / 7.761 | 12/12 | 1.33× | 0.69 | 0.70 | — | 8.006 / 4.006 |
| Linux | ticks | direct | 5.190 / 5.303 | 5.179 / 5.281 | 8/12 | 1.00× | 1.00 | 1.00 | — | 2.000 / 2.000 |
| Linux | ticks | 1 | 5.150 / 5.231 | 5.079 / 5.171 | 10/12 | 1.02× | 0.98 | 1.00 | — | 2.001 / 2.001 |
| Linux | ticks | 2 | 12.906 / 13.480 | 6.702 / 6.869 | 12/12 | 1.97× | 0.45 | 0.74 | — | 8.002 / 4.002 |
| Linux | ticks | 4 | 10.765 / 11.007 | 7.080 / 7.475 | 12/12 | 1.47× | 0.58 | 0.68 | — | 8.003 / 4.003 |
| Linux | ticks | 8 | 11.885 / 12.222 | 9.959 / 10.510 | 12/12 | 1.17× | 0.73 | 0.74 | — | 8.006 / 4.006 |
| Linux | fetch | direct | 6.005 / 6.142 | 5.990 / 6.172 | 6/12 | 1.00× | 1.00 | 1.00 | — | 2.000 / 2.000 |
| Linux | fetch | 1 | 5.928 / 6.111 | 5.978 / 6.133 | 4/12 | 0.99× | 1.01 | 1.00 | — | 2.001 / 2.001 |
| Linux | fetch | 2 | 13.947 / 14.396 | 7.443 / 7.646 | 12/12 | 1.91× | 0.48 | 0.76 | — | 8.002 / 4.002 |
| Linux | fetch | 4 | 11.448 / 11.645 | 7.562 / 7.932 | 12/12 | 1.47× | 0.59 | 0.64 | — | 8.003 / 4.003 |
| Linux | fetch | 8 | 12.129 / 12.602 | 10.151 / 10.444 | 12/12 | 1.20× | 0.71 | 0.71 | — | 8.006 / 4.006 |
| Linux | tiny | direct | 0.704 / 0.723 | 0.699 / 0.723 | 6/12 | 1.00× | 1.00 | 1.01 | — | 0.500 / 0.500 |
| Linux | tiny | 1 | 0.707 / 0.713 | 0.667 / 0.679 | 11/12 | 1.06× | 0.95 | 1.00 | — | 0.501 / 0.501 |
| Linux | tiny | 2 | 5.492 / 5.950 | 4.407 / 4.517 | 12/12 | 1.32× | 0.76 | 0.51 | — | 2.002 / 1.002 |
| Linux | tiny | 4 | 7.017 / 7.283 | 4.771 / 4.884 | 12/12 | 1.49× | 0.65 | 0.51 | — | 2.003 / 1.003 |
| Linux | tiny | 8 | 8.030 / 8.233 | 4.976 / 5.125 | 12/12 | 1.62× | 0.56 | 0.61 | — | 2.006 / 1.006 |
| Linux | skew | direct | 11.677 / 11.806 | 11.683 / 11.806 | 7/12 | 1.00× | 1.00 | 1.00 | — | 0.500 / 0.500 |
| Linux | skew | 1 | 11.671 / 11.799 | 11.678 / 11.830 | 3/12 | 0.99× | 1.01 | 1.00 | — | 0.501 / 0.501 |
| Linux | skew | 2 | 8.042 / 8.297 | 6.881 / 7.025 | 12/12 | 1.18× | 0.85 | 0.50 | — | 2.002 / 1.002 |
| Linux | skew | 4 | 5.263 / 5.414 | 4.508 / 4.672 | 12/12 | 1.16× | 0.86 | 0.52 | — | 2.003 / 1.003 |
| Linux | skew | 8 | 4.739 / 4.844 | 3.889 / 4.014 | 12/12 | 1.22× | 0.85 | 0.61 | — | 2.006 / 1.006 |
| Linux | option | direct | 1.353 / 1.382 | 1.348 / 1.379 | 6/12 | 1.00× | 1.00 | 1.01 | — | 1.000 / 1.000 |
| Linux | option | 1 | 1.316 / 1.353 | 1.312 / 1.342 | 7/12 | 1.01× | 0.99 | 1.00 | — | 1.001 / 1.001 |
| Linux | option | 2 | 3.136 / 3.278 | 1.969 / 2.048 | 12/12 | 1.61× | 0.62 | 0.68 | — | 2.502 / 1.502 |
| Linux | option | 4 | 3.199 / 3.333 | 2.490 / 2.653 | 12/12 | 1.27× | 0.79 | 0.62 | — | 2.503 / 1.503 |
| Linux | option | 8 | 4.569 / 4.696 | 3.835 / 4.120 | 12/12 | 1.13× | 0.88 | 0.67 | — | 2.506 / 1.506 |
| Linux | float | direct | 0.683 / 0.699 | 0.662 / 0.704 | 7/12 | 1.01× | 0.99 | 1.00 | — | 1.500 / 1.500 |
| Linux | float | 1 | 0.664 / 0.692 | 0.671 / 0.699 | 6/12 | 0.99× | 1.01 | 1.00 | — | 1.501 / 1.501 |
| Linux | float | 2 | 3.079 / 3.177 | 0.936 / 0.998 | 12/12 | 3.14× | 0.26 | 0.43 | — | 3.002 / 2.002 |
| Linux | float | 4 | 2.551 / 2.651 | 1.248 / 1.321 | 12/12 | 2.01× | 0.34 | 0.49 | — | 3.003 / 2.003 |
| Linux | float | 8 | 3.286 / 3.385 | 1.928 / 2.150 | 12/12 | 1.62× | 0.44 | 0.52 | — | 3.006 / 2.006 |
| Linux | sparse | direct | 0.721 / 0.754 | 0.757 / 0.796 | 1/12 | 0.95× | 1.06 | 1.00 | — | 0.500 / 0.500 |
| Linux | sparse | 1 | 0.723 / 0.758 | 0.750 / 0.757 | 5/12 | 0.99× | 1.01 | 1.00 | — | 0.501 / 0.501 |
| Linux | sparse | 2 | 2.194 / 2.409 | 0.739 / 0.795 | 12/12 | 3.06× | 0.32 | 0.36 | — | 2.002 / 0.502 |
| Linux | sparse | 4 | 2.113 / 2.218 | 0.817 / 0.883 | 12/12 | 2.52× | 0.35 | 0.38 | — | 2.003 / 0.503 |
| Linux | sparse | 8 | 2.856 / 3.021 | 1.242 / 1.346 | 12/12 | 2.28× | 0.35 | 0.39 | — | 2.006 / 0.506 |
| Linux | dense | direct | 0.194 / 0.205 | 0.189 / 0.205 | 7/12 | 1.01× | 0.98 | 1.00 | — | 0.500 / 0.500 |
| Linux | dense | 1 | 0.196 / 0.208 | 0.186 / 0.210 | 5/12 | 0.99× | 1.03 | 1.00 | — | 0.501 / 0.501 |
| Linux | dense | 2 | 3.079 / 3.315 | 0.938 / 0.988 | 12/12 | 3.35× | 0.29 | 0.41 | — | 3.496 / 1.996 |
| Linux | dense | 4 | 2.508 / 2.634 | 0.721 / 0.758 | 12/12 | 3.54× | 0.30 | 0.40 | — | 3.497 / 1.998 |
| Linux | dense | 8 | 2.839 / 3.068 | 0.915 / 1.032 | 12/12 | 2.92× | 0.32 | 0.48 | — | 3.500 / 2.001 |

## Reproduce

Use the [experiment environment](README.md). With both
revisions available in your local Git clone, run the
following from the root of the repository.

```sh
set -eu
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-slots.XXXXXXXX")
mkdir "$out/before" "$out/after"
git archive 039e5a2ee4b2d653b682987ddc16990a45f38d89 | tar xf - -C "$out/before"
git archive 01e2bf308fcf72cc184d3e14170029a7d6d9e9b2 | tar xf - -C "$out/after"
(
  cd "$out/after"
  export PATH="$PWD/_build/install/default/bin:$PATH"
  export PYTHONPATH="$PWD/vox"
  export LEANOX_MAX_DOMAINS=8
  python3 -B benchmarks/programs/slot_cost.py "$out/trial.json" \
    --before "$out/before" --rounds 12 --runs 16
  python3 -B benchmarks/programs/slot_report.py "$out/trial.json"
)
```

To reconstruct the main tables from [Mac](data/slots-mac.json)
and [Linux](data/slots-linux.json) data in this checkout, run

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/slot_report.py \
  benchmarks/programs/data/slots-{mac,linux}.json
python3 -B benchmarks/programs/test_slot_report.py
```

## Checking the float control

For [the second Mac run](data/slots-control-mac.json)
we selected only the float probe and kept the four
client builds. The program hashes matched the first run.
The command below takes the place of the first Python
command in the checkout above. It runs 24 pairs with
128 batches in each sample.

```sh
export PYTHONPATH="$PWD/benchmarks/programs:$PWD/vox"
python3 -B - "$out/before" "$out/recheck.json" <<'PY'
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from unittest.mock import patch
import slot_cost as costs
import slot_report as report

probe = {"float": costs.workloads()["float"]}
with patch.object(costs, "workloads", return_value=probe):
    with TemporaryDirectory() as tmp:
        result = costs.collect(Path(tmp).resolve(), Path(sys.argv[1]).resolve(), 24, 128)
    print(report.render(result))
    with Path(sys.argv[2]).open("x") as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write("\n")
PY
```

For the link order experiment, copy
[slot_layout.py](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/slot_layout.py) from this directory to
`$out` before entering the archived checkout. From
`$out/after`, using the same environment as the float
control, the command on an Intel Mac is

```sh
python3 -B "$out/slot_layout.py" "$out/layout.json" --before "$out/before"
```
