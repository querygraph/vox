# How long after I change a call?

Click **Verify limit** in the [volume example](../../editors/vscode/example/volume.ml).
Now change the argument of `display` at the bottom. That edit
changes what the program prints. Does it also change the proof?

The proof still applies to the selected function. On the Intel
Mac the median wait for this edit fell from 4.259 seconds to
2.313. On Linux it fell from 4.123 to 2.506 seconds. The
new driver was faster in all sixteen pairs.

## Six requests in one editor session

| Request | Source | What the experiment checks |
| --- | --- | --- |
| fresh | Original program | Prove the helpers and the selected function with both kernels. |
| repeat | No change | Audit the existing result. |
| edit | Replace the call `limit 101` with `limit 37`. | Produce a different native object with the same AnTT inputs. |
| changed | Start from the original and replace `level > 100` with `level >= 100`. | Get a new proof. The comparison changed even though the result still satisfies the contract. |
| mistake | Start from the original and return 99 in place of 100. | Refuse the claim. Report V110 for input 101 with observed value 99. |
| repair | Restore the program with `>=`. | Audit the existing proof for that exact program. |

The [driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/editor_cost.py) compares
[the previous editor](https://github.com/querygraph/vox/tree/f61ea4125a8169c7dfd8adcaefbf6560684da791)
and [the new one](https://github.com/querygraph/vox/tree/683e5f7cf9447617d7f9be912bb92aac9d081654).
Each gets its own empty directory and one new worker per round.
We use the source command `vox editor --progress` with two jobs
and the installed AnTT checkers. These times include compiling
and checking the requests. They exclude the VS Code interface.
[Try it in the editor](../../GUIDE.md#what-if-i-only-change-the-caller).

In the **edit** row both versions send the entire module to
OxCaml. The new one can reuse an earlier run of the two
kernels when the proof files, claims, environment and selection
match. It still audits the new compilation and publishes a
fresh record. Neither version verifies the printing function.

In the [installed VSIX test](https://github.com/querygraph/vox/blob/v0.7.2/editors/vscode/test/portable.js),
we also compare the actual `Code.antt` file and the types
of the statements. Both the old and new comparisons satisfy
the same contract. Their statement types agree but the
generated definitions differ. A match on declaration types
alone could miss that change.

Every successful check must report the selected names, the
expected source snapshot, both kernels and zero axioms. For
each host we check that the two versions agree across rounds
on the proof statements, tools and native objects.

## The wait for each request

Each cell gives the minimum and median over eight rounds.
The ratio is the median of current divided by previous in
the same round. Smaller is faster for time rows. The order of
the two drivers alternates. We ran the systems separately.

### Intel Mac

| Action | previous | current | Ratio |
| --- | ---: | ---: | ---: |
| fresh s | 6.624 / 6.670 | 6.546 / 6.664 | 0.994 |
| repeat s | 0.759 / 0.768 | 0.766 / 0.768 | 1.002 |
| edit s | 4.202 / 4.259 | 2.268 / 2.313 | 0.536 |
| changed s | 4.165 / 4.298 | 4.138 / 4.299 | 0.994 |
| mistake s | 1.419 / 1.436 | 1.419 / 1.428 | 1.001 |
| repair s | 0.783 / 0.796 | 0.781 / 0.791 | 0.992 |
| session s | 18.149 / 18.399 | 16.064 / 16.329 | 0.892 |
| CPU s | 16.143 / 16.294 | 15.686 / 15.760 | 0.972 |
| Peak MiB | 172.375 / 172.879 | 172.379 / 173.076 | 1.000 |
| G instructions | 113.737 / 113.789 | 112.639 / 112.700 | 0.990 |

### Linux x86-64 guest

| Action | previous | current | Ratio |
| --- | ---: | ---: | ---: |
| fresh s | 6.553 / 6.599 | 6.565 / 6.616 | 1.000 |
| repeat s | 0.767 / 0.778 | 0.766 / 0.774 | 0.999 |
| edit s | 4.103 / 4.123 | 2.482 / 2.506 | 0.606 |
| changed s | 4.083 / 4.132 | 4.108 / 4.164 | 1.007 |
| mistake s | 1.578 / 1.600 | 1.581 / 1.601 | 1.001 |
| repair s | 0.769 / 0.774 | 0.764 / 0.772 | 0.997 |
| session s | 18.027 / 18.083 | 16.399 / 16.493 | 0.910 |
| CPU s | 23.470 / 23.558 | 21.626 / 21.714 | 0.922 |
| Peak MiB | 179.480 / 179.734 | 179.484 / 179.674 | 1.000 |

The change saved a median of 1.981 seconds per caller edit
on the Mac and 1.629 seconds on Linux when we subtract
within each pair. Paired ratios put the reduction at 46%
and 39%. Every other request had a median ratio within
1% of the old time. Both drivers found the wrong volume.

One caller edit in six requests reduced the elapsed time for
the session by 11% on the Mac and 9% on Linux. The respective
CPU reductions were 3% and 8%. Peak resident memory had a
paired ratio of 1.000 on both systems at the precision shown.
Mac instruction counts fell 1%.

The separate [bundled extension](../../editors/vscode/)
also ran on an Apple Silicon Mac. In one check of the
installed package, a fresh proof took 8.501 seconds, an
unchanged repeat took 0.210, a new startup call took 0.770
and a changed definition took 6.294. These are individual
observations under Docker emulation. Use the paired
measurements above to compare versions.

A request runs from sending the command to reading its reply.
The whole session includes worker start and shutdown. CPU,
peak resident memory and retired instructions cover the
session as measured on that host. Peak memory does not add
up concurrent processes. Docker work on the Mac contributes
to elapsed time but runs outside the timed process tree.
The Linux guest runs AnTT directly. It did not report an
instruction count.

## Reproduce

Read the [Mac measurements](data/editor014-mac.json) and
[Linux measurements](data/editor014-linux.json) from a
checkout containing this report.

```sh
export PYTHONPATH="$PWD/vox"
for system in mac linux; do
  python3 -B benchmarks/programs/editor_cost.py \
    "benchmarks/programs/data/editor014-$system.json" --show
done
```

To repeat the experiment, use the compiler and proof tools
from [the Guide](../../GUIDE.md). Use the same tools for
both drivers. Run from a clone with the two measured commits.

```sh
work=$(mktemp -d)
mkdir "$work/previous" "$work/current"
git archive f61ea4125a8169c7dfd8adcaefbf6560684da791 | tar xf - -C "$work/previous"
git archive 683e5f7cf9447617d7f9be912bb92aac9d081654 | tar xf - -C "$work/current"
(
  cd "$work/current"
  export PYTHONPATH="$PWD/vox"
  python3 -B benchmarks/programs/editor_cost.py "$work/timings.json" \
    --reference "$work/previous" --jobs 2 --rounds 8
)
```
