# AnTT and Lean in Vox

## Where do I write a proof?

With [Vox 0.5.0](GUIDE.md#build-and-run-vox),
write these two lines in `counter.ml`.

```ocaml
let advance i = if i < max_int then i + 1 else i
let forward i = advance i >= i [@@vox.check]
```

Vox reads the typed annotations produced alongside `counter.cmx`. An addition
can create a range obligation without a marker. You supply the
application requirement. Here `forward` says the next counter
value is never smaller. Put `[@@vox.check]` on the property
here or on its `val` in `counter.mli`.

Run `vox check counter.ml`. The file report shows what Vox
proved for each function. Both claims here are automatic.
Run `vox prove counter.ml` for a fresh proof and its full types.
To take over the safety proof for `advance`, run
`vox model counter.ml --goal advance`. Copy the template into
`counter.antt` and complete the proof.

```antt
from Code.Machine use before, step

proof_advance : Code.Goal_advance
proof_advance lo hi _ _ i low high =
  ((λ room.
      ((before low (step i), room),
       (before low (step i), room))),
   λ _. (low, high))
```

When there is room, the new value is above the lower bound
and still within the upper one. We use that fact twice, once
for the addition and once for its result. At the limit the
original bounds on `i` suffice.

Rerun `vox check counter.ml`. Find the line of `proof_advance`.
This checks the same obligation as before. To demand something
stronger, add a separate
`law_advance`. [Try both proof styles](GUIDE.md#follow-a-cursor-to-the-boundary).

For an induction over data you can take over one clause
at a time. Try `vox model examples/album/album.ml --goal filled --split`
in the checkout. Vox works out the patterns and recursive
arguments. It leaves a hole and a suggestion on each line.
You choose the terms. Read [the album exercise](GUIDE.md#ask-vox-for-the-individual-cases)
to check the completed proof. The command that drafts it never
edits the companion.

Why keep the `.ml` extension? The [Rattle reference](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/REFERENCE.md#a-crate)
puts contracts with the program in `.rt` files, accepts `.rs` for
code without contracts and gives AnTT its own directories for
specifications and proofs. OxCaml already has attributes and
signatures. They let the editor, compiler and native build keep
using the original files. The companion is the part you own.
Generated AnTT lives in the proof directory.

A successful file check applies to the listed claims. A
helper can be part of someone else's proof without a claim
of its own. If a file has no generated obligation or named
law, Vox asks for a property. For instance, it cannot tell
whether a pure function on colors should swap red with green
or keep both. Only its author can supply that intention.

Vox uses AnTT to check properties of a model extracted from
supported, typed OxCaml. We trust the extraction and native
compiler. Identical object files show that the proof tooling
left this program unchanged. That comparison cannot establish
the correctness of the compiler.
See the [assumptions](ARCHITECTURE.md#vox) and the
[development examples](examples/programs/).

## Decision for Vox

Use AnTT for new Aurox proofs. Keep the stock Lean kernel for an
independent arithmetic check. [Vermod](https://firstpair.org/read/vermod/)
supports two paths. Authors of Lean definitions can keep the original
slean and LeanOx pair. For the TypeSec memory policy, Rattle and Vox
check native implementations against shared definitions in AnTT.
The [admission project](GUIDE.md#a-decision-with-an-independent-rule)
begins with a handwritten OxCaml decision and uses no Lean.

The [paired experiment](VOX_BENCHMARKS.md#the-first-prover-decision)
used the same two scheduler functions. With eight CPUs the median time
after a proof-body edit was 0.817 seconds for AnTT and 4.250 seconds
for Lean. The median paired ratio was 0.193. There was no reliable
winner on the first run at eight CPUs, and Lean won the cold single-CPU
trials. This is a result for these proof builds. Neither prover runs in
the deployed library.

The [0.2.0 release](VOX_BENCHMARKS.md#v5-release-replay) checks 81
claims with both AnTT kernels, including the [TypeSec policy and
client](examples/typesec/). The standalone Aurox distribution
needs 49 of those, including the array initializer, histogram and
ordered selection. The Lean replay checks three statements with its
own axiom policy. Each kernel checks a specified proposition. Vox
still relies on the translation of the native program and the stated
runtime assumptions. See the [trust boundary](ARCHITECTURE.md#vox).

The [bounded range implementation](vox/proofs/RangeOrder.antt)
adds 21 AnTT claims to the full check. Its `selection_result` theorem
relates three implementations to the original sequential observation,
including failure. That version of the library replayed 68 claims by itself.
Lean still checks the same arithmetic independently.

In 0.3.0, the [typed caller](vox/proofs/SourceRecall.antt) added
nine further claims. The root project checked 111 AnTT and three
Lean claims. The [Vermod path](GUIDE.md#check-both-implementations-through-vermod)
selects the 81 claims needed for recall and adds a separate user
law. Its 82 claims overlap the root set. The user law ties the
typed policy tables to the same specification as the Rattle
functions. Rattle checks a closed client against every table row.
Neither a Lean installation nor a Lean export enters this path.

Vox 0.5.0 checks 163 AnTT claims at the root. They include
the 101 claims checked in standalone Aurox. The three Lean
scheduler facts stay in the full root check. A file or project
of your own adds its own named claims. See [the file report](GUIDE.md#who-proved-what).

## Initial review

Review of [anthropics/rattle at 3237c149][release] against LeanOx
`6de387a`, 2026-12-18. The following proposal predates the experiments
and informed the [Vox plan](VERIFIED_OXCAML.md).

**Try AnTT for checking pure OxCaml functions that we already ship.**
Keep Lean as the authority for Lean declarations, Mathlib and
[verified modules](VERIFIED-MODULES.md). Spend the first experiment on
the gap between a theorem about natural numbers and the machine arithmetic
in our scheduler. A second full frontend would leave that gap open.

## A proof about the scheduler

[Scheduler.lean](proofs/Scheduler.lean) proves coverage, ownership and
disjointness for a mathematical partition. [The compiled
test](test/compiled_test.ml#L561) compares examples with the hand-written
[OxCaml implementation](lib/parallel.ml#L14). The open question is whether
the latter computes that partition for **every** valid machine input.

I compiled the unmodified `lib/parallel.ml` with `5.4.0+ox` and compared it
with a deliberately changed formula in a temporary client. For `n = 2`
and `g = max_int = 4611686018427387903` on a 63-bit int build, the
results differed.

| Count for positive n | OxCaml result |
| --- | --- |
| Current `1 + (n - 1) / g` | 1, with range [0, 2) |
| Mutation `(n + g - 1) / g` | −1 |

Both formulas give 1 over the naturals. This is a negative test for a
proposed verifier. The current code passed. At this point the
experiment covered only the compiled arithmetic.

1. Use the OxCaml compiler's typed tree for `chunks` and `range`. Recognize
   only the operations these functions use, by resolved identity. Reject
   unknown operations. Preserve branch conditions, intermediate results,
   integer width and the array bound. Start with the valid-input path.
2. Emit a small expression tree as data. Define its semantics in AnTT
   using checked integer arithmetic. Require every executed operation to
   be in range, divisors positive and operands of natural subtraction
   ordered. Prove that evaluation succeeds and agrees with the mathematical
   count and endpoints. Assume `0 ≤ n ≤ Sys.max_array_length`,
   `1 ≤ g ≤ max_int` and, for a range, `0 ≤ k < chunks(n,g)`.
   In particular, derive `k*g < n` before relying on the product.
3. Bind the check to the exact input, emitted tree, tool versions,
   assumptions and reviewed theorem. Change the source formula and require
   a failed arithmetic obligation. Also change the last endpoint by one
   and require a failed equality. A timeout or unsupported syntax counts
   as inconclusive. Neither can authorize a build.
4. Use the **same tree** in Lean as a control, importing the existing
   partition results. Compare proof effort, diagnostic quality and the
   cost of a small edit. Measure cold checks and single-body edits
   separately at one and eight workers, with interleaved trials, minimum,
   median, allocations and peak memory. Keep AnTT only if savings in
   proof effort or edit time justify maintaining a second toolchain.

The typed-tree reader, correspondence of the semantics to OxCaml, compiler,
runtime, atomic claims and worker joins remain trusted. The two provers would
check their own statements. A shared input does not prove those statements
equivalent. Keep the experiment outside the Vermod pin and production
build. No proof-time execution of Lean IR is needed.

## What the release changes

- **For proof authors.** [AnTT][antt] offers predictable bidirectional
  tactics without a mutable goal state, explicit unfolding and computational
  univalence. Its predicative Cartesian cubical theory has no Lean-style
  `Prop` or general proof irrelevance. Lean's erasure rules cannot simply
  carry over. [Translated Mathlib][math] covers all but 88 of 230,940
  theorems in the stated scope. [The port][trust] changes how propositions
  and types are represented and uses classical assumptions. A successful
  check establishes the translated statement.
- **For the checker.** The [kernel protocol][wire] separates interface,
  body, native-operation and unfolding-rank dependencies. The [Rust
  implementation][reads] records even a missing body. [LeanOx](lib/reads.ml)
  already reuses theorem interfaces. Measure how often changes to ordinary
  definitions invalidate clients that only read their types. Keep current
  invalidation in force until all reduction paths, including memo hits,
  account for their dependencies and [fresh replay](test/incremental_test.ml)
  agrees. Preserve Lean's transparency rules.
- **For a future OxCaml kernel.** The [Rust traits][traits] give two
  implementations a common byte protocol. If independent AnTT checking
  becomes a goal, replay complete sessions against both before writing
  an OxCaml checker. Start with checked admissions only and distinguish
  refusals, unsupported inputs and resource limits. [Export digests][export]
  alone cannot establish which name, interface and body belong together.
  Share scheduling machinery where measured useful. Keep conversion,
  inductives and universes specific to each theory.
- **For applications.** [Rattle][rattle] verifies programs against its own
  MIR. Its source lowering is trusted. [Foreign calls][foreign] introduce
  axioms and lose the executable guarantee. Linking a Rattle library would
  leave the OxCaml caller outside that proof. The useful idea is to give
  the actual program representation a semantics.

## Conditions for an experiment

The release is an unmaintained research preview with [known soundness
issues][overview]. Use a pinned x86-64 Linux build with overflow checks.
On macOS the release lacks the second kernel, cache and memory monitor.
Use a fixed source snapshot, a fresh private `ANTT_CACHE_DIR` for each
verdict, no interfaces, axioms or native extensions, then
[`antt-core --kernel both --show NAME`][core] on that cache. Review
the statement and dependencies. Treat warm caches as performance data only.
The second checker shares ancestry with the first. Its [reported Lean
proof][proved] is unpublished and covers a translation of the checking
rules under specific hypotheses. It gives no assurance about our translator.

[release]: https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56
[antt]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md
[math]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/mathlib/README.md
[trust]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/mathlib/TRUST.md
[wire]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/kernel/wire.md
[reads]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/kernels/judge/src/reads.rs
[traits]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/crates/antt-bytes/src/wire.rs
[export]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/export-format.md
[rattle]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/README.md
[foreign]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/THREAT_MODEL.md#with-foreign-code
[overview]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md
[core]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/core-checker.md
[proved]: https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/kernel/proved.md
