# Measuring Vox

These are measurements of released versions. Up to 0.7.2 the scripts
that made them, and the Python driver that they needed, are at the tag of
[Vox 0.7.2](https://github.com/querygraph/vox/tree/v0.7.2/benchmarks).
Check out that tag to repeat one. The programs and all raw
samples are also [here](benchmarks/).

## Replaying the 0.8.1 downloads

0.8.1 adds license notices and the sources of GMP. Nothing that reads or proves a
program changed since 0.8.0, whose runs are below.

The unit tests, the suite and all examples passed again on an Intel Mac and in an
x86-64 Linux guest. The installer test passed on both and on Apple silicon, and
the extension passed its test in VS Code on the Intel Mac. The proofs were not
repeated on Apple silicon.

## Replaying the 0.8.0 downloads

There is one VSIX for each kind of computer now, and each was built
on its own kind. `make vox-release` runs the checks. There are no receipts
any more, and no separate archive of proofs, because both came from
the Python tools that 0.8.0 doesn't have.

On an Intel Mac and in an x86-64 Linux guest, the unit tests and all
example suites passed. Both AnTT kernels checked the 163 claims
of the suite without axioms, and every statement is the reviewed one.
A test compares what Vox says about OCaml's library functions with
compiled code, on 308,040 calls.

The packaged extension passed its test in VS Code on the Intel Mac.
It approves a rule, weakens it and expects `V306` with a passing proof.
It also runs the TypeSec demo. The installer and the first checks of the
Guide passed on the Intel Mac and on a Debian 12 that has a compiler
and Docker, but no Dune and no Node.

The archive of Aurox built from a fresh unpacking, and its tests passed.

Both installed downloads checked eight examples of the 0.7.2 tag, on
the Intel Mac and with the same checker image. The table has the median
of three rounds in seconds. Every round used an empty folder, and the
two versions took turns at going first.

| File | 0.7.2, first check | 0.8.0 | 0.7.2, unchanged file | 0.8.0 |
| --- | ---: | ---: | ---: | ---: |
| `records/badge.ml` | 9.52 | 5.28 | 1.91 | 0.76 |
| `bounds/cursor.ml` | 8.14 | 4.19 | 1.62 | 0.77 |
| `limiter/limiter.ml` | 10.51 | 6.42 | 1.64 | 0.92 |
| `lookup/lookup.ml` | 7.75 | 4.05 | 1.57 | 0.78 |
| `data/pack.ml` | 8.67 | 4.85 | 1.60 | 0.75 |
| `optional/readings.ml` | 10.13 | 5.81 | 1.60 | 0.77 |
| `programs/signals.ml` | 8.64 | 4.97 | 1.59 | 0.75 |
| `window/window.ml` | 10.75 | 6.25 | 1.65 | 0.81 |

## Replaying the 0.7.2 downloads

0.7.2 changes the VS Code extension and its request to the
driver, so it had a shorter check than 0.7.1. The package replay
passed on macOS and an x86-64 Linux guest before publication,
from clean clones of the tagged commit. Both produced the same
five archives byte for byte. Check the [macOS receipt](benchmarks/0.7.2/macos-replay.json)
and [Linux receipt](benchmarks/0.7.2/linux-replay.json).

Both AnTT kernels checked 163 application claims at one and eight
jobs, and 101 of those statements in the unpacked package. Lean and
`leanchecker` checked three scheduler facts. The files inside the
proof archive and the checker image are identical to those in 0.7.1.

The released VSIX passed the full VS Code test on an Intel Mac with
its own interpreter and checker image. That test approves a rule,
weakens it and expects `V306` with a passing proof. It also runs the
TypeSec demo. The installer test passed on macOS.

We did not run the 57 installed example suites or the vault comparison
again, and we did not test this version on Apple Silicon.

| Download | SHA-256 |
| --- | --- |
| `aurox-0.7.2.tar.gz` | `5084856988e54e90cf6029bb3705d9587745f8eed12f201266d45ce3885abff2` |
| `vox-0.7.2-proofs.tar.gz` | `6cc0b6d0bc38ad6bd2dc20c665b2e4be04ff412dbe6f1a851e4934c07439e569` |
| `vox-0.7.2.vsix` | `add29266c1b896d4d955245c21fcd97c29494b62ec05dbf64c8b7b8f53d25fe2` |
| `vox-antt-linux-amd64.tar.gz` | `9eed10cb494f9a5b7b0c7551765ea4f341ee1efc4f582ee9faee5582cc852dc3` |
| `vox-antt-debian-sources.tar` | `01659881bf8bd3f377b8b77381d3a657ffb6ac718584a258a231454c2578729d` |
| `receipt.json` | `f14d5753668b31a5a9e49a53a41b6ceaaec519661c74d4d521b35566238c5e9b` |

## Replaying the 0.7.1 downloads

The full release check ran on macOS and an x86-64 Linux guest
before publication, from clean clones of the tagged commit.
All 57 installed example suites passed on both hosts. Both produced the
same Aurox and proof archives, VSIX, checker image and Debian
sources byte for byte. Check the [macOS receipt](benchmarks/0.7.1/macos-replay.json)
and [Linux receipt](benchmarks/0.7.1/linux-replay.json).

Both AnTT kernels checked 163 application claims with no axioms,
at one and eight jobs. The unpacked package checked 101 of those
same statements at eight jobs. Lean and `leanchecker` checked
three scheduler facts. The files inside the proof archive and
the checker image are identical to those in 0.7.0. The archive
name and folder carry the new version, so its hash changed.
The Linux gate also compared 1,412 vault replies, requests
and audits.

The one-job runs used no workers. At eight jobs each host had
a capacity of eight and seven workers handled 368 calls across
96 batches, in the full and standalone runs alike.

| Download | SHA-256 |
| --- | --- |
| `aurox-0.7.1.tar.gz` | `589a1379b2cf0535895768d217ed67d9e091904363ae4f74ba9d3af376193c7e` |
| `vox-0.7.1-proofs.tar.gz` | `9b0ad7ac09ce310baf02b7237bcdfe26db95bc8e1f5b6faf09024e57c7f35347` |
| `vox-0.7.1.vsix` | `b8a31fac3247ba4a7413464431a566f973e7010a906e988ee642d74ba193d86d` |
| `vox-antt-linux-amd64.tar.gz` | `9eed10cb494f9a5b7b0c7551765ea4f341ee1efc4f582ee9faee5582cc852dc3` |
| `vox-antt-debian-sources.tar` | `01659881bf8bd3f377b8b77381d3a657ffb6ac718584a258a231454c2578729d` |
| `receipt.json` | `050994f7325a22c4708dd83fe1ab93e81d20a9e53bbf2f8fb60f2c6f2a98db0a` |

We downloaded the seven public files again and compared them
with the tested ones. The installer test used the public VSIX's
bytes on macOS. The VS Code exercise from the
public 0.7.1 VSIX passed on Intel and Apple Silicon, with
TypeSec's eleven examples and 82 claims on both.

From the [tagged checkout](https://github.com/querygraph/vox/tree/v0.7.1),
put all seven [release files](https://github.com/querygraph/vox/releases/tag/v0.7.1)
in one directory and copy the two receipts from the default
branch, as [for 0.7.0](#replaying-the-070-downloads). Then run
`python3 -B benchmarks/verify_release.py` with that directory.

## Replaying the 0.7.0 downloads

[The two release runs](release/0.7.0.md) used macOS
and an x86-64 Linux guest. Both produced the same Aurox and proof archives, VSIX,
checker image and Debian sources byte for byte. Check the [macOS receipt](benchmarks/0.7.0/macos-replay.json)
and [Linux receipt](benchmarks/0.7.0/linux-replay.json).

After the introductory Guide exercises, both hosts checked
the repository at one and eight jobs and the unpacked
package at eight. Both AnTT
kernels checked 163 application claims with no axioms. The
standalone package checked 101 of those same statements.
The full check also used Lean and `leanchecker` on three
scheduler facts. The individual example modules have their
own reports outside these totals.

On the release tag, 54 of 56 installed example suites passed on
each host. Two suites failed. In `vox-programs` a rejected
attribute in `signals.mli` was reported in `signals.ml`. In
`vox-circuit` the test changed Dune to force a rebuild after the
reader had switched to invoking `ocamlc.opt` directly. We ran
the proof and packaging steps independently on the unchanged
tag. The downloads still contain the tagged code.

With the fixes on main, each host passed all 56 installed suites,
eleven native reader tests, the repository and standalone replays
and the evidence check. Both produced the same five archives.
The proof archive, Docker image and Debian sources retained their
release hashes. The Aurox package and VSIX contain the new driver,
so their hashes changed. Use the tag to reproduce the downloads.

Both vault checks compared 1,412 replies, requests and audits.
We also checked the installed TypeSec 1.1.0 policy on macOS.
Using the public VSIX in VS Code on Intel and Apple Silicon,
we ran eleven TypeSec examples, checked 82 claims in both
AnTT kernels and reproduced both rejected edits. Those claims
belong to the demo and have a separate report.

The one-job runs used no workers. The table shows available
capacity, worker count and calls handled by workers across
96 batches at eight jobs. Scheduling can change the last
number. The snapshot test verifies exactly 1,024 committed
updates per writer and checks that retained views stay stable.

| System | Full | Standalone |
| --- | ---: | ---: |
| macOS | 8 / 7 / 368 | 8 / 7 / 368 |
| Linux | 8 / 7 / 368 | 8 / 7 / 368 |

| Download | SHA-256 |
| --- | --- |
| `aurox-0.7.0.tar.gz` | `dfd674e4380a35ad743c48418bfcf762b6561884d8afaa4298ae02a4b8c492ef` |
| `vox-0.7.0-proofs.tar.gz` | `7876e2d62d6f7e0b1494d0ed3cb47488bb8e398ff2da37e3424a252d096fcca1` |
| `vox-0.7.0.vsix` | `30866d5eea54960b466733f58f273e04348d8888e8b7327389d1c0527b55d8bd` |
| `vox-antt-linux-amd64.tar.gz` | `9eed10cb494f9a5b7b0c7551765ea4f341ee1efc4f582ee9faee5582cc852dc3` |
| `vox-antt-debian-sources.tar` | `01659881bf8bd3f377b8b77381d3a657ffb6ac718584a258a231454c2578729d` |
| `receipt.json` | `b5e3d3855321a730efff3a10d5a0e0d9011d12f25d8f2df2d00f210867a97648` |

From the [tagged checkout](https://github.com/querygraph/vox/tree/v0.7.0),
put all seven [release files](https://github.com/querygraph/vox/releases/tag/v0.7.0)
in the same directory. The public receipt is the macOS one.
The two records were committed after the tag. In a fresh clone,
copy just these two files from the default branch.

```sh
git fetch origin main
git restore --source=FETCH_HEAD -- benchmarks/0.7.0
PYTHONPATH=vox:tools:benchmarks python3 -B benchmarks/verify_release.py \
  /path/to/downloads
```

Omit the directory for an offline check of the two committed
records. We changed each binary asset, the receipt and the checksum
list separately and confirmed that the command rejected each
change. For a fresh proof replay, [follow the Guide](GUIDE.md#reproduce-a-release).

## Replaying the 0.6.0 downloads

[The two release runs](release/0.6.0.md) used macOS
and an x86-64 Linux guest. Both produced the same two archives,
byte for byte. Check the [macOS receipt](benchmarks/0.6.0/macos-replay.json)
and [Linux receipt](benchmarks/0.6.0/linux-replay.json).

Each host ran 34 installed example suites and the introductory
Guide exercises. Each checked the full repository at one and
eight jobs and the unpacked package at eight. Both AnTT
kernels checked 163 application claims with no axioms. The
standalone package checked 101 of those same statements.
The full check also used Lean and `leanchecker` on three
scheduler facts. The individual example modules have their
own reports outside these totals.

Each run included the [whole project](benchmarks/programs/WORKBOOK.md),
[parallel row numbers](benchmarks/programs/ROWS.md) and
[checks on adjacent readings](benchmarks/programs/NEIGHBORS.md).
An extra macOS run paired the installed Aurox package with
TypeSec 1.1.0 and the policy revision from the Guide.

The one-job runs used no workers. The table shows available
capacity, worker count and calls handled by workers across
96 batches at eight jobs. Scheduling can change the last
number. The snapshot test verifies exactly 1,024 committed
updates per writer and checks that retained views stay stable.

| System | Full | Standalone |
| --- | ---: | ---: |
| macOS | 8 / 7 / 368 | 8 / 7 / 368 |
| Linux | 8 / 7 / 368 | 8 / 7 / 368 |

| Download | SHA-256 |
| --- | --- |
| `aurox-0.6.0.tar.gz` | `6ce85b67a0f1a1b33c0864f16996286b0a43bc7786ce1c6ba352a2e010fcd384` |
| `vox-0.6.0-proofs.tar.gz` | `eaca42e138dae90c51eb19ff582557a4e99257d0dce4877d3ff0a445b7914bce` |
| `receipt.json` | `b71c34508b69bc62a91f54a3bbdb16fb6bc2ea8035aa15459d927a011aca18bf` |

From the [tagged checkout](https://github.com/querygraph/vox/tree/v0.6.0),
put all four [release files](https://github.com/querygraph/vox/releases/tag/v0.6.0)
in the same directory. The public receipt is the macOS one.

```sh
PYTHONPATH=vox:tools:benchmarks python3 -B benchmarks/verify_release.py \
  /path/to/downloads
```

Omit the directory for an offline check of the two committed
records. We changed each archive, the receipt and the checksum
list separately and confirmed that the command rejected each
change. For a fresh proof replay, [follow the Guide](GUIDE.md#reproduce-a-release).

## Replaying the 0.5.0 downloads

[The two release runs](release/0.5.0.md) used macOS
and an x86-64 Linux guest. Both produced the same two archives,
byte for byte. Check the [macOS receipt](benchmarks/0.5.0/macos-replay.json)
and [Linux receipt](benchmarks/0.5.0/linux-replay.json).

Each host ran 21 installed example suites and the introductory
Guide exercises. Each checked the full repository at one and
eight jobs and the unpacked package at eight. Both AnTT
kernels checked 163 application claims with no axioms. The
standalone package checked 101 of those same statements.
The full check also used Lean and `leanchecker` on three
scheduler facts. The individual example modules have their
own reports outside these totals.

The installed [lookup](examples/lookup/) passed the safety
check, reproduced a wrong answer and proved the repair.
[Fresh and retained workers](examples/settings/tests/native.ml)
ran 270 valid settings and rejected 378 at each capacity.
[The vault](examples/typesec/vault/) matched 1,412 replies
with their requests and audits on both hosts. The separate
[TypeSec integration](examples/typesec/README.md) on macOS
also checked 3,092 ranked reads and 1,376 grouped requests.

The one-job runs used no workers. The table shows available
capacity, worker count and calls handled by workers across
96 batches at eight jobs. Scheduling can change the last
number. The snapshot test verifies exactly 1,024 committed
updates per writer and checks that retained views stay stable.

| System | Full | Standalone |
| --- | ---: | ---: |
| macOS | 8 / 7 / 368 | 8 / 7 / 368 |
| Linux | 8 / 7 / 368 | 8 / 7 / 368 |

| Download | SHA-256 |
| --- | --- |
| `aurox-0.5.0.tar.gz` | `c8ee5b646cc59bb21b0c965da89e9a841d35e5d1582f3c21ede905bf83e5fbb5` |
| `vox-0.5.0-proofs.tar.gz` | `f32fe2529a595c67e9a1303fa5c8af6b9a06a9ed32f756b1e35bcfce0dd63aa6` |
| `receipt.json` | `fdc33909c36ba1cf34f8c3825baffdf685c9ca54a00fafa84fb9e3b59b7424c3` |

From the [tagged checkout](https://github.com/querygraph/vox/tree/v0.5.0),
put all four [release files](https://github.com/querygraph/vox/releases/tag/v0.5.0)
in the same directory. The public receipt is the macOS one.

```sh
PYTHONPATH=vox:tools:benchmarks python3 -B benchmarks/verify_release.py \
  /path/to/downloads
```

Omit the directory for an offline check of the two committed
records. We changed each archive, the receipt and the checksum
list separately and confirmed that the command rejected each
change. For a fresh proof replay, [follow the Guide](GUIDE.md#reproduce-a-release).

## Replaying the 0.4.0 downloads

The [macOS](benchmarks/0.4.0/macos-replay.json) and
[Linux](benchmarks/0.4.0/linux-replay.json) runs produced
identical Aurox and proof archives. Both AnTT kernels checked
163 application claims without axioms. The standalone archive
passed 101 of those same statements. The full repository also
checked three scheduler facts with Lean and `leanchecker`.

Each host ran the full check at one and eight jobs and the
unpacked Aurox source at eight. On each host, the full checks
agreed on the programs, observed results, diagnostics and
proof statements. The one-job check used no workers. Each
worker test completed 96 batches.

The snapshot test commits 1,024 updates per writer. Each
receipt keeps the exact result in `snapshot`. The check
requires the right count for the available writers and stable
reads from previously held views. Only after that check can
the pass at one writer agree with the pass at eight.

| System | Full check at eight jobs | Standalone at eight jobs |
| --- | ---: | ---: |
| macOS | 7 workers, 368 calls | 7 workers, 368 calls |
| Linux | 7 workers, 368 calls | 7 workers, 368 calls |

Each entry gives workers and the number of calls they handled.
The exact count varies with the schedule. CPU budgets,
evidence identifiers and platform binaries belong to the local
run. The receipts agree on the portable fields.

| Download | SHA-256 |
| --- | --- |
| `aurox-0.4.0.tar.gz` | `c596f3da4181f6301be3c442a7bfb9c77ae37f668461e447d899a716c238e690` |
| `vox-0.4.0-proofs.tar.gz` | `3d64d6a22e4cc5d265ee2d55a528f0cd397b4112ed21129899b0ff1c62c0db24` |
| `receipt.json` | `1558cdfb056de844e98291fcdccc8982f482464a24927318899c5313905fc664` |

A fresh checkout on macOS followed the commands in the
[public PDF](https://firstpair.org/vox/pdf/) after publication.
All fourteen installed examples passed. A second build at
`0ad1c29d` using the public downloads for comparison reproduced
the two compressed files byte for byte. The release receipt
starts with `c1f65df0` and the final verification used
evidence `0ba5a159`.

To verify the archived results against the source, run this
from a checkout of `v0.4.0`.

```sh
PYTHONPATH=vox:tools:benchmarks python3 -B benchmarks/0.4.0/verify_release.py
```

Pass a directory containing the four [release files](https://github.com/querygraph/vox/releases/tag/v0.4.0)
as a final argument to check the bytes too. The published receipt
is the macOS one. For a fresh proof replay and archive comparison,
follow the [Guide](GUIDE.md#reproduce-a-release). The
[one-pass comparison](benchmarks/programs/FUSION.md) below used
the 0.3.0 worker pool at the measured revision.


## Checking a function in the editor

[Change a caller, then change a definition](benchmarks/programs/EDITOR.md).
When only the caller changed, recompilation with the same
AnTT proof reduced the wait by 46% on the Intel Mac and
39% on Linux in eight paired rounds per host. A changed
definition with the same contract required fresh checks
in both versions.

## V67 · Edit the bottom of a project

[Time a private edit and a changed rule under three layers](benchmarks/programs/LAYERS.md).
The callers keep their proofs after a private edit, but the wait was
still 0.91× a first build on the Mac and 0.99× in the Linux VM. Four
jobs were 2.14× and 1.94× faster than one.

## V66 · Review a change to a predicate

[Does it cost more to check the promise itself?](benchmarks/programs/FARES.md)
A weaker helper made a free adult ticket provable. The
rule kept its name, so only the review caught it. On
repeat checks the paired review took 0.994 to 1.017
times as long as asking for the name. Both hosts got
the same two digests. The direct loop beat every pool
of two or more workers.

## V65 · Keep a promised result

[What does the shipping rule catch?](benchmarks/programs/POSTAGE.md)
Five direct proofs survived removing the rule. The
explicit expectation caught it. Restoring the contract
exposed the wrong 499-cent fee on a 5,000-cent order.
Both hosts ran the direct loop faster than a pool of
two or more workers. The guest timings include load
from the release builds.

## V64 · Check part of a library

[What happens at the last frame?](benchmarks/programs/CINEMA.md)
The compiled player and its library agreed on 66,355
cases. Four workers shortened repeat builds. The
direct loop won 143 of 144 comparisons with a pool
of two or more workers on the frame requests.

## V63 · Check part of an existing file

[Can I check the volume control alone?](benchmarks/programs/RADIO.md)
Selecting one function also checked its helper and its
predicate. The executable kept the original startup code.
The direct driver beat two or more workers in all pairs
on both systems. The guest run includes a late slowdown
during a separate file transfer.

## V62 · Callers with settings

[What if both settings are bad?](benchmarks/programs/TICKETS.md)
One proof covers both grain sizes. At eight domains
increasing the grain from 16 to 1,024 cut paired time
by 18% on the Mac and 15% in the guest. Both settings
allocated the same number of bytes at every capacity.
The direct implementation remained faster.

## V61 · Reuse a pool behind a checked call

[Can a pool earn its keep?](benchmarks/programs/PHOTOS.md)
Reusing eight workers saved 5% on the Mac and 24% in
the guest compared with starting workers for every
frame. Neither implementation beat the direct map
with two or more domains. Every frame still needed
a full validation scan and a check of the result.

## V60 · Validate before parallel work

[What does it cost to reject a batch?](benchmarks/programs/TELEMETRY.md)
Both entry points inspected all 262,144 readings and
allocated zero bytes when the last reading was absent.
On success the direct map won every pair on both hosts.
The parallel version starts workers anew on each call.

## V59 · A checked entry point

[What if the last reading is missing?](benchmarks/programs/INTAKE.md)
The validator examined the same 262,144 positions in
both workloads. Copying and checking accepted results
raised the direct time 5.95× on the Mac and 8.96× on
Linux. The best guest worker count depended on whether
the validator let the worker run.

## V58 · A condition on every input

[Check the counters once or every time?](benchmarks/programs/COUNTERS.md)
Reusing a valid immutable input saved 7% on the Mac and
10% in the guest in the median direct pair. A direct map
beat two or more domains in every pair. Every result is
checked, including increments at the signed limits.

## V57 · Check a whole batch

[All good or any bad?](benchmarks/programs/FRAMES.md)
compares decisions on 1,024 arrays. The universal check
won every direct pair on both hosts. On the Mac it also
finished sooner in eleven of twelve eight-domain pairs,
despite a smaller speedup over its own direct time.

## V56 · Retrieve the first match

[Price or position?](benchmarks/programs/OFFERS.md)
tests a first affordable price against its position
followed by a read. Both allocated the same amount at
each setting. Their eight-domain medians on the Mac
were 0.171 and 0.170 ms per 1,024 queues. In the VM the
position won every pair through four domains.

## V55 · Find the first match

[Look for the first slow request](benchmarks/programs/LATENCY.md).
In batches of 1,024 histories, direct execution won
every pair against two or more domains for early hits.
Full scans ran 5.67× as fast with eight domains on the
Mac and 2.91× as fast with four in the Linux guest.

## V54 · Parallel replacement loops

[Split a loop while preserving every rise](benchmarks/programs/EDGES.md).
The four implementations agreed on all 262,144 positions.
The pool beat fresh workers at two domains in 23 out of
24 pairs across the two systems. The direct references
still won every multi-domain comparison.

## V53 · Range arguments

[Pass the job count and grain to a range worker](benchmarks/programs/HEAT.md).
For 262,144 readings, the fixed and configurable versions
allocated the same number of bytes. At two and four
domains their paired median times agreed to within 1%
on both systems. The direct map beat every run with
more than one domain.

## V52 · Disjoint writes

[Compare two ways of sharing the work](benchmarks/programs/WORDS.md).
The direct map beat every multi-domain run on 262,144
characters. At two domains, assigning ranges and filling
one private array beat collecting each answer in all
twelve pairs on both hosts. The range version allocated
16,464 extra bytes per batch at that setting.

## V51 · Replace a loop without changing answers

[Compare two replacements with the original loop](benchmarks/programs/NEGATIVE.md).
The immutable map allocated one 2 MiB result array and
saved a second on both systems. The original won all
twelve Mac pairs. Linux split evenly. The worker pool
never beat either direct version on 262,144 pixels.
A repeat build took under a second with four workers
on each host.

## V50 · Write a predicate once

[Read two arrays with one guard](benchmarks/programs/PROBES.md).
On a complete batch of 262,144 probes, four domains
beat direct execution in all twelve pairs on each host.
They won four Mac pairs and no guest pairs when only
43,691 probes returned a value. Each missing answer
saved 16 bytes. Four workers brought the median repeat
build below one second on each machine.

## V49 · Filling a private array

[Adjust 262,144 pixels](benchmarks/programs/EXPOSURE.md).
At eight domains the direct map won all twelve pairs on
each host against a private fill followed by a copy.
Allocation fell from 4.014 to 2.020 MiB. At their best
capacities the map reached 4.55× on the Mac and 2.12×
in the guest. The private loop won eleven direct Mac
pairs. Repeat builds took 1.014 and 1.096 s at the
median with four workers.

## V48 · A private counter

[Count a million turnstile events](benchmarks/programs/TURNSTILE.md).
The loop with a private reference and the immutable
fold allocated the same amount. At eight domains they
reached 5.63× and 5.59× on the Mac. In the guest four
domains were fastest, with speedups of 2.72× and 2.66×.
Repeat builds with four workers took 1.029 and 1.116 s
at the median.

## V47 · A running total

[Measure two ledger folds](benchmarks/programs/LEDGER.md).
Parallelize the accounts while keeping transactions in
order. At eight domains on the Mac the count reached
4.97× and the balance calculation 5.69×. The Linux
guest did best at four, with 2.44× and 2.54×. Repeat
builds with four workers took 0.899 and 0.857 s
at the median.

## V46 · A direct reference

[Compare an audio limiter and its audit](benchmarks/programs/LIMITER.md).
The direct limiter beat every parallel run with at
least two domains on both hosts. For the audit on
the Mac, four and eight domains both reached 1.08×
in paired comparisons. In the guest neither beat the
direct audit. A repeat build with four workers took
0.904 s on the Mac and 0.871 s on Linux.

## V45 · Direct array traversals

[Compare the three checked windows](benchmarks/programs/WINDOW.md).
The direct initializer took 2.481 ms at the median on
the Mac and 2.171 ms on Linux. It beat the map and
every pool size in all twelve rounds on both hosts.
A repeated build took 0.981 and 0.948 s with four
workers. Verification took 0.384 and 0.352 s.

## V44 · Parallel results

[Compare the two runtimes](benchmarks/programs/SLOTS.md).
All 720 pairs at two, four and eight domains favored the
new runtime. At eight domains, paint allocated 4.006 MiB
per cold batch on both hosts. Median time fell from
7.713 to 4.125 ms on the Mac and from 10.242 to 7.761 ms
on Linux. The Linux direct version still took only 4.259 ms.

## V43 · Optional values

[Optional values](benchmarks/programs/DEFAULTS.md).
A precomputed default and a match give similar timings.
At 262,144 entries, both allocate about 2 MiB directly
and about 8 MiB at eight jobs. Neither pooled version
beats its direct loop at two, four or eight jobs on
either system.

## V42 · Integer helpers

[Compare both neighbors](benchmarks/programs/NEIGHBORS.md).
Applying a proved integer bound cut the generated AnTT from
843,075 to 209,430 bytes. Fresh checks took about 13% less
time on each host in six paired trials. The operation and
the native object stayed the same. For the native loop,
one domain was best. [Method](benchmarks/programs/PROTOCOL.md).

## V41 · Ordinary assertions

[Check ordinary assertions](benchmarks/programs/ASSERTIONS.md).
Clamping and inverting 262,144 brightness levels required
the same allocation as clamping them alone. The measured
time includes the independent comparison. A direct loop won
every pair against multiple domains.
[Method](benchmarks/programs/PROTOCOL.md).

## V40 · Number the rows

[Measure a division per pixel](benchmarks/programs/ROWS.md).
With width 641 the last row contains 616 pixels. A separate
loop counts columns to check each result. On Mac the direct
loop numbered the image in 4.807 ms. Eight domains took
9.969 ms. The direct loop also won in the Linux guest.
[Method](benchmarks/programs/PROTOCOL.md).

## V39 · A promise at every position

[Reuse a pool of counter workers](benchmarks/programs/PANEL.md).
At four and eight domains on the two hosts, reuse beat fresh
workers in all 48 pairs. The direct loop finished first
in each round. Both workers use the same checked rule about
every answer. [Method](benchmarks/programs/PROTOCOL.md).

## V38 · Guarded option workers

[Compare guarded meter readings](benchmarks/programs/METER.md).
In a batch of 262,144 readings, one worker updates a counter
and the other checks a key before a lookup. Both direct
loops beat every multiple-domain configuration on Mac and
Linux. Gathering the answers cost about 6 MiB in additional
allocations. [Method](benchmarks/programs/PROTOCOL.md).

## V37 · Match guards

[Compare two searches](benchmarks/programs/GUARDS.md).
Both return the first eligible job. Stopping early avoided
171,136 slot visits and 137,624 list cells per batch. The
full scan scaled better on the Mac. The early exit finished
first in all 120 pairs across both hosts and every capacity.
[Method](benchmarks/programs/PROTOCOL.md).

## V36 · Ordered alternatives and aliases

[Use an alias for a stamped parcel](benchmarks/programs/STAMPING.md).
Reusing 262,144 parcels saved 6 MiB per batch. For existing
stamps, eight Mac domains gave 5.10× the direct speed.
Four domains gave 1.10× in the busy Linux guest. The proof
checks the operation on a list. A native client checks the
parallel result. [Method](benchmarks/programs/PROTOCOL.md).

## V35 · One reader per project

[Prepare the reader once](benchmarks/programs/PREPARATION.md).
With the same statements and objects, a fresh 44-module
project check took 17% less time on the Mac and 13% less on
Linux at the paired median. Using one worker to audit a
fully reused Linux project brought the median from 22.217 s
to 5.395 s. Offline verification on Mac was slightly slower.

[Measure a change to offline verification](benchmarks/programs/INPUTS.md).
Reading one file at a time reduced peak memory in all 24
fixed-store comparisons. The first version slowed fresh
Linux checks, which also read a thousand compiler files
for every new proof.

[Group the compiler files by worker](benchmarks/programs/TOOLCHAIN.md).
The revised build won all eight fresh pairs. Its paired
CPU ratios were 0.879 on the Mac and 0.792 on Linux.
It used less peak memory in every one of 24 offline pairs
on two fixed stores per host.

## V34 · A project of your own

[Check the whole workbook](benchmarks/programs/WORKBOOK.md).
A new project with 44 modules took a median 131.683 s on
the Mac and 133.939 s on Linux. Changing a comment in one
shared proof took 13.353 s and 19.807 s. Only the provider
and its two callers needed new proofs. All other records
were audited and reused.

## V33 · Scaling integers

[Check the blue channel](benchmarks/programs/PIXELS.md).
A short row makes the last pixel's blue component absent
even when its offset is right. Gathering the 131,070 present
values allocated about 2 MiB more than checking the offsets.
The direct loops beat every multidomain run for both jobs.
[Method](benchmarks/programs/PROTOCOL.md).

## V32 · Record arrays

[Pick from an immutable inventory](benchmarks/programs/BINS.md).
Only 98,300 of 262,144 bins changed. The allocation over
a Boolean result matched those records down to the byte.
In direct runs, returning and checking the updated bins
took 2.33 times as long on Mac and 2.35 times on Linux.
[Method](benchmarks/programs/PROTOCOL.md).

## V31 · Functional updates

[Open accounts and reserve one slot](benchmarks/programs/QUOTAS.md).
Returning the new accounts took 8 MiB more than checking
the result inside the worker. With one direct loop, keeping
and examining the records took 5.60 times as long on the
Mac and 4.87 times as long on Linux.
[Method](benchmarks/programs/PROTOCOL.md).

## V30 · Arithmetic from records

[Pass the same interval to each worker](benchmarks/programs/BANDS.md).
At every capacity returning counters cost the same number
of bytes as returning Booleans. Both use one word per slot.
At eight domains the counter job took 8.617 ms on the Mac
and 14.660 ms on Linux. Both were faster on one domain.
[Method](benchmarks/programs/PROTOCOL.md).

## V29 · Integer fields

[Correct a sensor reading](benchmarks/programs/SENSORS.md)
or test the sign of its corrected level. Keeping 131,072
new records cost exactly 3 MiB on each system. In direct
runs it took about 3.2 times as long to return the records.
The direct loop beat each multidomain run for both jobs.
[Method](benchmarks/programs/PROTOCOL.md).

## V28 · Scheduling arguments

[Change the grain](benchmarks/programs/SETTINGS.md) on
a single decoder. At two, four and eight domains, taking
256 positions at a time beat taking one in all 72 pairs.
At four domains the paired speedup was 3.12× on the Mac
and 3.10× on Linux. A direct loop still won every round.
[Method](benchmarks/programs/PROTOCOL.md).

## V27 · Parallel maps across files

[Two workers, one badge library](benchmarks/programs/ROSTER.md)
checks 1,024 teams of varying sizes. At eight domains the
Mac sped up returning the badges by 2.65× and checking the
teams by 3.53×. In the guest four used less peak memory than
eight and won all twelve rounds for checking the teams.
[Method](benchmarks/programs/PROTOCOL.md).

## V26 · Parallel functions on data

[A peer for every plan](benchmarks/programs/MAPS.md) measures
1,024 trees. On the Mac, eight domains sped up returning
their partners by 3.04× and checking compatibility by 4.73×.
On Linux the best times came at four domains, with speedups
of 2.00× and 3.29×. Each comparison uses its own direct loop.
[Method](benchmarks/programs/PROTOCOL.md).

## V25 · Reusing a worker pool

[Worker lifetime](benchmarks/programs/POOLS.md) compares
successive batches on one pool with starting fresh. Reuse
won 143 of 144 pairs at two, four and eight domains. The
direct loop won every comparison with those parallel runs.
Each batch checked 262,144 answers. [Method](benchmarks/programs/PROTOCOL.md).

## V24 · Mixed modules

[Jobs and clocks](benchmarks/programs/MIXED.md) combines a data
proof and checked parallel arithmetic in a single compilation
unit. Updating 262,144 clocks took a median 3.386 ms with a
direct loop and 10.711 ms at eight domains on Mac. The direct
loop also won in the guest. The parallel version allocates
about 6 MiB more per batch. [Method](benchmarks/programs/PROTOCOL.md).

## V23 · Preconditions over data

[Reading the first message of every suffix](benchmarks/programs/DOMAINS.md)
requires a proof of nonemptiness at each call. A second
implementation wraps every message directly. Both allocated
10,493,960 bytes in a direct batch of 262,144 messages. At
eight domains on the Mac the medians were 1.007 and 1.048 ms.
[Measurement procedure](benchmarks/programs/PROTOCOL.md).

## V22 · Postconditions over data

[Splitting a table and reconstructing it](benchmarks/programs/COLUMNS.md)
uses the same object as reading the two columns side by side.
The extra list of pairs cost 48 bytes per row on both systems.
At eight domains the Mac took a median 1.642 ms for the
side-by-side comparison and 1.959 ms with reconstruction.
Four domains gave the lowest median in the Linux guest.
[Protocol and counters](benchmarks/programs/PROTOCOL.md).

## V21 · Pure callbacks

[One pass over 262,144 optional readings](benchmarks/programs/FUSION.md)
saved 6,250,496 bytes compared with two passes. Both versions
used the same checked object. On the Mac at eight domains
the elapsed time fell from a median 0.929 ms to 0.732 ms.
In the busy Linux guest both versions ran faster directly
than with eight domains in eleven of twelve rounds.
[Protocol and counters](benchmarks/programs/PROTOCOL.md).

## V20 · Structural induction

[Balanced albums and long spines](benchmarks/programs/INDUCTION.md)
used the same two proofs. A fresh proof run took a median
5.716 seconds on Mac and 5.351 seconds on Linux. Inspecting
all 262,144 filled tiles in balanced albums gained 4.73×
and 3.10× respectively at eight domains. Both shapes
allocated the same number of bytes at each capacity.
[Protocol and counters](benchmarks/programs/PROTOCOL.md).

## V19 · Immutable records

[Updating immutable badges](benchmarks/programs/RECORDS.md)
took a median 7.584 seconds to prove on the Mac and 7.325
seconds on Linux. An unchanged build with four workers
took 1.049 and 1.445 seconds. At eight domains inspecting
all 262,144 new records ran 3.86 and 2.60 times as fast
as the direct loop. The pool used about 73 MiB of peak
resident memory on either system.
[Protocol and counters](benchmarks/programs/PROTOCOL.md).

## V18 · Contracts across files

[Reserving stock across two files](benchmarks/programs/IMPORTS.md)
took a median 8.645 seconds to prove on Mac and 8.581 seconds
on Linux. Four workers checked an unchanged pair in 0.958 and
1.363 seconds. Both direct loops won every comparison against
two or more domains. The implementation with eight domains
allocated roughly six extra MiB per batch for each result type.
[Protocol and counters](benchmarks/programs/PROTOCOL.md).

## V17 · Named contracts

[An indexed read with two predicates](benchmarks/programs/CONTRACTS.md)
took a median 8.495 seconds to prove on Mac and 8.560 seconds
on Linux. At eight domains a batch of reads took 9.121 and
13.498 ms respectively. Direct loops took 2.524 and 2.221 ms.
Every comparison against two or more domains favored the
direct loop on this input. [Protocol and counters](benchmarks/programs/PROTOCOL.md).

## V16 · Options in checked arithmetic

[Measure optional readings](benchmarks/programs/OPTIONS.md).
A fresh proof including compilation took a median 9.373 s on the
Mac and 12.038 s on Linux. At eight domains,
returning the answers took a median 24.255 ms versus 15.570 ms
directly on the Mac and 57.001 ms versus 13.448 ms in Linux. [See what is timed](benchmarks/programs/PROTOCOL.md).

## V15 · Properties over data

[Compare generated cases and handwritten induction](benchmarks/programs/DATA.md).
A fresh check of the list program took a median 7.55 s
on the Mac and 6.66 s in Linux. Its fastest pooled run by median
used eight domains on the Mac and four in the VM. Read the
[protocol and counter limits](benchmarks/programs/PROTOCOL.md).

## V14 · Project builds

[Measure a clean build, a repeat and two edits](benchmarks/programs/PROJECTS.md).
With eight jobs the station took a median 12.17 s from scratch
on the Mac and 13.90 s in the Linux VM. Eight jobs gave a paired
speedup of 2.95× and 2.65× over one job respectively.
Changing the shared proof took 1.17× and 1.25× as long as
changing one caller. See the report for the effect of host load.

## V13 · Signed arithmetic

[Check saturating and wrapping calculations together](benchmarks/programs/ARITHMETIC.md).
A fresh proof took a median 8.86 s on the Mac and 8.57 s in
the Linux VM. A repeated build with four workers took 1.04 s
and 1.45 s respectively. A direct batch of 262,144 adjustments
beat starting new workers on both hosts. Independent builds
produced identical linkable objects.

## V12 · Parallel callbacks

[Measure a parallel call in a verified module](benchmarks/programs/CALLBACKS.md).
A fresh proof of the readings example took a median 9.57 s on
the Mac and 9.15 s in the Linux VM. Reusing the result took
1.13 s and 1.52 s with four workers. Direct and checked native
objects matched. For elementwise maxima and validation with
early failure, one domain beat all the fresh parallel batches.

## V11 · Integer and array checks

[The cursor](benchmarks/programs/BOUNDS.md) has seven generated
proofs and a handwritten law. Fresh proof took a median 6.05 s
on the Mac. The object files matched direct compilation on both
hosts. For 262,144 positions, publishing every Boolean cost more
with multiple workers than in a direct loop. Combining 256 checks
per result brought a 5.78× speedup over grouped serial execution
on eight domains on the Mac and 2.80× on four in the VM.

## V10 · Interfaces

[Check two modules against one contract](benchmarks/programs/INTERFACES.md).
Reusing an unchanged pair took a median 0.96 s on Mac and 1.25 s
in the Linux VM. Independent builds matched the checked objects.
The circuit used the same client proof for both providers.

## V9 · New programs

The [authoring measurements](benchmarks/programs/) trace a signal
controller through a clean check and a tree program through a native
build. On both hosts a smaller inspector cut the time to see a
model by about half. The checked object and the independently
compiled object were byte-identical. The tree workload had its
best median on eight domains on Mac and four in the Linux guest.

## V8 · First matches

See [the results](benchmarks/first/RESULTS.md) and the [reproduction instructions](benchmarks/first/).
The ranked store and direct selector take 1.38 ms on Mac and
1.80 ms in the Linux VM for the median sparse read, against 6.07
and 7.52 ms in the ordinary TypeSec 1.1.0 vault. Repeated writes
to an old record cost about 7.5–7.8 times as much. Grouping helps
with a shared view and expensive scans. Test a serial reader that
reuses a legal prefix too. It won the hidden group on both systems.

## What does a full TypeSec read cost?

The [vault experiment](benchmarks/recall/VAULT.md) measures the
published libraries from the caller’s side. TypeSec 1.1.0 keeps
sequential selection as its default. Both selectors returned the
same eight records. On 8,192 matches, the eight-domain Vox path
used 30–38% more CPU time in the paired comparisons.

In the sparse case, one read went from 3,916 KiB to 5,071 KiB
allocated. Just creating the frozen array cost 1,152 KiB. Searching
it took about 11 KiB, including the pool. Across seven ranking
sizes the conversion cost 144 bytes per candidate plus 168 bytes
on both hosts. We should measure any proposed change across this
whole path. Reusing an old visibility decision can return a note
that expired between requests.

This experiment has four recordings of 140 batches each, with
one allocation profile per batch. The two [collector versions](#v6-ordered-search)
below start with a prepared array and answer a different question.

## V6 ordered search

The [paired trials](benchmarks/recall/RESULTS.md) compare the
[bounded collector](https://github.com/querygraph/vox/tree/cfbcef499f2a88eca7baad7575591bea4a7eff04)
with the [0.2.0 library](https://github.com/querygraph/vox/tree/3704fef7d892e11decccb1a165d019f9a7040caa).
One process runs 16 searches on the same 131,072 rows, including
pool creation and shutdown. Each result is compared in full with
an independent reference. The table shows median paired time ratios
at grain 512. A value below one favors bounded collection.

| Host | Jobs | Sparse, first 8 | Dense, first 8 | Sparse, all | Dense, all |
| --- | ---: | ---: | ---: | ---: | ---: |
| macOS | 1 | 0.638 | 0.424 | 0.629 | 0.693 |
| macOS | 8 | 0.086 | 0.082 | 0.326 | 0.470 |
| macOS | 36 | 0.115 | 0.098 | 0.308 | 0.512 |
| Linux VM | 1 | 0.588 | 0.493 | 0.562 | 0.731 |
| Linux VM | 8 | 0.173 | 0.146 | 0.392 | 0.485 |

On both hosts at eight jobs, the sparse search for eight answers
allocated **64.7 KiB**, down from 4,134.5 KiB. The dense search
allocated 1,056.7 KiB, down from 5,126.5 KiB. The callback still
creates the same visible results. Only its first few hits per range
need a place in the output.

### Where the change costs more

One row per slot gives no sharing benefit on multiple domains.
The eight-job sparse case was 4.8% slower on the Mac and 2.6%
slower on Linux. Repeating 24 pairs gave 3.0% and 2.4%. Paired
ratios for the same bounded executable on both sides were 0.995
and 0.997 respectively. Allow for a small regression here.

Two-row ranges improved elapsed time and allocation at eight jobs.
On dense data they increased median paired peak memory by 15% on
the Mac and 34% on Linux. The same effect appeared in the
[repeats](benchmarks/recall/RESULTS.md). Returning every dense
match on Linux also increased peak memory from 50.6 to 62.6 MiB.

At 36 jobs the sparse two-row instruction ratio moved from 1.126
to 1.521 on repeat. In a third comparison, between two runs of each
binary against itself, the instruction ratio was 1.072. Both
controls were within 1% of parity. Elapsed ratios were 0.650,
0.787 and 0.653. The timing improvement survived each comparison.
The size of the instruction cost varied substantially.

### What the policy adds

We also [compared callbacks](benchmarks/recall/README.md) in the same
binary. At eight jobs, 64 searches on mixed facts took 1.001 times
the direct predicate time on the Mac and 0.966 times on Linux.
When every row reached clearance, the ratios were 1.218 and 1.028.
At one job the dense case cost about a third more on both hosts.
These are comparisons with a direct Boolean expression. The table
functions also distinguish reasons for refusal and reporting modes.

The Mac has 18 physical cores and 36 logical CPUs. The Linux VM
has eight vCPUs. Both ran OxCaml 5.4.0+ox. Across the two machines
there are 3,620 individual observations including warmups, repeats
and identical-command controls. See [the method](benchmarks/recall/),
[all results](benchmarks/recall/RESULTS.md) and [the recordings](benchmarks/0.3.0/).
These results concern the measured library versions and workloads.
They establish no general ranking of languages.

### Replay the V6 checkpoint

The [macOS](benchmarks/0.3.0/v6-macos-replay.json) and
[Linux](benchmarks/0.3.0/v6-linux-replay.json) receipts record one and
eight jobs on the full project and eight on the standalone package.
Both hosts used seven workers in the eight-job dispatcher probe.
The two hosts produced the same compressed source archive and
the same proof archive. The proof replay at this checkpoint checked
102 AnTT claims, three Lean claims and 14 negative AnTT programs.

From this checkout, verify the recordings offline. The checker
uses Git to read the 0.2.0 reference commit and compares the
generated tables with the published Markdown.

```sh
PYTHONPATH=vox:benchmarks python3 -B benchmarks/recall/verify_release.py
```

## V7 proof cost

Compare the [V6 checkpoint](#replay-the-v6-checkpoint) with the
V7 receipts for [macOS](benchmarks/0.3.0/macos-replay.json)
and [Linux](benchmarks/0.3.0/linux-replay.json). Each full check
replayed 111 AnTT claims and three Lean claims at one and eight
jobs. The standalone check replayed 68 AnTT claims at eight jobs.
Both AnTT kernels accepted the proofs without axioms. The release
test rejected 18 altered application programs and nine altered
library programs. Both hosts produced identical compressed package
archives and identical compressed proof archives.

The change adds 185 handwritten lines in [Operands](vox/proofs/Operands.antt),
[Patterns](vox/proofs/Patterns.antt) and [SourceRecall](vox/proofs/SourceRecall.antt).
The generated application grew from 125,535 bytes and 358 declarations
to 133,461 bytes and 391 declarations. It keeps every prior claim
and adds nine. The standalone AnTT program and the Lean program
are byte-for-byte unchanged.

The [recordings and tables](benchmarks/recall/PROOFS.md) cover 72
fresh caches on an eight-vCPU Debian 13 VM. We measured elaboration
and replay by both kernels separately. Each of six rounds compared
the old and new inputs at one and eight jobs, reversing order in
successive rounds. We repeated the experiment, then compared the
new program with itself. GNU time measured CPU time and peak
resident memory. The host was busy during these trials.

At eight jobs, the median paired ratio for elaboration was 1.025
in the first comparison and 1.014 on repeat. Comparing V7 with
itself gave 1.182, with individual ratios from 0.482 to 4.967.
Replay ratios moved from 0.674 to 0.980 on repeat. These trials
cannot establish a small time penalty or a speedup. At one job,
every pair showed higher peak memory for elaborating V7. The two
median ratios were 1.004 and 1.007. At eight jobs the median
V7 peak was about 140 MiB in both comparisons.

See the [instructions for reproducing the measurements](benchmarks/recall/README.md#reproduce-the-cost-of-the-extra-proofs).
The cost is paid when checking a proof. A native search never calls
either kernel.

### Replaying the public 0.3.0 downloads

We cloned [v0.3.0](https://github.com/querygraph/vox/tree/4ebed9108afc381bb6c2203d893a597efea65b76)
on each host, downloaded [all four files](https://github.com/querygraph/vox/releases/tag/v0.3.0)
and ran the [release check](GUIDE.md#reproduce-a-release) again.
Both builds reproduced the exact compressed bytes.

| File | SHA-256 |
| --- | --- |
| `aurox-0.3.0.tar.gz` | `71233a02c099cff3de8fc441c7343c7c568f2e279d57d71f86efcf4e671eb316` |
| `vox-0.3.0-proofs.tar.gz` | `1f68e71c6f6e60bbb01d52e8d2f20a956f8e45b687d4224aeb3d1c581098a5df` |

Within a host, the observations agreed at one and eight jobs.
Across hosts, the full records differed only in the executable
hashes of Lean and `leanchecker`. The standalone observations
agreed across both hosts. The full and standalone pool probes
each recorded 368 worker calls across seven workers at eight jobs.
The one-job run had zero worker calls.

We also tried three changes to copies of the downloads. Increasing
the claim count in the receipt failed the metadata comparison.
Replacing either archive with different bytes failed the comparison
with the local build. Matching files can still contain the same
bug. The [model and trust assumptions](ARCHITECTURE.md#vox)
apply to every reproduction.

## V5 release replay

[Public v0.2.0](https://github.com/querygraph/vox/releases/tag/v0.2.0)
points to [3704fef7](https://github.com/querygraph/vox/tree/3704fef7d892e11decccb1a165d019f9a7040caa).
The tag and the measured revision have the same proof and package
inputs. After publication both machines downloaded the four assets
and replayed the tag with `VOX_COMPARE_RELEASE` set. Both reproduced
the two archives byte for byte. The Linux check used the public URLs
without credentials.

The [macOS receipt](benchmarks/0.2.0/macos-replay.json) and
[Linux receipt](benchmarks/0.2.0/linux-replay.json) come from
[752b9de](https://github.com/querygraph/vox/tree/752b9de8bd6b83fcc789ceb7bba0fead8812b24a).
Each host checked the full project at one and eight jobs, then
unpacked and checked the standalone Aurox package at eight jobs.
In every eight-job replay seven workers made 368 calls in the
dispatcher test. The one-job replays used no extra worker.

| Check | Result on each host |
| --- | --- |
| Full Vox | 81 claims with both AnTT kernels and no axioms, three Lean claims under the reviewed axiom policy |
| Standalone Aurox | 49 AnTT claims, also present in the full proof |
| Broken proof programs | 10 in the full project, 5 in the library |
| TypeSec | 52 typed branches, 20 rejected edits, 512 combinations, 2,048 controls and 18,432 prefix checks |
| Native arrays, histogram, generic collector | 168 batches, 715 comparisons and 18,432 prefixes |

The compressed Aurox packages matched byte for byte across hosts.
So did the compressed proof archives. The host-specific evidence
IDs differ. In a checkout of `v0.2.0`, check the portable receipt
fields, proof counts, source fingerprint and paired results with
`PYTHONPATH=vox:tools python3 -B benchmarks/verify_runtime.py`.

To reproduce the archives from the release sources, set
`VOX_COMPARE_RELEASE` to a directory containing the four assets
and run `make vox-release JOBS=8`. The checker builds the package
and proofs locally and compares the downloaded bytes with those
outputs. See the [tool setup](vox/README.md#tools).

## V5 policy comparison

[456 samples](benchmarks/recall/README.md) compare the generated
TypeSec policy and a direct predicate on the same 131,072 rows.
At eight jobs the table / predicate time ratio was 0.980 on mixed
facts and 0.976 when every row reached clearance in the longer run.
Both versions allocated about 3 MiB more per query than at one job.
[V6](VERIFIED_OXCAML.md#v6--bounded-ranges) tests a different layout
that keeps only the earliest hits in each range and still reports
the first failure.

## V5 histogram

The [phase measurements](benchmarks/histogram/README.md) pointed to
worker lifetime. At 36 jobs, the coordinator often spent longer
joining the last workers than counting the bytes. Across repeated
counts a caller can keep one pool open with
[`count_with_pool`](aurox/histogram.ml). The grouped loop counts
four keys at a time in the same table and handles a short tail.
Both versions are covered by the [range and reduction proofs](vox/proofs/).

These are medians of **paired time ratios** to the original 0.1.0
fresh-worker implementation. All three inputs are 16 MiB. Each process
performs sixteen counts. A ratio of 0.395 means 39.5% of the original
time. The [full results](benchmarks/histogram/RESULTS.md) include one
job, minimum and median times, instruction ratios, RSS and allocations.

| Host | Jobs | Workers | Balanced | One byte repeated | Two symbols |
| --- | ---: | --- | ---: | ---: | ---: |
| macOS | 8 | Fresh | 1.033 | 0.975 | 0.957 |
| macOS | 8 | Shared | 0.648 | 0.685 | 0.667 |
| macOS | 36 | Fresh | 0.910 | 1.039 | 0.997 |
| macOS | 36 | Shared | 0.339 | 0.429 | 0.285 |
| Linux | 8 | Fresh | 0.949 | 1.026 | 0.954 |
| Linux | 8 | Shared | 0.395 | 0.435 | 0.394 |

The fresh loop retired 3.9–5.1% fewer instructions on the Mac while
allocating the same amount. Its slowest paired result was a 3.9%
regression on repeated bytes at 36 jobs. The shared pool cut peak RSS
by about 11% there and 2% at eight jobs on Linux. A separate single
pass including pool setup allocated 1.4% more at 36 jobs and 0.4%
more at eight. There is no consistent reuse benefit at one job.

### How far from the other applications?

At eight jobs on Linux, the complete pooled application took 1.243,
1.390 and 1.276 times the C++ time on the respective inputs above.
Against Rattle the ratios were 1.234, 0.885 and 0.995. The other
applications fork and join on each pass. For a comparison with the
same worker lifetime, [fresh Vox](benchmarks/0.2.0/linux-applications.json)
took 2.565 and 2.916 times the C++ time, and 2.296 and 1.689 times
the Rattle time on balanced and repeated bytes. C++ uses four
independent tables per leaf. Rattle permits panics. The Vox claim
relates each returned count to the input. None of the comparisons
establishes which language is fastest in general.

### Noise controls

The [Mac](benchmarks/0.2.0/macos.json) and [Linux](benchmarks/0.2.0/linux.json)
trials each compared ordinary and annotated builds with identical
library objects and executable text. Nine Mac and three Linux cells
crossed the 7.5% threshold. After repeating each with twelve pairs,
only the [Mac reader at eight jobs](benchmarks/0.2.0/macos-repeat.json)
(0.911) and the [Linux skew at one and balanced at eight](benchmarks/0.2.0/linux-repeat.json)
(1.116 and 0.915) remained outside. Running the same binary on both
sides for 24 pairs gave [1.001](benchmarks/0.2.0/macos-noise.json),
[0.968 and 1.017](benchmarks/0.2.0/linux-noise.json).

The [replay commands](benchmarks/histogram/README.md#paired-applications)
cover 3,002 runtime samples including warmups. The separate phase
experiments have 568 samples. The sections below preserve the original
0.1.0 results.

## The first prover decision

Use AnTT for new library proofs and keep the Lean arithmetic check.
In six paired rounds on eight CPUs, AnTT took between 16% and 27%
of Lean’s time after a private proof edit. A clean build on those
CPUs had no consistent winner. At one CPU, Lean won every cold run.
These conclusions apply to the command lines and proof obligations
below.

Both systems start with the native compiler’s representation of
[the same two functions](lib/parallel.ml). We check the number of
chunks and each chunk’s bounds. Lean also connects them to its
partition proof. AnTT runs both its new and its proved kernel. Each
trial must pass the same [public type and trust checks](vox/suite/lock.ml)
as its release counterpart. The [raw report](benchmarks/0.1.0/provers.json)
includes warmups, proof and executable digests, CPU times, peak memory
and independent replay times. In that file A is Lean and B is AnTT.

### Elapsed seconds

Each time column gives minimum / median over six measured runs. The
ratio is the median of AnTT time divided by Lean time within each
round. Rounding happens last.

| CPUs | Change | Lean | AnTT | Ratio |
| ---: | --- | ---: | ---: | ---: |
| 1 | Original | 4.714 / 6.358 | 7.545 / 8.823 | 1.496 |
| 1 | Clean | 4.897 / 5.748 | 7.703 / 8.520 | 1.480 |
| 1 | Unchanged | 4.997 / 6.333 | 1.241 / 1.817 | 0.269 |
| 1 | Body | 4.749 / 5.271 | 1.687 / 1.854 | 0.352 |
| 1 | Interface | 4.559 / 5.849 | 1.414 / 1.675 | 0.297 |
| 8 | Original | 4.018 / 4.641 | 4.015 / 4.834 | 1.002 |
| 8 | Clean | 3.790 / 4.340 | 3.801 / 4.542 | 1.050 |
| 8 | Unchanged | 4.251 / 4.493 | 0.657 / 0.762 | 0.163 |
| 8 | Body | 3.833 / 4.250 | 0.774 / 0.817 | 0.193 |
| 8 | Interface | 3.891 / 4.525 | 0.846 / 0.974 | 0.208 |

The eight-CPU original ratios ranged from 0.84 to 1.41. The host
also ran other work. More cores than the guest’s eight would need
a separate experiment. Median peak resident size at eight CPUs
was 379 MiB for Lean and 125 MiB for AnTT on the original program.
For the body edit those figures were 378 and 56 MiB. Peak size is
the larger process peak across the two commands. Hardware instruction
counters were unavailable in the guest.

### What changes on each run

1. **Original** starts with a fresh proof directory and the unmodified
   generated module. There are 18 AnTT declarations and 11 source
   theorems in the combined Lean file.
2. **Clean** starts fresh again. One internal helper holds the proof
   of `count_ok`. Its client has the reviewed public type. All 19
   AnTT declarations are elaborated.
3. **Unchanged** repeats the two direct commands with identical inputs.
   AnTT reuses the frontend result for all 19 declarations.
4. **Body** inserts an extra transitivity step with reflexivity inside
   the helper. AnTT elaborates one declaration.
5. **Interface** exchanges two independent hypotheses of the helper,
   then updates its caller. AnTT elaborates two declarations.

Lean re-elaborates one module with 12 source theorems on each of
steps 2–5. This measures the direct CLI with `leanchecker -v Vox`.
Lake's unchanged build and a long-lived editor server can skip work.
AnTT uses its normal frontend cache for steps 3–5. Both kernels still
check the entire cache on every run, 3,656 items in step 1 and 3,659
in each subsequent step. The release gate always starts fresh.

The arithmetic [AnTT template](vox/translate/templates/check.antt.in) has 128 lines. The
[Lean template](vox/suite/check.lean.in) has 120 lines plus the existing
81-line [scheduler proof](proofs/Scheduler.lean). These are physical
lines including blanks, imports, model definitions and audits.
Neither path requires editing generated terms. The [scripted edits](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/edits.py)
change one proof body and then two sites for the interface on each
side. No manual step was needed in a trial. We have no comparable
measurement of the original proof authors’ time.

### Reproduce the comparison

Follow [the setup instructions](vox/README.md). Provide both provers
on the same x86-64 Linux system with `cc` and `taskset`. Add
`VOX_LEAN_BIN` if the guest’s pinned Lean binaries are outside its
default path. Run from the Vox checkout.

```sh
make vox-check JOBS=8 ROUNDS=6
```

The [runner](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/provers.sh) pins each process to the first
one or eight available CPUs. For each CPU count it warms up once,
then alternates which prover goes first. Time includes process
startup, elaboration and independent kernel checking. File transfer,
source generation, the negative controls and staging are outside the
clock. A clean run empties the proof directory. OS pages can still
be warm. We used an x86-64 Colima guest on an Intel Xeon W-2191B,
Linux 6.8.0-117-generic, 8 vCPUs and 47 GiB of RAM. The report pins
Lean 4.37.0, Rattle 3237c149 and the generated sources. The scheduler
and proof sources were from [ac898a5](https://github.com/querygraph/vox/tree/ac898a5).

## Comparing native builds

Run from the same checkout used for verification. Install a C++17
compiler. On Linux also install GNU time and binutils. macOS uses
`/usr/bin/time -l` and `otool`. The harness needs no proof binaries.

```sh
make vox-bench JOBS=8 ROUNDS=6 VOX_RUNS=16
```

Each cell has a warmup pair followed by the measured pairs in
alternating order. The domain counts are one, the requested number
and the runtime's recommended maximum, subject to CPU affinity and
`LEANOX_MAX_DOMAINS`. Use `ROUNDS=1 VOX_RUNS=2` for a smoke test.
Results are in `_build/verified_oxcaml/runtime.json`. Each metric
has a minimum, median and median within-round ratio B/A. The
[harness](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/runtime.py) retains both clean builds and the
input files under the experiment directory printed at startup.

The native comparison sets A to an ordinary Dune release build and
B to the release built with native annotations and the inspector.
It checks identical code before timing. Each timed process runs
the same workload `VOX_RUNS` times. The workload clock starts after
reading the input. CPU seconds divided by elapsed seconds give the
average CPU use during the workload. Peak RSS and retired instructions
cover the whole process. The [allocation profile](ARCHITECTURE.md#runtime-controls)
is a separate single pass with the same input, after all timings for
that cell. Each pair of samples also has a matching pair of profiles.

The application comparison sets A to [C++](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/histogram.cpp)
or [Rattle](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/rattle/README.md) and B to Vox. This clock covers the
entire process including reading a 16 MiB input once, starting and
joining workers for each repetition and writing every bin. The
C++ implementation divides the input among threads and uses four
independent arrays per leaf to break long chains of increments to
one address. Its results are tested against a sequential reference.
It has no proof. All comparisons use a fixed balanced permutation and
a second file containing only the same byte. Their hashes travel
with the report.

The [Rattle program](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/rattle/src/main.rt) recursively divides
the thread budget, counts into one table per leaf and combines tables
after joining. We used the existing compiler at
[3237c149](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56)
with Bazel 9.3.1 and `o3 = True`. A locked build produced a binary
identical to its verdict. The Rust dialect permits panics. Its safety
check does not establish the frequency equation. We independently
checked every bin on empty, short, unaligned and repeated-byte inputs
with 1, 2, 3 and 8 jobs before timing.

### Matched native builds on the development Mac

The [six-pair run](benchmarks/0.1.0/macos.json) used
[2a9156b](https://github.com/querygraph/vox/tree/2a9156b), macOS on a
Xeon W-2191B with 18 cores, 36 hardware threads and 128 GiB of RAM.
OxCaml 5.4.0-ox9 used [one assembly guard](docs/intel-mac.md).
Apple Clang 17 compiled the C++ control. Dune used its release profile
with `-O3`. Each process executed 16 repetitions.

All five .o files and their .cmx files matched byte for byte, as did
the text sections of the linked executables. The comparison covers
the Aurox scheduler, histogram and initializer, and the LeanOx
initializer and string reader. These builds show no added instructions
in the shipped code. A proof of compiler correctness is outside Vox.

The [scheduler workload](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/native.ml) initializes 65,536
entries at grain 64. Uniform costs 256 iterations per entry. Skew
puts 2,041 iterations in each entry of every eighth chunk and one
in the rest. Both execute 16,777,216 iterations per pass. During the
untimed preflight at 36 requested domains, 32 and 35 domains took
work in the ordinary build, 36 in both cases in the annotated build.
Both builds used eight at eight requested. The reader consumes all
69,075 records in [the same export](lib/ranges.ndjson), 3,435,102
bytes, through the string path. The histograms use 65,536-byte ranges.

Times show minimum / median. Time and instruction ratios compare
the annotated build to the ordinary build. CPU is median effective
CPU usage. At eight domains, median observed allocation per pass was
2,103,968 bytes for each scheduler, 12,137,584 for the reader and
about 560,000 for either histogram. The report includes both sides'
RSS, raw allocations, workload and process times for every cell.

| Jobs | Work | Plain (s) | Vox (s) | Time | Instr. | Vox CPU | Vox peak MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | uniform | 0.698 / 0.766 | 0.729 / 0.751 | 0.997 | 1.000 | 0.82 | 10.6 |
| 1 | skew | 0.724 / 0.807 | 0.726 / 0.894 | 1.045 | 1.001 | 0.70 | 10.6 |
| 1 | reader | 1.133 / 1.361 | 1.088 / 1.819 | 1.230 | 1.000 | 0.52 | 45.0 |
| 1 | balanced | 0.753 / 0.772 | 0.768 / 0.811 | 1.013 | 1.000 | 0.83 | 23.7 |
| 1 | hot | 0.830 / 0.867 | 0.803 / 0.889 | 0.943 | 1.000 | 0.80 | 23.7 |
| 8 | uniform | 0.139 / 0.160 | 0.145 / 0.155 | 1.047 | 1.003 | 5.32 | 35.3 |
| 8 | skew | 0.132 / 0.142 | 0.133 / 0.140 | 1.026 | 0.999 | 5.62 | 37.1 |
| 8 | reader | 0.186 / 0.216 | 0.194 / 0.203 | 0.989 | 0.999 | 4.68 | 44.8 |
| 8 | balanced | 0.119 / 0.128 | 0.127 / 0.128 | 1.000 | 0.999 | 6.32 | 32.5 |
| 8 | hot | 0.119 / 0.123 | 0.124 / 0.140 | 1.091 | 1.004 | 5.73 | 33.0 |
| 36 | uniform | 0.094 / 0.116 | 0.092 / 0.112 | 1.033 | 1.000 | 12.59 | 39.4 |
| 36 | skew | 0.090 / 0.104 | 0.093 / 0.108 | 1.099 | 1.193 | 11.90 | 40.4 |
| 36 | reader | 0.256 / 0.273 | 0.252 / 0.262 | 0.979 | 0.998 | 7.43 | 54.6 |
| 36 | balanced | 0.132 / 0.141 | 0.138 / 0.161 | 1.079 | 1.003 | 7.81 | 36.0 |
| 36 | hot | 0.135 / 0.167 | 0.136 / 0.148 | 1.003 | 0.991 | 8.64 | 36.2 |

### Check the outliers

Other programs were busy throughout the run. The Mac reported a load
average near 53 at startup. In the one-domain reader run, both builds
allocated exactly 12,125,672 observed bytes per pass and the paired
instruction ratio rounded to 1.000. Elapsed time varied by 23% at the
paired median while CPU time varied by 2.7%. One pair gave the two
processes 78% and 46% of a CPU respectively.

We [repeated](benchmarks/0.1.0/macos-repeat.json) every native cell
whose elapsed ratio differed from one by more than 7.5%, using 12
new pairs on the same binaries. At 36 domains the skewed job had
also varied in instruction count. It went from 1.193 to 0.980 on
the repeat. Worker scheduling can change the amount of runtime
and synchronization work even with identical program text. These
numbers do not establish a cost or a speedup from annotations.

| Jobs | Work | Plain (s) | Vox (s) | Time | Instr. | Vox CPU | Vox peak MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | reader | 0.904 / 1.080 | 0.902 / 1.074 | 0.955 | 1.000 | 0.85 | 45.8 |
| 8 | hot | 0.124 / 0.126 | 0.124 / 0.125 | 0.990 | 1.000 | 6.24 | 32.8 |
| 36 | skew | 0.095 / 0.104 | 0.092 / 0.105 | 0.948 | 0.980 | 12.16 | 40.5 |
| 36 | balanced | 0.142 / 0.157 | 0.144 / 0.152 | 1.010 | 1.007 | 8.31 | 36.4 |

To repeat the same selection locally, replace the final argument
with the directory printed by your run.

```sh
PYTHONPATH=vox opam exec --switch=5.4.0+ox -- \
  python3 -B tools/vox_repeat.py /path/to/runtime-directory
```

### Full histogram application on the Mac

Here the ratios divide Vox measurements by the C++ measurements.
C++ won all six comparisons. It retired fewer instructions and used
less memory on the same files. Eight jobs finished sooner in Vox
than 36 for both distributions. The workload includes worker startup
on every call. Neither result supports a general speed claim.

| Jobs | Work | C++ (s) | Vox (s) | Time | Instr. | Vox CPU | Vox peak MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | balanced | 0.265 / 0.300 | 0.673 / 0.913 | 2.805 | 4.763 | 0.76 | 23.7 |
| 1 | hot | 0.290 / 0.314 | 0.753 / 0.789 | 2.602 | 4.763 | 0.89 | 23.6 |
| 8 | balanced | 0.097 / 0.104 | 0.180 / 0.188 | 1.888 | 4.787 | 4.30 | 32.9 |
| 8 | hot | 0.095 / 0.099 | 0.184 / 0.185 | 1.875 | 4.785 | 4.40 | 32.8 |
| 36 | balanced | 0.092 / 0.103 | 0.211 / 0.219 | 2.074 | 4.730 | 6.08 | 36.3 |
| 36 | hot | 0.097 / 0.108 | 0.209 / 0.218 | 2.113 | 4.735 | 6.24 | 36.8 |

## Four-byte traversal on the Mac

The [loop](aurox/histogram.ml) keeps one table per range. It tests
the remaining distance once for each group of four. [Traversal](vox/proofs/Traversal.antt)
accounts for the cursor and for tails of length zero through three.
We timed the previous and new annotated executables in twelve paired
rounds with the same workload, compiler and files. Only the histogram
and its test changed among the recorded runtime sources.
[The pairs](benchmarks/0.1.0/macos-traversal.json) identify both
reports by digest. The harness calls the previous executable `plain`
and the new one `observed` in this comparison.

Each time is the minimum / median in seconds for 16 counts on a 16 MiB
input after reading it once. The remaining columns are median within-pair
ratios of new to old. Allocation is per count. At eight domains the
new loop took 24% less time on balanced data and 12% less on a single
repeated byte. All six comparisons retired about 35% fewer instructions.

| Jobs | Work | Previous | Four-byte | Time | CPU time | Instr. | Allocation | Peak RSS |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | balanced | 0.596 / 0.783 | 0.376 / 0.460 | 0.635 | 0.652 | 0.641 | 1.000 | 1.000 |
| 1 | hot | 0.660 / 0.724 | 0.552 / 0.593 | 0.820 | 0.844 | 0.641 | 1.000 | 0.999 |
| 8 | balanced | 0.112 / 0.123 | 0.085 / 0.094 | 0.761 | 0.702 | 0.647 | 1.000 | 1.003 |
| 8 | hot | 0.115 / 0.132 | 0.103 / 0.114 | 0.883 | 0.812 | 0.648 | 1.000 | 1.000 |
| 36 | balanced | 0.137 / 0.158 | 0.128 / 0.142 | 0.910 | 0.708 | 0.646 | 1.000 | 0.991 |
| 36 | hot | 0.137 / 0.167 | 0.132 / 0.142 | 0.916 | 0.804 | 0.647 | 1.000 | 0.988 |

For this comparison run `make vox-bench` at
[2a9156b](https://github.com/querygraph/vox/tree/2a9156b) and
[ea68f93](https://github.com/querygraph/vox/tree/ea68f93), using the
comparison tool at ea68f93. The newer harness includes a sixth workload
and rejects these older reports. The tool checks the host,
harness, binaries, run counts, input digests and answers.

```sh
PYTHONPATH=vox opam exec --switch=5.4.0+ox -- \
  python3 -B tools/vox_repeat.py /path/to/new --previous /path/to/previous
```

### Release controls

The [new six-pair report](benchmarks/0.1.0/macos-release.json)
includes all five workloads at each worker count. All five pairs of
objects and native interfaces matched. The executable instructions
were identical. The host was busy, with a load average around 62 on
36 hardware threads. The [twelve-pair repeats](benchmarks/0.1.0/macos-release-repeat.json)
for the five ordinary versus annotated time ratios outside the 7.5%
band ranged from 0.983 to 1.043. The 36-worker skew test still varied
in retired instructions. Its repeated ratio was 0.918. These samples
show the variability of the scheduler under load.

C++ still won the complete application comparison. This table uses
the same six paired rounds, units and CPU accounting as the original
application table above.

| Jobs | Work | C++ (s) | Vox (s) | Time | Instr. | Vox CPU | Vox peak MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | balanced | 0.261 / 0.280 | 0.456 / 0.651 | 2.063 | 3.054 | 0.75 | 23.6 |
| 1 | hot | 0.299 / 0.319 | 0.670 / 0.702 | 2.202 | 3.055 | 0.86 | 23.7 |
| 8 | balanced | 0.097 / 0.100 | 0.156 / 0.160 | 1.582 | 3.100 | 3.66 | 32.7 |
| 8 | hot | 0.098 / 0.108 | 0.164 / 0.170 | 1.670 | 3.101 | 3.93 | 32.8 |
| 36 | balanced | 0.091 / 0.098 | 0.201 / 0.211 | 2.148 | 3.072 | 4.57 | 35.8 |
| 36 | hot | 0.094 / 0.120 | 0.199 / 0.208 | 1.802 | 3.149 | 5.42 | 36.2 |

## The complete Aurox library on the Mac

The [release workload](https://github.com/querygraph/vox/tree/dbeafbb9be68a1d088a0bf5f99f0592c6cd9f8cd)
adds ordered selection. Each call evaluates 65,536 candidates in
chunks of 64, using the same 256 iterations per row as the uniform
scheduler workload. It keeps results divisible by eight and returns
the first 4,096. Before timing, the driver compares the complete list
against a sequential reference. The timed region includes allocating
the decision array, gathering the answer and summing the result.
Each process makes 16 calls. The preflight also checked the first
error and all 69,075 records of the string workload.

The [six-pair run](benchmarks/0.1.0/macos-library.json) used the same
Mac and toolchain as before. Its six pairs of object files and native
interfaces were identical. Both executables had the same text section.
The median paired allocation ratio was 1.000 for each of the 18
ordinary versus annotated comparisons. Here are the new workload’s
minimum and median seconds, median paired B/A ratios, average CPU
use, peak RSS and observed allocated bytes per call. The last three
columns give medians for the annotated build.

| Jobs | Work | Plain (s) | Vox (s) | Time | Instr. | Vox CPU | Peak MiB | Allocated bytes |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | ordered | 0.619 / 0.767 | 0.681 / 0.853 | 1.071 | 1.001 | 0.83 | 13.5 | 852,696 |
| 8 | ordered | 0.148 / 0.160 | 0.151 / 0.159 | 1.020 | 1.001 | 5.82 | 37.0 | 2,431,648 |
| 36 | ordered | 0.097 / 0.104 | 0.093 / 0.115 | 0.967 | 0.994 | 14.29 | 42.5 | 2,453,848 |

For the complete application we again compared C++ with Vox. C++ won
at all three job counts. Both programs read the input and write all
256 counters for each result. The two workloads put different pressure
on increments of the same counter. Aurox uses one table per range.
The C++ leaf can increment four independent counters for the same key.

| Jobs | Work | C++ (s) | Vox (s) | Time | Instr. | Vox CPU | Vox peak MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | balanced | 0.274 / 0.296 | 0.509 / 0.532 | 1.785 | 3.050 | 0.90 | 23.6 |
| 1 | hot | 0.303 / 0.319 | 0.644 / 0.686 | 2.174 | 3.054 | 0.89 | 23.7 |
| 8 | balanced | 0.089 / 0.105 | 0.141 / 0.170 | 1.629 | 3.111 | 3.49 | 33.0 |
| 8 | hot | 0.088 / 0.097 | 0.156 / 0.168 | 1.833 | 3.116 | 4.05 | 33.1 |
| 36 | balanced | 0.087 / 0.095 | 0.183 / 0.213 | 2.309 | 3.020 | 4.49 | 36.1 |
| 36 | hot | 0.085 / 0.088 | 0.191 / 0.217 | 2.449 | 3.201 | 4.86 | 36.4 |

### How much can timings vary on identical code?

The load average was about 60 on 36 hardware threads. At eight jobs
the scheduler preflight saw eight domains in each build. At 36 jobs
it saw 15 and 24 on uniform work, and 21 in both runs on skewed work.
The budget is an upper bound. A fast worker can exhaust the queue
before others get a turn.

We [repeated four comparisons](benchmarks/0.1.0/macos-library-repeat.json)
outside the 7.5% band, using 12 new pairs. For the two still outside
that band, we then [timed the identical command](benchmarks/0.1.0/macos-library-noise.json)
on both sides for 24 pairs. The control keeps both observations from
every pair. It measures the variation a comparison can show in the
absence of any change to the program.

| Jobs | Work | Original | Repeat | Same binary | Smallest to largest same-binary ratio |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1 | hot | 0.868 | 1.019 | — | — |
| 8 | uniform | 1.155 | 1.030 | — | — |
| 36 | uniform | 1.460 | 0.913 | 0.983 | 0.449 to 2.068 |
| 36 | hot | 1.296 | 1.209 | 1.003 | 0.596 to 1.708 |

The 36-job uniform case changed direction on repeat. Even with a
single executable, its paired instruction ratio ranged from 0.518 to
1.722. On the hot input the repeated wall time ratio was 1.209 while
the instruction ratio was 0.997. These data are too variable to infer
small timing differences. The byte comparisons establish that
verification added no native instructions to these builds.

To run the control after a repeat, use the same experiment directory.

```sh
PYTHONPATH=vox opam exec --switch=5.4.0+ox -- \
  python3 -B tools/vox_repeat.py /path/to/run --same-binary --rounds 24
```

## Full applications on Linux

These runs used a Debian 13 container on the same Intel Mac. The
Linux VM had eight virtual CPUs, shared with the host’s other work.
We gave this container access to all eight and a memory limit of
24 GiB. The C++ and Rattle programs ran beside the OxCaml executable
in that container. Use the [Rattle build instructions](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/rattle/README.md)
to set `VOX_RATTLE_HISTOGRAM`. The measured binary’s SHA-256 is
`bea3aac3c682184f12027329268e78fabe89c931fb2d94e27b5fdbb4b5863b8a`.

```sh
make vox-bench JOBS=8 ROUNDS=6 VOX_RUNS=16
make vox-bench-apps JOBS=8 ROUNDS=12 VOX_RUNS=16
```

The [first run](benchmarks/0.1.0/linux.json) used the same library
sources, annotation flags, measurement code, input bytes and expected
answers as the full Mac run. The [second run](benchmarks/0.1.0/linux-applications.json)
repeated every application comparison with twice as many pairs.
Each process reads 16 MiB and counts those bytes 16 times. Every
execution has to return all 256 correct counts for each pass.

The next table gives minimum and median seconds from the second
run. Both ratios are medians of Vox time divided by the other
program’s time in the same round. Below one favors Vox. The last
two columns give the medians for the other program and Vox, in
that order. CPU is process CPU time divided by elapsed time.
The VM exposed no retired instruction counter.

| Jobs | Input | Other | Other (s) | Vox (s) | 6 pairs | 12 pairs | CPU | Peak MiB |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | balanced | C++ | 0.227 / 0.263 | 0.438 / 0.464 | 1.944 | 1.836 | 1.00 / 1.00 | 19.19 / 25.88 |
| 1 | balanced | Rattle | 0.253 / 0.272 | 0.481 / 0.580 | 1.905 | 2.091 | 1.00 / 1.00 | 16.12 / 25.88 |
| 1 | hot | C++ | 0.242 / 0.277 | 0.636 / 0.722 | 2.476 | 2.675 | 1.00 / 1.00 | 19.25 / 25.88 |
| 1 | hot | Rattle | 0.671 / 0.717 | 0.671 / 0.817 | 1.324 | 1.119 | 1.00 / 1.00 | 16.12 / 25.94 |
| 8 | balanced | C++ | 0.112 / 0.127 | 0.328 / 0.345 | 4.096 | 2.741 | 3.21 / 3.47 | 19.38 / 30.98 |
| 8 | balanced | Rattle | 0.125 / 0.143 | 0.315 / 0.402 | 2.427 | 2.717 | 3.18 / 3.35 | 16.25 / 31.05 |
| 8 | hot | C++ | 0.126 / 0.137 | 0.366 / 0.415 | 2.908 | 2.880 | 3.34 / 3.60 | 19.38 / 30.87 |
| 8 | hot | Rattle | 0.179 / 0.192 | 0.327 / 0.351 | 1.984 | 1.824 | 4.40 / 3.73 | 16.25 / 30.94 |

At eight jobs the C++ and Rattle implementations finished sooner
in every measured pair across both runs. On balanced input the second
run put Vox at 2.74 times the elapsed time of C++ and 2.72 times
that of Rattle. At one job on repeated bytes the gap with Rattle
was smaller and individual pairs crossed over. The repeat used
the same binaries as the first run, including C++ from GCC 14.2
with `-O3 -march=native`.

The largest swing was in the eight-job comparison with C++ on
balanced input. The median Vox time fell from 0.582 to 0.345 s
while C++ fell from 0.158 to 0.127 s. The guest had eight CPUs
available but neither program sustained four on that input in
the second run. These measurements establish a gap on this VM.
They cannot say how much of the gap comes from starting workers,
handling input or updating counters. The programs also make
different guarantees. Only the Vox model has a theorem about
each final bin. The Rattle driver permits panics and the C++
implementation has no formal contract.

### Identical objects on Linux

Both builds passed the preflight. Each saw eight domains on the
eight-job uniform and skewed workloads. The builds had identical
`.cmx` and `.o` files for all six modules and identical linked
instructions. The two complete executables were also byte-identical.
All twelve median paired allocation ratios were exactly 1.
The following table reports minimum and median seconds
and the median within-pair time ratio. The remaining columns are
medians for the annotated build, with allocation per call measured
in a separate process.

| Jobs | Work | Plain (s) | Vox (s) | Time | Vox CPU | Peak MiB | Allocated bytes |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | uniform | 0.711 / 0.785 | 0.702 / 0.764 | 0.958 | 1.00 | 9.7 | 525,016 |
| 1 | skew | 0.671 / 0.750 | 0.577 / 0.802 | 1.021 | 1.00 | 9.7 | 525,016 |
| 1 | ordered | 0.534 / 0.690 | 0.644 / 0.678 | 1.005 | 1.00 | 12.7 | 852,696 |
| 1 | reader | 0.857 / 1.023 | 0.854 / 0.936 | 0.912 | 1.00 | 30.9 | 12,125,672 |
| 1 | balanced | 0.430 / 0.444 | 0.419 / 0.482 | 1.026 | 1.00 | 25.9 | 549,040 |
| 1 | hot | 0.746 / 0.826 | 0.726 / 0.771 | 0.968 | 1.00 | 26.0 | 549,048 |
| 8 | uniform | 0.254 / 0.275 | 0.180 / 0.279 | 1.001 | 4.57 | 35.9 | 2,103,968 |
| 8 | skew | 0.260 / 0.272 | 0.275 / 0.329 | 1.067 | 3.90 | 35.7 | 2,103,968 |
| 8 | ordered | 0.239 / 0.251 | 0.230 / 0.246 | 0.990 | 4.10 | 37.6 | 2,431,648 |
| 8 | reader | 0.569 / 0.591 | 0.573 / 0.591 | 1.013 | 3.28 | 25.0 | 12,137,584 |
| 8 | balanced | 0.276 / 0.283 | 0.267 / 0.301 | 1.062 | 3.78 | 31.1 | 559,944 |
| 8 | hot | 0.315 / 0.328 | 0.292 / 0.321 | 0.959 | 4.08 | 31.0 | 559,952 |

The one-job reader was the only library comparison outside the
7.5% band. Its paired ratio fell from 0.912 to 0.849 in a
[12-pair repeat](benchmarks/0.1.0/linux-repeat.json). Median
times in the repeat were 1.276 s for the plain build and 1.167 s
for Vox. The minima were 0.936 and 0.909 s. Both allocated
12,125,672 bytes per call. In [24 pairs of the same command](benchmarks/0.1.0/linux-noise.json)
the median ratio was 1.013 and individual pairs ranged from
0.602 to 1.522. With that variability and the same native code,
the experiment gives us no reason to claim a reader speedup.

## What a contributor has to review

The 0.3.0 full check uses 2,711 physical lines of AnTT templates,
including 128 shared lines and 34 proof files. The contract lists
111 claims and 28 assumption entries. The 68 library claims and
81 recall claims overlap. The separate user-supplied proof in the
Vermod example lives outside these counts. The current
[Vox contracts](vox/contracts.json) and [library contract](aurox/vox.json)
occupy 85 and 65 lines.

### Baseline in 0.1.0

The Vox checker recognizes the ordinary OxCaml implementation. The
checked functions need no inline proof annotations. The
[contract descriptions](vox/contracts.json) and [Aurox sidecar](aurox/vox.json)
add 45 and 46 physical lines, respectively. `Aurox.Parallel` uses
the same source as the core scheduler. Each author edits one copy.

The [inventory](benchmarks/0.1.0/editor.json) groups the handwritten
AnTT inputs by the change a reviewer would see. It counts physical
lines including comments, imports, model definitions and blank lines.
The 128-line arithmetic template appears once. The additions below
start from the reusable pool. Each assumption entry can express
several conditions. Counts of entries and claims are review aids,
and say little about the difficulty of a proof.

| Change | Additional lines | Additional claims | Additional assumption entries |
| --- | ---: | ---: | ---: |
| Arithmetic and reusable pool, including fresh workers | 617 | 24 | 11 |
| Reader and rotating storage | 394 | 17 | 5 |
| Signature, histogram and both schedulers | 415 | 16 | 4 |
| Ordered selection | 143 | 6 | 4 |
| **Combined** | **1,569** | **63** | **24** |

The [Guide test](examples/vox/check.py) switches one functor argument
in the histogram caller. It edits no other file and no proof. The
reviewer still has to examine the translation and the assumptions.
For example, the [selection inspector](vox/reader/selection.ml) is separate
from those 143 lines. It checks the typed branches and their bindings.

### Time to a useful diagnostic

The [editor experiment](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/editor_trial.py) talks to a new
`vox lsp` server over pipes. Each session has an empty workspace
and no previous evidence. It opens a buffer containing the unsafe
ceiling division. It checks the version, location of `n + grain`,
diagnostic V101, input pair and expected answer. It then repairs
the expression and checks that the diagnostic disappears. Six more
edit and repair cycles follow in that session.

We compared [60811f0](https://github.com/querygraph/vox/tree/60811f0)
and [d0da11b](https://github.com/querygraph/vox/tree/d0da11b) on the
development Mac. Both builds used eight jobs and the same scheduler
source. A warmup pair preceded six pairs of fresh sessions, alternating
which build started first. Startup ends at initialization. First
open includes building typing dependencies. Repeated edit and repair
times are the median within each session. The table gives the minimum
and median of the six sessions and the median paired ratio. The
process counters cover the entire session, including child processes.

| Measure | 60811f0 min / median | d0da11b min / median | Paired current / previous |
| --- | ---: | ---: | ---: |
| Initialize, s | 0.401 / 0.468 | 0.440 / 0.474 | 0.992 |
| First error, s | 13.458 / 15.109 | 11.704 / 14.017 | 0.894 |
| First repair, s | 0.856 / 1.083 | 0.776 / 0.925 | 0.934 |
| Repeat error, s | 0.385 / 0.408 | 0.356 / 0.399 | 0.981 |
| Repeat repair, s | 0.732 / 0.779 | 0.363 / 0.392 | 0.495 |
| Session, s | 22.357 / 24.638 | 17.755 / 20.654 | 0.830 |
| CPU, s | 50.045 / 51.001 | 38.256 / 40.413 | 0.788 |
| Retired instructions, billions | 20.484 / 20.496 | 11.993 / 12.011 | 0.586 |
| Peak RSS, MiB | 186.9 / 190.0 | 187.9 / 188.9 | 1.000 |

The Mac was also running both release checks, one in a Linux VM.
The cold wait is still long. After the first successful repair, the
server can skip arithmetic samples for an identical passing report.
It retypes and inspects every buffer and recomputes every error.
That specific repair took about half as long. A change to the report
needs fresh samples. There is no proof replay in this experiment.

To repeat from the checkout under test, give the script a trusted
second checkout. It runs the server from both directories.

```sh
git clone https://github.com/querygraph/vox.git ../vox-before-editor
git -C ../vox-before-editor checkout --detach 60811f02535ca844c04128a47daf76fa6718eba7
VOX_JOBS=8 LEANOX_MAX_DOMAINS=8 PYTHONPATH=vox opam exec --switch=5.4.0+ox -- \
  python3 -B benchmarks/editor_trial.py --previous ../vox-before-editor
```

## Reproducing the two archives

Start with a clean checkout of [Vox 0.1.0](https://github.com/querygraph/vox/releases/tag/v0.1.0)
and the [tools for replay](vox/README.md#tools). The release checks
the full application at one and eight jobs, then checks the standalone
package at eight. Each host must see the same results and logical
inputs in both full checks. A worker besides the caller must have
done work in each parallel run.

Compare the [macOS receipt](benchmarks/0.1.0/macos-replay.json)
and [Debian receipt](benchmarks/0.1.0/linux-replay.json). Both runs
used [d0da11b](https://github.com/querygraph/vox/tree/d0da11b37db2a7848c1cd02222514c2f90a0441c),
the same proof inputs as the tag. The Mac used Python 3.15 and Dune
3.22.2. The Linux guest used Python 3.13 and Dune 3.25.0. Both used
OxCaml 5.4.0+ox, Lean 4.37.0 and the same pair of Linux AnTT binaries.
The Mac sent its AnTT checks to a container. The Debian checkout
ran them locally. Each used a fresh proof cache.

The two Aurox archives matched byte for byte. So did the two
proof archives. The release includes the Mac receipt. Its portable
fields agree with the Linux receipt. The evidence identifiers are
local to each build. Comparing the inputs of the observation digests
showed two host differences. The AnTT binaries have different paths
but the same hashes. The native Lean binaries differ by platform.
To compare a fresh build with the release, put all four downloads
in one directory and run these commands.

```sh
downloads="$HOME/Downloads/vox-0.1.0"
(cd "$downloads" && shasum -a 256 -c SHA256SUMS)
make vox-release JOBS=8 VOX_COMPARE_RELEASE="$downloads"
```

The comparison reads the downloaded package without running its
contents. As a negative test, we truncated each archive by one byte
in a temporary copy and separately changed each of the eight portable
receipt fields. The checker rejected all ten copies.

## Check the published samples

From the repository root, use Python 3.10 or newer.

```sh
PYTHONPATH=vox python3 -B benchmarks/verify.py
```

The [checker](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/verify.py) verifies the pairing and warmup
order of prover and native runs. It checks editor session lengths
and the two release receipts. It also recomputes every summary and
checks how the original runs, repeats, controls and two revisions
of the histogram relate to one another. Reproducing the experiments
requires the toolchains described above.
