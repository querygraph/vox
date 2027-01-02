# Vox · Verified OxCaml

**Make OxCaml the fastest and most beautiful language in which to write
verified parallel software.**

Design and build plan · 2027-01-01 · [Active goal](GOAL.md) ·
[Research behind the choice of provers](ANTT.md)

The design as it stands today is in [DESIGN.md](DESIGN.md), and the next
improvements are in [ROADMAP.md](ROADMAP.md). This page keeps the first plan
and the record of each milestone.

**Vox combines AnTT and OxCaml.** AnTT checks contracts over programs
extracted from the OxCaml compiler. Lean supplies a comparison and a
connection to existing proofs. The source is in [vox/](vox/).
**Aurox** is the Vox ecosystem of libraries, tools and examples.
Its avatar is an aurochs named Aurox.

Write the algorithm once, in ordinary OxCaml. State what clients can rely
on at the module boundary. Prove why the implementation meets that
contract for every allowed input and schedule. Ship the same native code
that we measured.

Our first customer is LeanOx. The first function is
[`Parallel.chunks`](lib/parallel.ml#L14). The first parallel result is
`Parallel.init` with the observable behavior of a sequential array
initializer. The first application is a parallel reader that reports the
same data or the same first error as a sequential reader. Each step must
remove a real assumption from the previous one.

| Milestone | The question that decides whether to continue |
| --- | --- |
| V0 · Capture | Can we identify exactly which code we are checking? |
| V1 · Arithmetic | Can we detect an unsafe rewrite while proving the shipped formulas? |
| V2 · Parallelism | Can a client use a sequential specification under every allowed schedule? |
| V3 · Application | Does the specification survive real buffer reuse, exceptions and overlapping batches? |
| V4 · Release | Can someone outside LeanOx verify a fast program without knowing our scheduler? |
| [V5 · Recall](#v5--verified-parallel-recall) | Which IDs does the caller actually receive when a hidden match comes first? |
| [V6 · Bounded ranges](#v6--bounded-ranges) | Can a worker keep only its first few answers and still report a later error? |
| [V7 · A policy decision as data](#v7--a-policy-decision-as-data) | Can a verifier catch a swapped field that preserves the IDs but changes the reason? |
| [V8 · Verified first matches](#v8--verified-first-matches) | How soon can a reader stop, and which revision did it see? |
| [V9 · A module of your own](#v9--a-module-of-your-own) | Can a new author verify a new program without changing Vox? |
| [V10 · Module interfaces](#v10--module-interfaces) | Can we change providers without changing the client's proof? |
| [V11 · Integers and array bounds](#v11--integers-and-array-bounds) | Can a compiler prove that each executed operation is in range? |
| [V12 · Parallel callbacks](#v12--parallel-callbacks) | Does my own callback give the same answer under every allowed schedule? |
| [V13 · Signed arithmetic](#v13--signed-arithmetic) | Can I check both the guard and an index computed from two inputs? |
| [V14 · Project builds](#v14--project-builds) | Which proofs survive an edit to a shared library? |
| [V15 · Properties over data](#v15--properties-over-data) | Can I complete the exact property Vox tried to prove for my own data? |
| [V16 · Options in checked arithmetic](#v16--options-in-checked-arithmetic) | Can the same function be safe and precise about absence? |
| [V17 · Named contracts](#v17--named-contracts) | Which inputs may I pass, and what answer do I get back? |
| [V18 · Contracts across files](#v18--contracts-across-files) | Will a worker respect the rules of a library in another file? |
| [V19 · Immutable records](#v19--immutable-records) | Will the proof notice a swap of two fields of the same type? |
| [V20 · Structural induction](#v20--structural-induction) | Can Vox prove something for every tree without an AnTT file? |
| [V21 · Pure callbacks](#v21--pure-callbacks) | Can we replace two traversals by one for arbitrary functions? |
| [V22 · Postconditions over data](#v22--postconditions-over-data) | Can my signature say what a data operation returns? |
| [V23 · Preconditions over data](#v23--preconditions-over-data) | Can I tell that every call passed a valid argument? |
| [V24 · Mixed modules](#v24--mixed-modules) | Can a single implementation contain state transitions and parallel arithmetic? |
| [V25 · Reusing a worker pool](#v25--reusing-a-worker-pool) | Do the guarantees survive the next batch? |
| [V26 · Parallel functions on data](#v26--parallel-functions-on-data) | Can the proof for one input verify a parallel batch? |
| [V27 · Parallel maps across files](#v27--parallel-maps-across-files) | Can I use a verified data library from a parallel client? |
| [V28 · Scheduling arguments](#v28--scheduling-arguments) | Can the caller choose the worker count and grain at run time? |
| [V29 · Integer fields](#v29--integer-fields) | Does correcting a negative reading preserve its station? |
| [V30 · Arithmetic from records](#v30--arithmetic-from-records) | Can workers use an immutable record to bound an addition? |
| [V31 · Functional updates](#v31--functional-updates) | Can a worker construct a record and prove how it changed? |
| [V32 · Record arrays](#v32--record-arrays) | Can we read the same record twice and rely on its fields? |
| [V33 · Scaling integers](#v33--scaling-integers) | Can a literal factor help us read the right channel of a pixel? |
| [V34 · A project of your own](#v34--a-project-of-your-own) | What has Vox proved across a whole project? |
| [V35 · One reader per project](#v35--one-reader-per-project) | Can modules share preparation and keep their own evidence? |
| [V36 · Ordered alternatives and aliases](#v36--ordered-alternatives-and-aliases) | Which address wins when two patterns match? |
| [V37 · Match guards](#v37--match-guards) | Which calls does the program really make? |
| [V38 · Guarded option workers](#v38--guarded-option-workers) | Can a guard overflow before a worker returns? |
| [V39 · A promise at every position](#v39--a-promise-at-every-position) | Will the right answer reach every position of a parallel result? |
| [V40 · Number the rows](#v40--number-the-rows) | Can we prove Rattle's row numbering rule in ordinary OxCaml? |
| [V41 · Ordinary assertions](#v41--ordinary-assertions) | Can I start with the assertions I already write? |
| [V42 · Integer helpers](#v42--integer-helpers) | Can I use the familiar integer functions without rewriting them? |
| [V43 · Optional values](#v43--optional-values) | Can a default fail even if the value is present? |
| [V44 · Parallel results](#v44--parallel-results) | How much does it cost to return an answer in order? |
| [V45 · Direct array traversals](#v45--direct-array-traversals) | Can I verify the loop I have today? |
| [V46 · A direct reference](#v46--a-direct-reference) | Can I replace this loop with a pool and get the same answers? |
| [V47 · A running total](#v47--a-running-total) | Can I check an accumulator without writing an induction? |
| [V48 · A private counter](#v48--a-private-counter) | Can I check a for loop that updates a local variable? |
| [V49 · Filling a private array](#v49--filling-a-private-array) | Can I prove every slot in my output gets the right value? |
| [V50 · Write a predicate once](#v50--write-a-predicate-once) | Can I share a contract across different kinds of data? |
| [V51 · Replace a loop without changing answers](#v51--replace-a-loop-without-changing-answers) | Can I remove a temporary array and prove the result is unchanged? |
| [V52 · Disjoint writes](#v52--disjoint-writes) | Can I give workers separate pieces of one output array? |
| [V53 · Range arguments](#v53--range-arguments) | Can the caller choose how to split the writes? |
| [V54 · Parallel replacement loops](#v54--parallel-replacement-loops) | Can I split a working loop without changing its answers? |
| [V55 · Find the first match](#v55--find-the-first-match) | Which reading first crossed the limit? |
| [V56 · Retrieve the first match](#v56--retrieve-the-first-match) | Which item did the search find? |
| [V57 · Check a whole batch](#v57--check-a-whole-batch) | Do all these readings meet the rule? |
| [V58 · A condition on every input](#v58--a-condition-on-every-input) | Can one validation protect the rest of the work? |
| [V59 · A checked entry point](#v59--a-checked-entry-point) | Can Vox check that my caller really tests the array? |
| [V60 · Validate before parallel work](#v60--validate-before-parallel-work) | Can the public function start a pool only on acceptance? |
| [V61 · Reuse a pool behind a checked call](#v61--reuse-a-pool-behind-a-checked-call) | Can the caller supply the pool? |
| [V62 · Callers with settings](#v62--callers-with-settings) | Can the caller choose the schedule as well? |
| [V63 · Check part of an existing file](#v63--check-part-of-an-existing-file) | Can I verify a function without rewriting the rest of the file? |
| [V64 · Check part of a library](#v64--check-part-of-a-library) | Can I publish a checked function alongside ordinary I/O? |
| [V65 · Keep a promised result](#v65--keep-a-promised-result) | Can a build catch a missing guarantee? |
| [V66 · Review a change to a predicate](#v66--review-a-change-to-a-predicate) | Can I tell when the promise itself has changed? |
| [V67 · Follow a promise through the project](#v67--follow-a-promise-through-the-project) | Which callers relied on the rule I just changed? |
| [V68 · More everyday OxCaml](#v68--more-everyday-oxcaml) | Can I keep the accumulator and the equality I wrote? |
| [V69 · Review in the editor](#v69--review-in-the-editor) | Can I read and accept a changed rule where I edit it? |
| [V70 · Follow one assertion](#v70--follow-one-assertion) | Which part of my test does this proof justify? |
| [V71 · Derive a missing fact](#v71--derive-a-missing-fact) | Can Vox propose the rule and find help without changing what I asked? |
| [V72 · Finish one case](#v72--finish-one-case) | Can I supply the missing step and leave the other branches to Vox? |
| [V73 · Keep the history](#v73--keep-the-history) | Can I see when a case lost its proof and why it came back? |

[Vox 0.7.0](https://github.com/querygraph/vox/releases/tag/v0.7.0)
includes contract checks through V65. Choose one function in
[VS Code](GUIDE.md#verify-a-function-in-vs-code). Compare
[two implementations](GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel)
and [name a rule to keep in CI](GUIDE.md#can-ci-catch-a-deleted-contract).

[Vox 0.6.0](https://github.com/querygraph/vox/releases/tag/v0.6.0)
covered 215 checks through V42. [Check a worker's assertion](GUIDE.md#can-vox-check-my-assertions)
or [ask for a result at every position](GUIDE.md#what-did-each-worker-return).
[Number the rows of an image](GUIDE.md#which-row-contains-this-pixel)
to compare the approach with Rattle's parallel chunks.

[Vox 0.5.0](https://github.com/querygraph/vox/releases/tag/v0.5.0)
covered 145 checks through V28. Follow a guarantee through
[a call that discards the answer](GUIDE.md#when-is-a-call-allowed),
[a worker in another module](GUIDE.md#how-does-a-worker-use-another-library)
and [a caller that controls the schedule](GUIDE.md#can-the-caller-choose-a-schedule).

[Vox 0.4.0](https://github.com/querygraph/vox/releases/tag/v0.4.0)
covered all 110 checks through V21. Check
[an ordinary OxCaml file](GUIDE.md#getting-started-from-a-blank-directory)
or [a project](GUIDE.md#which-proofs-survive-an-edit).
All 40 checks through V7 passed with [Vox 0.3.0](https://github.com/querygraph/vox/releases/tag/v0.3.0)
and [TypeSec 1.1.0](https://github.com/querygraph/typesec/releases/tag/v1.1.0).
Run the [baseline](#start-here-today), follow the
[path for working programmers](#the-path-for-working-programmers),
check the [implementation plan](#build-order) or
[reproduce the public release](GUIDE.md#reproduce-a-release).

## Editor milestone

An existing application should be the first exercise.
Choose one function from VS Code. See the difference
between proving safety and proving the intended result.
Keep the original file and every compiled binding.

- [x] Ask OxCaml for top-level function locations. Test
  nested functions, comments, strings and UTF-8.
- [x] Give a temporary selection its own proof identity.
  Check the implementation, signature and dependencies
  without running any initializer. Reject replay as
  a different selection or a whole-file proof.
- [x] Show inline actions, a picker, proof scope, result
  and diagnostics. Treat an editor change as invalidation.
- [x] Exercise real AnTT checks and a failing contract in
  a VS Code extension host. Support an existing Linux
  proof host without a compiler bootstrap.
- [x] Package the extension with a matching Vox command.
  Document prerequisites and a complete first use.

### Ship the editor with Vox 0.7.0

- [x] Include a versioned VSIX, its checksum and the
  matching Vox command in the release. Rebuild the
  same package from the release sources.
- [x] Show the first successful check, an unsaved
  mistake, a repair and the generated proof in the
  Guide. Include an Apple Silicon setup that reuses
  existing AnTT executables.
- [x] Measure first, edited and unchanged checks on
  the editor host. Compare independent control checks
  in sequence and in parallel. Preserve the failure
  diagnostics and both kernel results.
- [x] Test the exact candidate VSIX in an isolated VS
  Code profile. Check new and reused results, source
  positions, cancellation and stale results.

- [x] Compile a changed buffer even if only an unrelated
  initializer changed. Reuse the last session proof only
  after an exact match of all generated modules and claims.
  Test a changed goal, a real counterexample, a restart
  and a repair. Keep the scope visible in the editor.

### Use the editor with OxCaml and Docker

- [x] Pin the two Linux x86-64 AnTT executables, their
  library and notices. Package them for Docker without
  rebuilding Rattle. Test actual kernel replay.
- [x] Include a private driver runtime in the VSIX.
  Discover the OxCaml tools and prepare a local checker
  on demand. Keep explicit local and SSH setups working.
- [x] Test a first install on Intel Mac, Apple Silicon
  and Linux x86-64 without a Rattle checkout or a host
  Python installation. Check pin failures, offline reuse,
  restart and a real rejected program.

### Start from a new Mac and run a complete application

- [x] Verify the [compiler installer](docs/start/mac-oxcaml.sh)
  with an empty opam root on both Mac architectures.
  Preserve existing compilers and check the Intel change.
- [x] Check the [VS Code](GUIDE.md#start-with-vs-code) and
  [command-line](GUIDE.md#start-with-the-command-line) paths with
  one VSIX. Try a fresh download and a local copy. Reject a
  changed archive and keep a working installation intact.
- [x] [Run TypeSec in the editor](GUIDE.md#run-typesec-inside-vs-code).
  Compare all eleven native examples, isolate the two bad edits,
  check 82 claims in both kernels and open the exact source proof.
  Verify that one native example alone cannot display a proof.
- [x] [Write a search policy from scratch](GUIDE.md#write-the-search-rule-yourself).
  Check the same starter file in the editor and CLI. Change a
  hidden result into a redacted stub. Check the failed case,
  reproduce it natively and preserve the learner’s edits.
- [x] Check the [download page](docs/start/) with the exact
  release files. Compare public downloads and copy the commands
  back out of the published Guide.

## What using it should feel like

Keep the executable language **ordinary OxCaml**. A new project
starts with a `.ml` file. An optional `.mli` states its public
interface. Both can carry requests such as `[@@vox.check]`.
Use the compiler's typed program for translation, so the meaning
of a name comes from the same compilation that made the object.

The plan needs no separate `.vox` dialect. A supported operation
can create its own obligation. For example, an immutable array
read needs a proof that its index is in range. The author supplies
the intended behavior, such as “advancing never moves backwards.”
Vox generates AnTT and tries to construct a proof. Where that
stops, take the exact obligation from `vox model file.ml --goal f`
and give its proof in `file.antt`. Keep authored proofs separate
from generated files so rebuilding preserves the author's work.
An uncovered construct must produce a diagnostic. A successful
check must say exactly which properties and assumptions it covers.

A library author writes a normal signature and an implementation. Alongside
the signature lives a small contract that names the public operation,
the mathematical observation and the allowed effects. Dune checks the
implementation against it. A caller uses the contract without opening
the implementation. A proof author can inspect the exact proposition
and use a prover directly when automation stops.

Proof authorship follows the contract. The library maintainer owns
the scheduler laws. The application maintainer owns the callback
preconditions and the promised result. Vox supplies the mechanical
cases it can derive from the program. A person or an AI assistant
can write the remaining proof terms. Review the specification and
its connection to the native code independently of who wrote the proof.

Consider a caller that wants to decode independent records.

```ocaml
let decode_batch ~jobs ~grain records =
  Parallel.init ~jobs ~grain (Iarray.length records)
    (fun i -> decode (Iarray.get records i))
```

The caller should prove once that `decode` reads frozen input, uses
private scratch space and returns a value or a specified error. The
library should discharge all reasoning about workers, chunks, coverage,
ordering and publication. A change from static partitions to dynamic
claims should require **zero changes to the caller's proof** if the
contract still holds.

An overflow diagnostic should give the author a case they can run.

```text
Parallel.chunks   cannot establish that n + grain fits in int
  n = 2   grain = 4611686018427387903   target int_size = 63
  required before division, on the branch n > 0
  replay with the recorded input and target
```

Only print a counterexample after evaluating it against the failed
obligation. Otherwise show the remaining goal, relevant hypotheses and
source span. Distinguish a bad program, an incomplete proof, unsupported
syntax, exhausted resources and a broken tool.

## The path for working programmers

A person who can write a unit test should be able to take the
first three steps in ordinary OxCaml. A library author can go
further without asking every user to learn a proof language.

1. **Check the code you have.** Start with one `.ml` file.
   Follow [the lookup exercise](GUIDE.md#did-i-read-the-right-item).
   Run `vox check lookup.ml`. Say which reads and arithmetic
   operations were checked and which functions have no direct
   claim. If an operation is outside the model, point to it.
   Never silently replace a call with an assumed result.
2. **Say what a good answer is.** A bounds proof still lets a
   lookup return the first item for every valid index. Write a
   Boolean function relating the arguments to the answer. Put
   `[@@vox.ensures right]` in the signature. A check now has to
   establish that property of the returned value. Where inputs
   have a domain, use `[@@vox.requires valid]` and check every
   reached call, even one whose result is discarded.
3. **Reproduce the mistake.** Prefer a small input, the source
   location and the observed answer. Separate a counterexample
   from a proof search that ran out of ideas or time. Offer
   `vox diagnose --module lookup.ml --run` for a native
   reproduction on trusted code. Ordinary checking must never
   run a user's failing function to search for an input.
4. **Keep the guarantee when the code changes.** Use the same
   check in development and in CI. Show how a change to a public
   condition affects clients. Reuse audited evidence for unchanged
   work. Let the build link the object belonging to that check.
5. **Go parallel without rewriting the rule.** For a batch of
   lookups, reuse the scalar rule at each position. The library
   owns the facts about scheduling. The client owns the input,
   the result and the effects it asks for. Explain how the
   returned order and the first failure are determined.

A handwritten `.antt` file is an escape hatch for a stronger law
or a proof Vox cannot find. A generated obligation retains its
exact type when a person supplies the term. A reader can ask for
that type later. Keep the first success, failure and repair free
of proof terms, proof syntax and Lean tooling.

### What to borrow from Rattle

Choose the next feature by the bug it lets a programmer rule out
and the amount of extra work it asks of them. Use
[the Rattle revision we check against](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56)
as a source of real programs and specifications. For every port,
write down the input domain, observable result or error, state
changes, termination claim and assumptions. Mark any difference
before comparing the proofs or timings.

| Programmer's question | First exercise | Change that the proof must catch |
| --- | --- | --- |
| Did I get the right element? | [An indexed read](examples/contracts/counts.mli) inspired by [a vector accessor](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/tests/programs/vec/vec/src/lib.rt) | Read position zero for every valid index. |
| Does each caller respect the contract? | [Restrict a stock operation](examples/dispatch/shelf.mli) and [check its callers](examples/dispatch/test.t). | Ignore the result of an invalid call. |
| Can I replace a loop with a parallel map? | [Number image rows](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/examples/chunks/src/lib.rt) for every positive width, including a short last row. | Use the next row number for its predecessor's last pixel. |
| Can two workers fill one buffer? | [Mark the beginning of each word](examples/words/) in a fresh private array. Prove that the workers' slices are disjoint and every cell is written. | Let two workers write the boundary cell or leave a gap. |
| Will the parallel import show the same error? | [Exchange the errors at two failing positions](examples/pools/tests/native.ml). Reuse the pool after failure. | Report the first worker to finish and lose an earlier failure. |

The first read uses an immutable array of integers. Rattle's
accessor also concerns a borrowed reference and raw storage.
Likewise, filling a new immutable image can establish the pixel
values while leaving mutation and exclusive access as separate
work. Give each result its actual scope.

**How to choose work.** Start with bounds, overflow, missing data
and wrong answers. Then prioritize contracts that travel through
interfaces, reusable collection operations, simple loop invariants
and parallel workers. Add effects, ownership and word operations as
specific programs need them. For every addition ship a working
example, a realistic mistake, a repair and a replay from the
installed command. Track the time to a useful error, cold and warm
checks, native costs, extra lines of OxCaml and authored AnTT.

Our target is assurance about the program. We continue to trust the
OxCaml compiler, runtime and the translation described in
[the trust boundary](#provers-and-trust). Checking the identity of
the native object keeps the proof attached to the build. It does
not establish a theorem about its instructions. A verified x86
model is outside this plan.

## Start here today

From the repository root, build the [checkout command](vox/README.md),
put it on your path and check its version.

```sh
eval "$(opam env --switch=5.4.0+ox --set-switch)"
dune build --root . --profile release @vox/install vox.install
export PATH="$PWD/_build/install/default/bin:$PATH"
vox --version
```

After [configuring AnTT](GUIDE.md#configure-antt-once), try the
[two-file lookup](examples/lookup/) and then replay its faulty
version in a temporary directory with the installed command.

```sh
vox check examples/lookup/lookup.ml
make vox-first JOBS=4
```

Neither command needs Lean. The lookup also needs no authored
proof. Follow [the exercise](GUIDE.md#did-i-read-the-right-item)
to see the difference between a safe read and a correct result.

### Reproduce the scheduler comparison

For the separate Lean comparison, inspect a contract, check
the mathematical model with stock Lean and capture the release
implementation in an isolated build.

```sh
set -eu
export PATH="$HOME/.elan/bin:$PATH" LEANOX_CACHE=off
vox explain init
lean --version
lean proofs/Scheduler.lean
make vox-check
```

[The linked probe](vox/probe/probe.ml) checks that two elements
with grain `max_int` produce one interval [0, 2). The alternative
`(n + grain - 1) / grain` gives −1 on this target. The inspector
records the native compiler invocation and resolved expression trees
in `_build/verified_oxcaml/capture.json`. Capture makes no proof claim.

## Architecture

### One program, two consumers

```diagram
    .ml + .mli + dependencies
         + target + flags
                |
     pinned OxCaml compiler
                |
      typed implementation
          /           \
   compile            read .cmt
      |                  |
 object + .cmi     typed program
      |            + source map
      |                  |
      |              semantics
      |             + contract
      |                  |
      |           prove and replay
      |                  |
      +-- build record --+
```

Use the typed implementation from the **same build** as the object.
Vox reads the selected definitions from the compiler’s `.cmt` file
and checks them against the reviewed contract. For a release,
capture the compiler invocation, post-preprocessing inputs, imported interfaces,
target constants and object together in an isolated build. Reject a
missing, partial, mismatched or stale typed tree. A file digest identifies
bytes. It cannot establish a semantic relationship between two files.

Keep the verifier in a new, opt-in `vox/` directory. Organize
it around these interfaces, adding each when its first client lands.

| Component | Owns | Must refuse |
| --- | --- | --- |
| `Frontend` | Compiler-version-specific typed nodes, resolved paths, layouts, modes and locations | Unknown descriptors, ambiguous primitives, implicit coercions it cannot explain |
| `Program` | Small typed expression language, binders by identity, target profile, deterministic encoding | Ill-scoped or ill-typed expressions, unsupported operations |
| `Contract` | Reviewed statement, preconditions, observations, effects, allowed assumptions, required exports | Missing exports, weakened obligations, unapproved assumptions |
| `Proof` | Semantics, reusable lemmas, generated obligations, proof terms and fresh replay | Holes, unchecked admissions, missing conclusions |
| `Evidence` | Build identity, exact checked statement, dependencies, diagnostics and verdict | Stale inputs, partial results, policy mismatch |

Use one typed program representation and one source map across backends.
Keep the logical rules inside each prover. A common verdict type is
useful. A common theory of definitional equality would be a liability.

At first, emit the program **as data** and prove a theorem about its
evaluation. The prover must see the actual operations, branches and
constants. An optimizer in the translator must never simplify away an
operation whose safety is in question. As obligations grow, add a
verification-condition generator with a proved implication from its
conditions to the evaluation theorem. Until then, keep direct evaluation
as the reference.

### A contract follows a module

Begin with a sidecar keyed by compilation unit and binding. Avoid new
syntax until several real clients agree on what belongs in the interface.
The following is the proposed human-readable contract, in mathematical
notation. It is also the review checklist for the first theorem.

```text
target    M = max_int, A = Sys.max_array_length, 0 < A ≤ M
inputs    0 ≤ n ≤ A, 1 ≤ g ≤ M
count     C = ceil(n / g) over mathematical naturals

chunks(g, n)
  returns C with no exception or overflowing intermediate

range(g, n, k)  requires 0 ≤ k < C
  returns [k*g, min(n, (k+1)*g)) with no exception or overflow
  establishes 0 ≤ first < stop ≤ n
```

The expression `(k+1)*g` belongs to the specification. Evaluating it
as a machine integer could overflow. The code instead computes
`start + min g (n - start)`. Prove `k*g < n` from the mathematical count,
then `0 < n - start`, then `start + width ≤ n`. For nonempty input the
count uses `1 + (n-1)/g ≤ n`. For empty input, no division or subtraction
is needed. Prove that each live index belongs to exactly one interval
using quotient and remainder. Exercise the zero, full and short final
chunks separately.

Model signed integers with mathematical values and a representability
obligation **at each executed operation**. For this fragment prove
nonnegative operands, positive divisors and ordered subtraction. Bind the
target's integer width and array limit explicitly. A failed bound means
we cannot claim overflow freedom, even when wrapping would give the
expected final value. Add a separate semantics later for intentional
modular arithmetic.

The first reader needs parameters, local bindings, literals, comparisons,
guard sequencing, short-circuit disjunction, conditionals, integer
arithmetic, integer `min`, the array limit, `invalid_arg` and an unboxed
pair. Check resolved primitive identities and types. Include the guard
and prove its exceptional arm unreachable for valid inputs. Reject a
shadowed operator or a call to an unknown external. For unspecified
argument order, require pure total operands until all permitted orders
can be modeled.

### Provers and trust

Use [AnTT](ANTT.md) for the native implementation. Run the same
arithmetic through Lean as a control and reuse
[Scheduler.lean](proofs/Scheduler.lean). Lean remains the authority for
Lean declarations and Mathlib. The [original Vermod path](VERIFIED-MODULES.md)
starts with a proved Lean definition and generates host code. The
[second path](#where-the-two-pairs-meet) starts with a Rattle function
and a typed OxCaml client. AnTT checks the shared rules.

- Pin [Rattle 3237c149](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56).
  On x86-64 Linux build AnTT with overflow checks. Use a fixed source
  snapshot, fresh private cache, no interfaces, holes, user axioms or
  native extensions. Replay with both kernels and inspect the statement
  closure using [`antt-core`](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/core-checker.md).
  Keep AnTT experimental given its [known limitations](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md).
- On the Lean path, replay with the pinned stock kernel, record actual
  transitive axioms and enforce the allowlist. The existing scheduler
  [request](vermod/requests/Scheduler.json) allows `propext` and
  `Quot.sound`. Give new claims an explicit policy. Never enable IR
  during checking or supply logical fallback bodies for runtime externs.
- Require the exact reviewed proposition applied to the captured program
  and target. A theorem with the right name, a reference to the function,
  or a theorem about a second implementation is insufficient. Check
  precondition satisfiability with witnesses. Review the definition
  closure when it changes. Cross-prover agreement is differential evidence.

**The initial claim ends at the extracted program.** We trust the
compiler's typed tree, its reader, the correspondence of the formal
semantics to OxCaml, the build recorder, prover dependencies and the
target platform. Native code generation, runtime, GC and hardware remain
outside the proof. Publish these assumptions beside each result. A proof
about two functions cannot label an entire library verified.

### From arithmetic to many domains

Give a worker temporary exclusive permission to write one interval.
The permission is proof data. The implementation still passes two
integers. Frozen inputs can be shared, mutable scratch belongs to a
worker, and the coordinator can read the result only after completion.
Use OxCaml mode and layout information wherever the typed tree supports
it. Every additional claim about aliasing or effects needs evidence.

| Step in [`Parallel.init`](lib/parallel.ml#L83) | Invariant to establish |
| --- | --- |
| Allocate | Slots start unclaimed. No writable alias escapes. |
| Claim | An atomic increment grants each live chunk at most once. Include the final unsuccessful increment of every worker in the overflow bound. |
| Fill | Each slot changes once to a value or a recorded exception. Writes are disjoint. A callback cannot access another worker's mutable state. |
| Complete | Every live chunk has finished before publication. Establish visibility separately for domain joins and for the reused pool's mutex and condition protocol. |
| Gather | Publish in index order. Return the sequential values or raise the exception at the least failing index. |

For the initial parallel theorem assume successful resource acquisition,
a correctly modeled atomic increment and join, terminating callbacks
with deterministic outcomes, and no observable effects beyond their
results. Exclude exception backtraces and allocation identity from the
observation. Parallel evaluation may run callbacks after a lower index
fails. A callback that writes a log would distinguish the two runs.

Start with a fresh set of domains and the sequential fast path. Model
`count ≤ chunks ≤ n` and prove the cursor can reach `chunks + count`
without wrapping on the target, or require a checked alternative. Account
for `n = 0`. Prove safety for every allowed interleaving. State progress
separately under explicit scheduling assumptions. Extend to pooled workers
only after proving the handoff between batches. The locality-aware
`init_near_indexed` has different arithmetic and a different protocol.
It needs a separate proof.

### Keep checking parallel too

The unit of work is a declaration or a mutually dependent group. Freeze
inputs, schedule ready obligations across a single domain budget, keep
scratch state private and emit diagnostics in source order. Avoid nested
pools that multiply worker counts. Initially invalidate the entire
dependent closure. Narrow invalidation only after differential tests
show that fresh and incremental checks agree, including failed lookups,
inlining, changed assumptions and memo hits.

Each build records source and object hashes, tool revisions, imported
interfaces, contracts, target, program, statements, assumptions and
outcomes. Publish atomically after all required checks succeed. Preserve
the last good result under its old identity. Never let a failed edit
inherit it. Warm results help the editor. Release evidence comes from a
clean replay.

## What the public proof says

For valid inputs and successful resource acquisition, let `outcome(i)`
be the value or specified exception produced by the callback on index `i`.
The caller supplies a proof that this outcome depends only on the index
and the frozen input. The parallel library proves the following contract
for each allowed execution that completes.

1. If every outcome is a value, the returned immutable array has length
   `n` and entry `i` is that value. This includes the empty array.
2. Otherwise the call raises the exception of the least failing index.
   No partially filled array is observable.
3. On either exit, all permissions borrowed from the caller have been
   returned. No worker retains access to the output or caller scratch.

These are separate obligations. Getting the answer right once would
miss a worker that keeps writing after the caller has recycled a buffer.
For a stateful client, extend the callback contract with a family of
pairwise disjoint regions and prove a postcondition for each region.
Preserve the pure contract as a special case.

## Build order

Checked boxes record implemented work. Unchecked targets are planned. Each target runs from the repository root, returns
nonzero on an unexpected outcome and retains machine-readable results
under `_build/verified_oxcaml/`. Each checkpoint includes tests, a commit,
a handoff entry and updated status here. Keep the ordinary LeanOx build
independent of AnTT.

### V0 · Capture the real program

- [x] **First commit.** Add `vox/dune`, a small typed-tree
  inspector and `make vox-check`. Depend on the release build of
  `leanox_core` and its actual `Parallel` annotations. Find the two named
  definitions by binding identity. Print the node forms, resolved names,
  source spans and result layouts. Record the compiler revision and
  invocation. Check that the captured bindings belong to the intended
  compilation unit. Produce no proof verdict yet.
- [x] Move the baseline probe into a test linked to `Leanox_core.Parallel`.
  Save the unchanged result and the negative example. Add a fixture with
  a locally rebound `min` and require a precise rejection. Edit a literal,
  rebuild and require the program identity to change. Supply an older
  annotation and require refusal.
- [x] Before expanding the reader, inventory unsupported nodes and measure
  clean capture and one-function rebuild time, bytes read and peak memory.
  If the build cannot pair annotations and objects reliably, fix build
  capture before writing proofs.

V0 passed on 2026-12-18. The native annotations contain only the listed
fragment in these two bindings. The inspector rejects all other forms.
See [the implementation notes](ARCHITECTURE.md#vox) for the
snapshot boundary and measurement definitions.

### V1 · Check one implementation twice

Use the pinned OxCaml switch and Lean toolchain above. Lean alone needs
no container. For AnTT set `RATTLE` to a clone containing the pinned
commit (default `~/src/rattle`). The runner archives the standard library
from that commit. Set `ANTT` and `ANTT_CORE` to absolute paths on x86-64
Linux. They can be in different directories. Both default to binaries
under `$RATTLE/antt/target/release`. Set `ANTT_CONTAINER` only for an
existing Docker container. The runner transfers the library and generated
source through stdin and never runs the Rattle bootstrap.

```sh
export PATH="$HOME/.elan/bin:$PATH"
make vox-check
# On AnTT's Linux host, point to the pinned Lean distribution.
export VOX_LEAN_BIN=/path/to/lean-4.37.0-linux/bin
make vox-check ROUNDS=6 JOBS=8
```

For a new Linux installation, build only missing binaries in the pinned
`antt/` directory with `cargo build --release --locked -p antt-core`
or `cargo build --release --locked -p antt`. The binaries and their
toolchain are trusted. Their hashes are recorded. A source pin by itself
does not verify how an executable was built.

The comparison needs a C compiler, `taskset`, Lean and `leanchecker`
alongside AnTT on x86-64 Linux. If that host's default Lean is the
pinned release, omit `VOX_LEAN_BIN`. A single round is a functional
check. The clock includes frontend startup and independent kernel
replay. It excludes transfer, negative controls and the warmup. See
[Measurements](VOX_BENCHMARKS.md) for the protocol and results. Keep the
generated sources and log beside the report named
`_build/verified_oxcaml/comparison.json`.

- [x] `make vox-check` encodes just the V0 fragment. Decode it independently
  in tests. Compare evaluation with compiled calls over small exhaustive
  domains, boundary values through `Sys.max_array_length`, very large
  grains and first, middle and last valid chunks. Never allocate an array
  proportional to a boundary value.
- [x] `make vox-check` proves the count and interval contracts over that
  encoding on Linux. First check a tiny closed theorem and a deliberate
  type error to distinguish setup failures from rejected proofs. Archive
  both kernels' verdicts and the printed statement closure.
- [x] `make vox-check` proves the same obligations in Lean and connects
  the results to `Leanox.chunks`, `Leanox.bounds`, `covered`, `owner` and
  `disjoint`. Record which assumptions each result requires.
- [x] `make vox-check` runs the mutation suite below and compares proof
  size, manual interventions, clean replay and edit latency. Record the
  choice of prover. Keep AnTT if it materially simplifies client proofs or
  improves measured iteration time without weakening the accepted claim.
  If its reliability or maintenance cost dominates, continue with Lean.
  Remove duplicate experimental infrastructure after the comparison.

| Deliberate change | What the test must observe |
| --- | --- |
| Replace ceiling division with `(n + g - 1) / g` | Failed intermediate bound with a reproducible witness |
| Shorten the last interval by one | Endpoint mismatch, including a single-element tail |
| Delete the zero case | Failure of arithmetic safety or count equality at zero |
| Replace the conclusion with `True`, or exclude the failing input | Contract mismatch before accepting any proof |
| Reuse yesterday's proof after a body, target or import change | Identity mismatch or fresh recheck |
| Add an axiom, hole or an unsupported external | Explicit policy or extraction failure |
| Interrupt a check or exhaust a limit | Inconclusive result and no publication |

A negative run passes only for the intended reason. In particular a
syntax error cannot count as detecting overflow. V1 is complete when a
clean checkout can reproduce the positive and negative evidence without
a hand-maintained transcription of either function.

The [six paired rounds](benchmarks/0.1.0/provers.json) support using
AnTT for library proofs. On eight CPUs a cold check of the extracted
program took similar time in the two systems. A proof body edit took
0.82 seconds in AnTT and 4.25 in Lean at the median. The first AnTT
pass could reuse declarations. Both AnTT kernels still replayed the
entire edit, with no native extensions or axioms. Stock Lean checked
the whole module on every invocation and connected the arithmetic to
the partition proofs. Its axiom audit includes `Classical.choice`.
Keep Lean as the independent arithmetic check and for interoperability.
Vermod retains its own policy.

The mutation tests include compiled counterexamples, checks of the
evidence validator, real unapproved axioms and holes, a killed
subprocess on timeout and a simulated interruption. The release check
uses fresh caches even when only one definition has changed.

### V2 · Verify a parallel library boundary

- [x] `make vox-check` extends the model with arrays, restricted loops,
  private state, permissions and exceptions. Prove a sequential fill and
  gather, including freeze after the last write. Reject a duplicate write,
  an uninitialized slot and an escaping writable alias.
- [x] `make vox-check` adds atomic claims, fork and join. Specify the
  permitted callback footprint and prove the fresh-domain implementation
  satisfies the public contract. Test arbitrary claim orders, repeated
  failures at different indices, zero work, more workers than chunks and
  a worker delayed across completion. Reject early publication and a
  callback that mutates shared state. Schedule exploration complements
  the proof over arbitrary interleavings.
- [x] `make vox-check` checks the completion counter and failure
  propagation in an abstract model. Exercise the production dispatcher
  across repeated batches, including failure and shutdown.
- [x] `make vox-check` verifies the actual dispatch contract, including
  synchronization, failure cleanup, worker reuse and shutdown. Require a
  proof from each custom dispatcher. A function with the right ML type
  could skip every worker. Check that a previous batch cannot write after
  the next starts. Demonstrate that the original pure caller proof still
  checks unchanged.

Run `make vox-check JOBS=8` with the V1 toolchain to reproduce the
current gates on a single capture. It builds and runs the arithmetic
counterexamples, retypes the inspector rejection cases in isolation,
checks evidence handling, replays arithmetic in Lean and runs both AnTT
kernels on the combined arithmetic, initializer, mailbox and pool proofs. The dispatcher probe requires capacity for at
least two domains. The combined gate publishes a single directory
under `_build/verified_oxcaml/evidence/`. Use `make vox-check` to
check that the latest result still matches your sources and the
[reviewed policy](ARCHITECTURE.md#release-evidence).

On 2026-12-18 both AnTT kernels checked the
[model of fresh domains](ARCHITECTURE.md#fresh-domains). Each allowed
trace projects to a slot that starts free, has a unique claimant and is
written by the time every worker has returned. The [publication theorem](vox/proofs/Init.antt)
recovers sequential values or the least failing index. Successful
resource acquisition, atomicity, join visibility and termination are
assumptions. The cursor bound also requires `2*A ≤ M`, checked on the
captured target. The serial branch calls `Iarray.init` directly.

[Worker](vox/reader/worker.ml) recognizes the fixed control flow by resolved
identity in the native annotation. The correspondence between the
recognized operations and the AnTT model is trusted. [Client](vox/reader/client.ml)
checks the identity callback on both the fresh and reusable paths. The
theorem allows any total deterministic callback returning a value or
recorded exception. General callback effect inference remains open.

The linked tests used one and eight requested workers. The independent
explorer visited 3,171 states across 128 configurations. In 45 it
could delay the first write until all other participants retired.
Eight retyped mutations were rejected, including a skipped join,
a leaked worker closure and a callback writing shared state.

The [mailbox proof](vox/proofs/Mailbox.antt) establishes that every
selected worker has reported by the time the count reaches zero, under
the model's posting and locking assumptions. The [dispatcher probe](vox/probe/pool_probe.ml)
tests distinct worker identities, batch membership, exception priority,
recovery and rejection of busy, foreign and closed calls.

The [pool checker](vox/reader/pool.ml) consumed the compiled dispatcher and
adapter on 2026-12-18. The [pool proof](vox/proofs/Pool.antt) connects
the zero count to the number of exits required by the unchanged client
theorem. It also checks that an old task cannot remain pending or
running across reuse or shutdown. This depends on the trusted translation
and [the mutex assumptions](ARCHITECTURE.md#reusable-workers).
Eleven more source mutations failed at the intended operations.
Swapping wait and release in the generated input failed at `pool_code`.
An arbitrary custom dispatcher has no contract by default.

### V3 · Verify a useful application

- [x] `make vox-check` targets [Record_stream.iter](lib/record_stream.ml).
  Start with the string source, a specified record decoder and a sequential
  trace of emitted line numbers, values and errors. Give each block its
  own scratch and output permissions. Prove that the two alternating
  batches never reuse live storage and that draining and worker completion
  precede reuse, including after failure. Model the custom pool's flush
  of the previous batch even when this prevents the coordinator from
  taking part in the next batch. Specify this failure separately from a
  failure inside a callback.
- [x] Specify error priority explicitly. Test an earlier consumer failure
  against a later malformed record both within and across batches. Extend
  [reader_test.ml](test/reader_test.ml) with boundary splits, oversized
  records, a short last batch and the inline single-worker path. If the
  current ordering disagrees with the sequential contract, preserve the
  counterexample and repair the implementation before claiming equivalence.
  List the decoder and I/O assumptions until they have separate proofs.

The [string reader](ARCHITECTURE.md#streaming-reader) passed on
2026-12-18. `make vox-check JOBS=8` now includes its native tests,
14 typed rejections and both AnTT kernels. Swapping flush and publication
in the generated program failed at `reader_code`. The string proof
preserves the list of whole lines through block and batch segmentation.
It covers stateful consumers, disjoint scratch and output, reuse after
all reports and exit without reuse when the coordinator fails.

The earliest error observed by the consumer wins. Invalid JSON is a
record until consumed. Tests at one, two and eight requested workers
covered both orders of failure, including earlier undefined references,
a final inline block and reuse after two batches. They agreed with the
sequential contract. No production code change was needed.

The theorem assumes faithful string search and copies, a total one-line
decoder with no retained mutable storage and the documented pool and
resource assumptions. It excludes channel I/O, decoder implementation,
external consumer side effects and asynchronous cancellation. The
integration tests exercise channels separately.

### V4 · Make it a language people choose

- [x] Package the Dune integration, including a standalone client build.
- [x] Provide [editor diagnostics](vox/README.md#editor) with spans,
  proof goals and replayable counterexamples.
- [x] Prove a second
  application outside LeanOx, a parallel histogram with private mutable
  bins and a checked reduction. Its proof must reuse the library contract
  without depending on scheduler internals.
- [x] Add modular proofs over signatures and functors. Demonstrate two
  implementations of one signature with unchanged client proofs. Support
  more language features in the order real client failures demand.
- [x] Extend `make vox-check` to every new client and negative case.
- [x] Apply the initializer contract to [ordered recall](examples/typesec/).
  Show that inserting hidden rows preserves the answer at every limit.
- [x] Add [`make vox-bench JOBS=8`](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/runtime.py) for paired
  measurements. Require matching object files and executable text.
- [x] Run [`make vox-release JOBS=8`](https://github.com/querygraph/vox/blob/v0.7.2/tools/vox_release.py) to compare
  one and many domains and verify the standalone archive in isolation.
- [x] Publish a [replayable release](https://github.com/querygraph/vox/releases/tag/v0.1.0), benchmark sources, raw samples,
  counterexamples, unsupported constructs and the remaining trusted base.
  Prioritize shrinking the typed-tree translation boundary before claiming
  anything about machine code. An independent OxCaml AnTT kernel is a
  separate project, justified only by measured demand.

### One package, two projects

The Dune package `aurox` installs the `Aurox` library and `vox` the command.
[Install them](vox/README.md), inspect an exact statement with
`vox explain histogram_ok` and check your own file with `vox check FILE.ml`.
`make vox-check` proves 163 AnTT claims about Aurox, the reader and
TypeSec recall, and three Lean scheduler facts.
Vox 0.3.0 checked 111 AnTT claims, 0.2.0 checked 81 and 0.1.0 checked 63.

The [public interface](aurox/parallel.mli) exposes `init`, `chunks`,
`range` and `with_pool`. Only the coordinator may use the abstract
pool, within its lifetime. The tests compare fresh and pooled arrays
with sequential initialization, exercise competing failures and reuse
the pool immediately after a failure. They also reject a forged pool
and two changes to the reviewed interface.

### The first Aurox client

Run `make vox-check JOBS=8` with the AnTT configuration above or
[build Aurox alone](aurox/README.md). The two native implementations
of [Scheduler.S](aurox/scheduler.mli) instantiate the same functor.
The [client theorem](vox/proofs/Histogram.antt) quantifies over the
result of any scheduler meeting [MapRanges](vox/proofs/Ranges.antt).
It checks the bounds of every private increment and every reduction
addition. The [translation and assumptions](ARCHITECTURE.md#aurox-histogram)
explain exactly where this claim ends.

The [traversal proof](vox/proofs/Traversal.antt) connects complete groups
of four and short tails to the sequential scan. The combined check includes
540 histogram comparisons at one, two and eight requested workers,
all 171 subranges of a 17-byte input, four persistent-pool cases
and 33 retyped mutations. It
rejects a duplicate visit, an out-of-range read, a skipped tail,
an escaped writable reference, an aliased result and a swapped
scheduler, among others.

### Decisions in parallel, results in order

Run `make vox-check JOBS=8` for [ordered selection](aurox/ordered.ml).
Each decision returns a value or suppresses a row. The
[proof](vox/proofs/Selection.antt) uses the array contract to gather the
first visible results in order. Inserting suppressed decisions leaves
the answer unchanged if existing decisions keep their values and order.
The 0.2.0 tests included 18,432 prefixes and thirteen changes to the
native program that the inspector had to reject.

The [insertion theorem](ARCHITECTURE.md#ordered-selection) assumes
total decisions. V5 discharges that premise for the
[TypeSec callback](examples/typesec/). V6 also checks the result of
an arbitrary deterministic callback that can fail.
Run `make vox-check JOBS=8` to check the pinned tables and caller.
With a sibling TypeSec clone, `make vox-typesec TYPESEC=../typesec`
also matches the tables against upstream and links the installed package.

## How we decide whether we are winning

**Fastest.** Measure the program, the proof build and the edit loop
separately. The runtime control is the same OxCaml code compiled with
verification disabled. Compare object code and allocations. Verification
should add no runtime operations. If a proof motivates a different
algorithm, compare against the previous fastest version too.

Use scheduler workloads with uniform and skewed costs, the reader on a
fixed export and the histogram on uniform and highly concentrated keys.
Check answers and errors before timing. Compare complete applications
with competitive parallel implementations in other languages on the
same machine, input bytes and resource budget. Include Rattle where it
can express the workload. Report the guarantees each implementation
actually has. Claim a speed lead only for the measured workloads.

Run one, eight and the largest practical domain count. Record actual
parallelism, hardware, revisions, flags and input hashes. Warm up, then
alternate order for at least six paired rounds. Report minimum, median,
paired time and instruction ratios, allocations and peak RSS. Investigate
noise before accepting a regression or a win. Use `tools/ab.sh` in the LeanOx repository
for Lean checker comparisons and its pairing method for new workloads.
For proof builds also report cold replay, no-op rebuild, private-body edit,
interface edit and the number of obligations invalidated.

The first [paired runtime measurements](VOX_BENCHMARKS.md#matched-native-builds-on-the-development-mac)
used one, eight and 36 domains. Five complete object files matched
between the ordinary and annotated builds. The linked instructions
matched as well. C++ finished the histogram sooner at every tested
job count. At eight jobs the full Vox application took 1.89 times as
long on balanced input. This gives us a specific performance target.

With the [four-byte traversal](VOX_BENCHMARKS.md#four-byte-traversal-on-the-mac)
the eight-job application ratios fell to 1.58 on balanced input and
1.67 on repeated bytes. Twelve pairs of old and new library calls
showed 24% and 12% less elapsed time respectively with the same
allocation to three decimal places. The direct comparison matters
because the machine was busy.

With [ordered selection](VOX_BENCHMARKS.md#the-complete-aurox-library-on-the-mac)
in the suite, all six object pairs and the executable instructions
matched. The 18 allocation ratios were 1.000. At 36 jobs even trials
of one executable against itself varied widely. Recompute the
[published statistics](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/verify.py) from the repository root
with `PYTHONPATH=vox python3 -B benchmarks/verify.py`.

The [Linux runs](VOX_BENCHMARKS.md#full-applications-on-linux)
matched the entire executable between ordinary and annotated builds.
On balanced input at eight jobs, the twelve-pair comparison put the
Vox histogram at 2.74 times the elapsed time of C++ and 2.72 times
that of Rattle. Closing this gap remains an engineering goal.

The [0.1.0 editor trial](VOX_BENCHMARKS.md#time-to-a-useful-diagnostic)
timed a real unsaved edit. The median first error took 14 seconds
in an empty workspace. Repeating a known repair took 392 ms.
The [review inventory](VOX_BENCHMARKS.md#what-a-contributor-has-to-review)
counts 1,569 lines of AnTT input for 0.1.0 and 2,711 for 0.3.0,
including models and comments.

### What an independent reviewer can check

**Most beautiful.** Ask a new contributor to read the contract, explain
the guarantee, diagnose the overflow and replace a scheduler without
editing a client proof. Count duplicated definitions, handwritten proof
and annotation lines, explicit assumptions, edits outside the changed
module and time to the first useful error. Keep the examples with every
release. A shorter proof bought by hiding an assumption fails review.

**First release bar.** One command from a clean checkout checks the
implementation, contracts, clients and negative cases. One and many
domains agree on outputs and diagnostics. An independent reviewer can
replay the evidence and name the remaining assumptions. A user ships
ordinary OxCaml objects without a prover in the runtime.

For the current release, [prepare the editor payloads](GUIDE.md#reproduce-a-release).
Run `make vox-release JOBS=8` on a machine with at least two available
domains. Inspect the three evidence identifiers and the archive digest
in `_build/verified_oxcaml/releases/latest.json`. The full runs must
agree on their observations. The archive must reproduce every theorem
in its smaller contract with the same type. Both domain budgets must
produce the same proof sources. The companion proof archive contains
the positive and negative programs. Read the
[supported subset](vox/README.md#supported-programs) before applying
these results to a new client.

For [Vox 0.1.0](https://github.com/querygraph/vox/releases/tag/v0.1.0)
put the two archives, `receipt.json` and `SHA256SUMS` in a directory
of their own. In a checkout of the same release, after configuring the
tools, run the following commands. Here `downloads` names the directory
holding those four files.

```sh
downloads="$HOME/Downloads/vox-0.1.0"
(cd "$downloads" && shasum -a 256 -c SHA256SUMS)
make vox-release JOBS=8 VOX_COMPARE_RELEASE="$downloads"
```

The first check detects a transfer error. The second builds from
source and hashes the downloads without executing them. It checks
the source fingerprint, claim counts, arithmetic counterexamples
and the bytes of both archives. It allows each host to keep its own
evidence IDs and worker counts. The
[Mac and Linux builds](VOX_BENCHMARKS.md#reproducing-the-two-archives)
produced byte-identical archives.

For a small review, pick one guarantee and follow it in both directions.
For example, find `search_hidden` in the proof archive. Name the edit
relation on which the result depends. Find the branch in the OxCaml
collector that leaves the limit unchanged. Then look at the rejected
program that consumes a slot on that branch. A reviewer should be able
to explain the connection and identify which part of it still depends
on trusting the translation.

## V5 · Verified parallel recall

**Vox 0.2.0 milestone.** A search asks for the first two visible
notes in a ranked snapshot. An inaccessible match arrives first, two
workers finish in reverse order, and the same ID can occur twice.
Prove which IDs the client receives. Make the policy decision part of
the checked program. Keep the cost of that decision measurable.

[0.1.0](https://github.com/querygraph/vox/releases/tag/v0.1.0) completed
the 22 items through V4. It proves the gather operation given a sequence
of decisions. The [TypeSec example](examples/typesec/) supplies those
decisions and checks them on examples. The new boundary runs from
the actual finite policy tables and the OxCaml callback through the
parallel array to the caller’s list.

### Build and acceptance tests

- [x] **[Locate the cost](benchmarks/histogram/README.md).** Separate input, worker startup and shutdown,
  scanning, reduction and output for the shipped histogram. Show where
  phases overlap. Compare fresh and reused workers on identical input.
  Keep a native control without instrumentation.
- [x] **[Improve the measured bottleneck](VOX_BENCHMARKS.md#v5-histogram).** Preserve the 256 exact counts,
  all range guards, the reduction proof and both scheduler implementations.
  Check changed operations and their bounds in the model. Compare old
  and new builds in alternating pairs at one, eight and the available
  maximum. Report regressions, allocations and peak memory. Repeat the
  complete application against C++ and Rattle on the same Linux host.
- [x] **[Check finite policy code](ARCHITECTURE.md#typesec-recall).** Recognize the typed constructors,
  matches and calls of the pinned TypeSec decision module and recall
  client. Bind the evidence to the native compilation. Reject changes
  to branches, argument order, labels and result projection. A source
  digest alone cannot establish what the code computes.
- [x] **[Prove recall](examples/typesec/README.md#replay-the-proof).** Check with both AnTT kernels that an ID is
  returned exactly when its scope, validity, expiry, purpose and
  clearance permit it. Account for quarantine and distinguish search
  suppression from direct-lookup redaction. Derive the ordered prefix
  and its preservation under insertion of inaccessible rows for every
  limit. Compose the policy and initializer contracts. Exercise all
  512 cases and compare compiled searches with an independent sequential
  oracle, including empty input, repeats and simultaneous failures
  in the underlying initializer.
- [x] **[Make it replayable](VOX_BENCHMARKS.md#v5-release-replay).** Expose the new claims and assumptions
  through `vox explain`. Include positive and deliberately broken inputs,
  installation, one- and many-domain replay, evidence validation and
  a runnable example. Keep the public V4 tag and samples reproducible.
  Document how to reproduce the V5 measurements and which goals remain.

### What the caller must still establish

Rows and their order come from one immutable snapshot. The policy
operates on supplied facts. The caller must establish their truth,
the integrity of the index, the ranking and the authority of the
clearance. The observation is the returned sequence, including order
and multiplicity. Timing, logs, resource exhaustion and effects of
external services remain outside it. Use synthetic data for replay.

### Replay the milestone

With the [configured tools](vox/README.md#tools), run from the Vox
checkout. The [standalone library](aurox/README.md) does not include
the TypeSec client in its public interface.

```sh
vox explain decision_iff
vox explain recall_hidden
make vox-check JOBS=8
```

Start with the [proof of the captured tables](vox/proofs/Policy.antt).
In [Recall](vox/proofs/Recall.antt), distinguish
the claim for one occurrence from a promise about a returned ID. Two
rows can share an ID. [RecallPrefix](vox/proofs/RecallPrefix.antt)
preserves the order and multiplicity of allowed occurrences. It
does not assume that the two executions use identical schedules.
Try the [broken disclosure rule](examples/typesec/README.md#replay-the-proof).
Read the [paired results](benchmarks/histogram/RESULTS.md) alongside
the [reproduction steps](benchmarks/histogram/README.md#paired-applications).

### Results and remaining work

Both hosts replayed the full project at one and eight jobs. Both
produced the same [package and proof archive](VOX_BENCHMARKS.md#v5-release-replay).
All 27 items through V5 are complete. This is a working verifier for
the named programs. The two largest remaining questions concern the
runtime and the trusted translation.

| Observation | Next experiment |
| --- | --- |
| The eight-job Linux histogram took 1.24 times the C++ time on balanced bytes with a shared pool and 2.57 times with fresh workers. | Compare identical worker lifetimes and investigate private counters and reduction together. |
| At eight jobs, 131,072 candidates cost about 3 MiB extra in the [recall measurement](benchmarks/recall/README.md). | Try publishing one ordered result per range. Check bounds, duplicates, zero and maximum limits and competing failures. |
| The kernels check the generated model. The inspector still connects it to OxCaml. | Narrow that trust boundary with independently checked evidence for the translation of a match and its fields. |

For the next performance change, keep the old binary as a control
until every correctness check and paired trial passes. Count setup,
allocation and peak memory. An early answer in one range cannot
cancel a later callback that could fail.

## V6 · Bounded ranges

Suppose we want the first eight visible notes. A ninth answer in
one range already has eight earlier answers in that same range.
It cannot change the result. A ninth **failure** can. Keep scanning
after filling the local buffer. Report the exception at the least
failing input index, even when the limit is zero.

Use [Vox 0.2.0](https://github.com/querygraph/vox/releases/tag/v0.2.0)
as the reference. Its caller uses an array of all the decisions.
The cost of a parallel slot is three additional words per input.
A range of width `w` needs at most `min limit w` private answers,
plus one publication. A one-row range has no opportunity to share
a slot. Keep the direct initializer for this case. A single job
can scan once, provided the original arguments are valid.

### Acceptance tests

- [x] **Measure before changing the library.** Compare complete
  searches against the tagged implementation with identical inputs
  and worker lifetimes. Include one-row ranges, larger ranges,
  sparse and dense matches and an unrestricted limit. Measure
  allocations, peak memory, elapsed time and available instructions.
- [x] **Prove the reduction.** Show that limiting each range preserves
  every global prefix up to the requested limit. Account for unused
  slots, partial final ranges, order and multiplicity. Include
  failures within and between ranges in the result type.
- [x] **Connect the loops to the proof.** Check the native bindings,
  array accesses, callback, bounds and pool forwarding. Derive the
  result from the existing range and initializer contracts for
  inline, fresh and pooled calls. Carry it through TypeSec recall.
- [x] **Break it on purpose.** Test zero and maximum budgets, empty
  arrays, duplicates, delayed failures after the limit and recovery
  of the same pool. Reject wrong loop bounds, lost failures, changed
  budgets and a swapped range order in the verifier.
- [x] **Replay and compare.** Recheck the package and full project on
  macOS and Linux at one and many jobs. Keep the 0.2.0 measurements
  reproducible. Publish the paired results with the source revisions
  and document any configurations that regress.

### Reproduce the search

Use a checkout with the history of the [0.2.0 tag](https://github.com/querygraph/vox/releases/tag/v0.2.0).
Run the two benchmarks separately on an otherwise idle machine.

```sh
make vox-check JOBS=8
make vox-check JOBS=8
vox explain selection_result
vox explain range_hidden
make vox-bench-ranges JOBS=8 ROUNDS=12 VOX_RUNS=16
make vox-bench-recall JOBS=8 ROUNDS=12 VOX_RUNS=16
```

The [native loop](aurox/ordered.ml) takes the destination and its
write operation separately. This avoids a small allocation in every
range. On one domain the visitor builds the result list directly.
Otherwise a single-row grain uses the initializer and larger grains
use bounded private arrays. The caller still supplies a positive
job count and grain. `Aurox.Parallel.capacity` reports the upper
bound imposed by the machine and its configuration.

The [ordered selection check](ARCHITECTURE.md#ordered-selection)
replays 55 claims. The [TypeSec check](examples/typesec/) replays
72 including those 55. `selection_result` derives the sequential
observation for any of the three paths. `range_hidden` lets two
searches make different choices. The typed inspector checks the
visitor, both destinations and all collector steps. It rejects
41 edits to the implementation. Native tests cover 18,432 prefixes
and 90 combinations of pool, job count, grain and limit with
competing errors and a subsequent successful call.

The new proofs rely on the same translation and scheduling
assumptions. The caller still supplies stable input and terminating
callbacks. Memory exhaustion and observable callback side effects
lie outside this contract.

### Results of the comparison

The [V6 implementation](https://github.com/querygraph/vox/tree/cfbcef499f2a88eca7baad7575591bea4a7eff04)
passed the full one-job and eight-job checks on macOS and Linux.
The standalone library replayed 68 claims. The source and proof
archives from the two hosts each matched byte for byte.
All 32 acceptance items through V6 passed.

At eight jobs and a grain of 512, asking for eight IDs from a
sparse ranking used about 65 KiB per search, down from 4,134 KiB.
At a grain of one, the same search was slightly slower on both
hosts. Dense results sometimes increased peak memory. See the
[measurements and limitations](VOX_BENCHMARKS.md#v6-ordered-search).

## V7 · A policy decision as data

What if the caller passes `allowed` in place of `valid`? The type
checker sees two Booleans. Swapping two positive tests can even
preserve the set of visible IDs. It can still change the first
reason for refusing a row. Vox shows the difference at the
field in question and carries that same input into the proof.

V5 reads the answers from all 52 typed policy cases. The inspector
knows the expected client projections and branch shapes. In V5, AnTT
sees the order of calls, then reasons about a handwritten client.
In V7, AnTT interprets the actual operands and patterns of
`Recall.decide`. The native implementation and policy file stayed
the same.

### Acceptance tests

- [x] Resolve the row and clearance binders by identity. Extract the
  five verdict operands, two label arguments, reporting mode, constructor
  patterns and returned option from the native annotation. Preserve
  source positions. Pass only closed, typed data to AnTT.
- [x] Prove the actual argument and branch behavior. Include the
  reason returned by the policy and the distinction between a
  suppressed and a redacted match, even when neither yields an ID.
  Derive the ordered and hidden-insertion theorems from the interpreted
  decision on all execution paths.
- [x] Accept a safe change to the pattern alternatives. Check the
  edited native client, replay its own model and compare it with the
  same independent predicate. Keep wrong bindings, guards, missing
  branches and unsupported computations outside the accepted fragment.
- [x] Feed a well-typed wrong projection and a wrong reporting mode
  to the kernels. Require rejection for the intended claim. Show
  a concrete row and its expected and observed decisions in the
  editor, including a case that preserves the visible IDs.
- [x] Repeat the full and standalone checks on macOS and Linux.
  Measure the cost of the extra proof and explain exactly which
  parts of the translator, compiler and runtime remain trusted.

### A first proof outside the checkout

- [x] Start from an empty directory. Use the installed command to
  check a [two-input decision](examples/first/decision.ml), an
  independent rule and a user law. Link the exact native object that
  produced the checked annotation. Run without calling Lean. Reject
  a swapped input, wrong answer and false law in `make vox-first`.
- [x] Share a specification with Vermod. Check its three Rattle
  contracts and the equivalent law over the typed OxCaml policy in
  AnTT. Exercise both languages on all 52 rows. Change a Rattle
  result and a search argument independently and reject both.
- [x] Use the pair in the TypeSec memory example. Compare a direct
  redacted lookup with a content search that suppresses the same
  record. Check both paths against the released library and publish
  all three manuals.

### Where the two pairs meet

[Vermod’s memory request](https://github.com/querygraph/vermod/tree/9484a5e5cf72d64d06bd55fc7036d9dcd5ccc104/antt/memory)
shares three polymorphic AnTT definitions between Rattle and Vox.
Rattle proves the total functions and a second program that calls
them on all 52 rows. Every mismatch in that program returns its
one-based position. The contract requires zero. Changing row 49
from suppression to redaction breaks the proof of `main`.

Vox checks the same 52 matches in the typed OxCaml module, the
arguments and branches in the search client, and the ordered
result. An additional law connects all three matches to the shared
definitions. TypeSec’s `--pair both` also runs the original slean
and LeanOx pair. Both routes must reproduce the **same bytes** of
the checked-in Rust and OxCaml policies.

The application uses `Typesec_vox.create_vault` to select IDs in a
real authorized query. The vault checks each occurrence against the
same records before disclosing content. A missing candidate cannot
be recovered by a proof about the remaining ranking. The store,
authority, clock, metadata conversion and audit stay outside this
theorem. The [worked example](GUIDE.md#from-a-typesec-agent-to-a-vox-proof)
tests the boundary with public and internal readers.

On both macOS and Linux, the [released agent](https://github.com/querygraph/typesec/tree/v1.1.0/oxcaml/examples/vox_memory)
returned only a stub for a public lookup of A by ID. A public
search for “espresso” returned B, with no stub and no lost place.
The internal search returned A. Sequential, inline, fresh-worker
and pooled runs agreed on the complete replies. The application
ran without a prover. The [Vox Guide](https://firstpair.org/read/vox/#run-the-two-agents),
[Verified Modules](https://firstpair.org/read/vermod/#one-rule-in-two-programs)
and [TypeSec](https://firstpair.org/read/typesec/#does-a-hidden-match-take-a-place)
follow this example from the two agents to the shared proof.

### What the two-host check established

Both macOS and Linux reproduced the 0.3.0 source and proof archives
byte for byte. At one and eight jobs, both kernels checked all 111
AnTT claims without axioms. The 68 library claims form a subset.
The three scheduler claims in Lean remain an independent comparison.
The nine new AnTT claims add 185 lines to the proof sources. See
the [timings, control experiment and receipts](VOX_BENCHMARKS.md#v7-proof-cost).

The inspector still has to read the right function and resolve
the compiler's bindings correctly. The kernels check what the
inspector reports. They do not inspect machine instructions. The
compiler must preserve the meaning of the source, and the runtime
must implement the synchronization, exception and allocation
behavior assumed in the [scheduler contract](ARCHITECTURE.md#vox).

## V8 · Verified first matches

**How much of a ranking must the reader inspect?** Ask for two public
notes in the order A, B, C, B, D. Only B and D are public. The answer
is B twice. The fourth decision fills the quota. The last row cannot
affect the result if every decision is pure and total. By contrast,
a late exception in the existing eager API can still change what its
caller observes.

Use the 0.4.0 checkout for this milestone. The 0.3.0 package
is the baseline. No change to the default vault or existing
exception contract is needed.

- [x] **Prove the stopping rule.** Capture
  [`Aurox.First.select`](aurox/first.ml) from the same native build as
  its tests. Return exactly the first requested hits, preserving order
  and duplicates. Prove the visit count is minimal when enough hits
  exist and equals the input length otherwise. Check a zero budget, a
  negative limit, hidden prefixes, a long input and an untouched tail.
  Keep the late-error test of the eager API. Require changed operands
  to fail at their own claims.
- [x] **Use the real decision.** Apply the rule to the captured
  TypeSec policy and prove that suppressing a hidden note preserves
  the answer. Keep authority, filtering, expiry and the release of
  content explicit. Compare complete replies to an independent reader.
- [x] **Publish one immutable revision.** Identify the instant each
  read and update takes effect. Prove that a reader holding a view
  cannot mix versions. Exercise stale writers, replacement, removal,
  ties, aborted updates and retained views.
- [x] **Run independent searches together.** Give a batch one
  revision and a result in request order on one domain, fresh workers
  and a reusable pool. Workers see only the facts needed for pure
  decisions. Keep authority, payload release and audit on the caller.
- [x] **Measure the whole operation.** Compare with the released
  path and the improved direct reader, including cold misses, updates
  and contention. Measure one, two, four and eight domains, allocation,
  memory, CPU, tail latency and the effect on writers. Require a
  measured win before changing any default.

### The value and the cost

[`firstWalk`](vox/proofs/First.antt) returns the list and a logical
count of decisions. One recursive step covers both observations. The
native implementation keeps no extra counter. In the proof,
`direct_prefix` equates the first component with filtering the full
input and taking the prefix. `direct_visits` identifies the second
component with the stopping index. `visit_enough` and `visit_minimal`
show that index is sufficient and no longer than any sufficient
prefix. `visit_short` covers the case in which no prefix suffices.

The caller owes the stability of the input and the totality, purity
and determinism of the decision. OxCaml's ordinary function type
alone cannot establish those properties. The reader checks only
the supported traversal. Its five operands govern the two exits,
the miss, the hit and the retained value. Change a single operand
in memory and ask Vox for a counterexample.

```sh
vox explain Aurox.First.select
vox diagnose aurox/first.ml --example first-miss
```

The diagnostic points to the subtraction. With limit one and decisions
`[None; Some 1]`, it reports an empty result where `[1]` is required.
A successful `vox check` also compiles the edit, generates its AnTT
equation and requires rejection of `first_miss`. The same check runs
for the four other operands. Regular clients call the native library
without loading either prover.

### Connecting the policy

The [ranked reader](examples/typesec/ranked.ml) uses the same
`Recall.decide` as V7. The caller projects the current row into
either a query miss or the facts that matter for this request.
AnTT checks that the extracted action calls `reveal` exactly when
a visited row matches and the independent predicate permits it.
The decision uses the row label, the caller's clearance and all
five visibility facts. A missed pattern has its own meaning in
the proof, so it cannot masquerade as a deliberate refusal.

With [TypeSec 1.1.0](examples/typesec/README.md#check-the-public-typesec-vault),
the projection uses `Visibility.facts` and the requested result
is an ID. The vault authorizes first and rechecks every proposed
occurrence before returning its content. The store still supplies
all ranked matches. A successful `make vox-vault` compares the
complete replies, calls and audits using the verified native
objects. This checks the boundary by experiment. The proof begins
with a truthful projection, an authorized clearance and a fixed
ranking.

### Which version did the reader see?

A reader acquires a view of A, B, C. The next writer deletes B and
another writer restores B. A search on the original view still sees
A, B, C. A writer using that same view must fail, even though the
current list is equal to the first one.

[`Snapshot.acquire`](aurox/snapshot.mli) fixes the revision at a
single atomic load. `Snapshot.publish` compares that view with the
current cell and installs a fresh cell on success, in one atomic
operation. Keep every object reachable from a published value
immutable. Use a fresh view to retry a pure edit. A retry must never
repeat an audit, a payment or any other externally visible action.

The [proof](vox/proofs/Snapshot.antt) assumes that atomic loads and
conditional writes take effect at a single instant, that published
initialization is visible and that a live cell keeps its identity.
It shows that after any finite series of attempts, a retained view
still yields its original value and the same first matches. Successful
updates invalidate old writer tokens permanently. The native program
uses no version counter. Eight competing writers exercise these laws
on a machine with eight available domains.

```sh
vox explain Snapshot.publish
vox explain snapshot_select
make vox-check JOBS=8
```

The [optional TypeSec store](examples/typesec/vault/ranked_store.ml)
publishes an ID map and a time ranking in one value. Its tests cover
replacement, removal, equal timestamps, a partially applied batch
and a write between query and payload release. Map ordering, matching,
the clock and the authorized use of the result stay outside the proof.

### One view, several questions

Consider the ranking 1, 4, 3, 4, 6. One caller wants the first two
even entries. The other wants the first odd entry. Give the two
requests the same view, even if a writer changes the ranking while
the searches run. `First.batch` returns `[4; 4]` followed by `[1]`.
The slower request can finish last without moving its answer.

```ocaml
let ask view =
  let even x = if x mod 2 = 0 then Some x else None in
  let odd x = if x mod 2 = 1 then Some x else None in
  Aurox.First.batch ~jobs:2 ~grain:1 view [: (2, even); (1, odd) :]
```

The [batch proof](vox/proofs/Batch.antt) starts from the acquired
revision. It relates each request to filtering that entire original
list and then taking the requested prefix. The proof works for
every intervening publication history. The scheduler's slot law
places the answers in request order for inline execution, fresh
domains and a reusable pool. All requests must meet the total
decision contract. The grain counts queries.

```sh
vox explain First.batch
vox explain batch_pooled
make vox-check JOBS=8
```

The [vault example](examples/typesec/vault/batch_vault.ml) groups
requests for the same text or entity at one validity time. Each
caller still needs a live capability and a current policy decision.
A trusted coordinator supplies each clearance. TypeSec checks every
candidate ID again before returning content. The tests compare the
full replies with individual reads on a fixed ranking and check the
order of audits. The change in observable behavior is intentional.
All authorized members see one physical read or the same store error.
Each member keeps its own retention time.

### Can two readers use the same clock?

The first reader asks for one public record just before A expires.
The second asks for one just after it expires. Both see the same
list A, B. If both use the first reader's expiry check, the second
reader incorrectly gets A. The correct answers are A and B.

[`Queries.search`](examples/typesec/queries.ml) accepts an immutable
view of projected facts. Share a row only when its facts agree for
all readers. Otherwise provide one entry per authorized request.
The [proof](vox/proofs/Queries.antt) follows both the index into
that array and the clearance passed into `Recall.decide`. It uses
the compiled policy and the three scheduler laws to show that each
slot contains its own permitted prefix.

```sh
vox explain Queries.search
make vox-check JOBS=8
sed 's/Iarray.get rows i/Iarray.get rows 0/' examples/typesec/queries.ml |
  vox diagnose examples/typesec/queries.ml --stdin
```

Expect `V109` at the substituted zero and exit status 1. The check
proves which facts were used. The calling vault must establish that
those facts are truthful, that each timed array covers the group and
that each reader may use the supplied clearance.

### Keep the default, measure the mix

[All 3,168 timed trials and 198 allocation profiles](benchmarks/first/RESULTS.md)
passed on macOS and an eight-vCPU Linux VM. Compare the whole
authorized read. On sparse data the ranked reader cuts the median
from 6.07 to 1.38 ms and from 7.52 to 1.80 ms respectively. The
cost shows up on updates. Writing the old row repeatedly took
7.5 to 7.8 times as long with persistent maps.

For equal clearances, descending limits and no deadlines a serial
reader can reuse the previous prefix. A group with expired records
cannot rely on that shortcut. The coordinator can often establish
agreement once and reuse a projection. Compare [individual calls
and complete groups](benchmarks/first/README.md) before choosing a
store, a selector and a number of domains. Keep both new paths
optional.

## V9 · A module of your own

**Can someone verify a program we have never seen?** The first
`decision.ml` project accepts four rows and knows the name `keep`.
An engineer adding a new packet format or a scientist transforming
a tree should be able to start with an empty directory and a stock
OxCaml compiler. Their repository owns the data, functions, theorems
and proofs. No example name, expected answer or proof about that
program belongs in Vox.

Keep ordinary `.ml` and `.mli` as the language of the program.
Start with an implementation and its inferred interface. Let
the author name a property in OxCaml and ask for automatic checking.
When a proof needs induction, dependent types or auxiliary lemmas,
let them add a same-stem `.antt` file. The source of truth for the
implementation is the typed native compilation in either case.
A custom extension is unnecessary for these workflows.

| You write | Vox supplies | AnTT checks |
| --- | --- | --- |
| A pure implementation in `.ml` | Types, equations, binding resolution and source locations | Well-typed definitions and termination when replayed |
| A Boolean function with `[@@vox.check]` | A universal theorem about the result and a proof attempt for every combination of arguments | Every case reduces to true |
| A statement and proof in `.antt` | A module containing the extracted functions the proof can import | The author's exact theorem and its dependencies |

In V9 automatic cases cover Booleans and closed enumeration
inputs. [V15](#v15--properties-over-data) also keeps arbitrary
fields in constructor cases. Vox checks a total case budget
before constructing each set of clauses. A budget failure is inconclusive. The general proof
path can talk about an unbounded family of finite values.
Keep effects at a boundary. First use an ordinary pure function
inside an existing parallel program. Later check the caller too.

```sh
vox model shapes.ml
vox prove shapes.ml --out checked -j 4
```

- [x] **Read definitions by identity.** Take the complete typed
  implementation of a fresh native build. Admit user-defined
  algebraic data, Boolean decisions, products, lists, bindings,
  exhaustive matches and calls to earlier definitions. Keep scopes,
  source locations and resolved primitives. Reject unsupported code
  at the source, including shadowed operators and effects.
- [x] **Check unbounded input.** Derive equations for structural
  recursion. Let the author prove a property by induction over every
  finite input. Demonstrate that changing a recursive call can
  preserve the types and still break that exact proof.
- [x] **Give the law to the caller.** Print just the generated
  model for review. Check the separate handwritten contract with
  both AnTT kernels. Show the elaborated statement and which
  compiled definition it mentions. Reject a disconnected claim,
  an assumption, missing proof or changed input. Publish linkable
  objects only after successful replay.
- [x] **Teach two unrelated programs.** Start from a blank directory,
  take one program through its first failed proof and repair, and
  check a second project with no changes to the driver. Include a
  parallel native client. Show exactly what the application, library
  and human each promise.
- [x] **Leave the checkout.** Exercise both projects using the
  standalone package on macOS and Linux. Run without Lean on the
  application path. Keep the released decision and TypeSec projects
  working. Measure the cost of checking and the native program.

### What the two programs establish

The [Guide](GUIDE.md#a-module-of-your-own) starts with
a signal controller and proves that it cycles and that a hold blocks
a transition. Two properties cover nine cases automatically.
An additional AnTT law handles arbitrary remaining commands.
A second program defines its own polymorphic tree. Two handwritten
proofs establish involution of mirroring and a relation between
the two extreme leaves. Both projects use the [same command](vox/command/vox.ml).

```sh
make vox-programs JOBS=4
make vox-first JOBS=4
```

The installed package on each host checked those five distinct
laws with both kernels, without axioms or Lean, rejected 14
negative programs and caught 12 changes to saved inputs and
evidence. The [tree object](benchmarks/programs/) matched the direct
native build byte for byte. On Mac, the median for mirroring and
checking 1,024 small trees dropped from 3.12 ms serially to 0.61 ms
on eight domains. On the Linux guest it dropped from 3.81 ms to
1.45 ms on four domains. The costs in CPU and memory are real.
These runs use finite data, enough stack and memory, and a separately
tested parallel caller. The trust boundary includes the compiler
and the [typed translation](ARCHITECTURE.md#authored-oxcaml-modules).

The next unit of progress is a boundary between files. A client
should be able to depend on one operation and its law, without
relying on the provider's private declarations.

### How this grows into a language

Use the same typed representation for a small sole author and a
library that downstream projects import. Extend the language by a
construct, with its type rule, evaluation, proof obligation and a
program that requires it. Keep the existing scheduler and TypeSec
checks as regression clients. A new application must not require
a new inspector.

1. Add signature contracts, checked calls across compilation units
   and a build rule that detects a changed implementation, interface,
   theorem or toolchain. Demand the smallest possible interface from
   a dependency. Prove a client against that interface, then swap
   implementations while keeping the client proof unchanged.
2. Model machine integers and array access from the captured target.
   Prove bounds before each operation and distinguish checked from
   intentionally modular arithmetic. Start with a range that reaches
   `max_int` and a failed check whose input can be run natively.
3. Carry purity, ownership, locality, footprint and failure conditions
   through higher-order calls. Connect an author's function to a
   parallel combinator, prove its result and error order for every
   allowed schedule and check aliasing and cancellation at the caller.
4. Make project verification incremental. In the editor, report an
   unsupported operation, open goal and stale dependency separately.
   Compare clean and incremental replays on real projects. Measure
   cold and steady native performance on many domains.

A proof of a mathematical function needs a precise statement of what
it assumes about finite input values, compiler behavior and resources.
A proof of the entire program also needs the boundary through which it
reads and publishes those values. Preserve that distinction at each
step.

## V10 · Module interfaces

**Can the next team change an implementation without repairing the
client's proof?** Give the caller the same boundary that OxCaml does.
Keep definitions in `.ml` and put the public operations in `.mli`.
Allow a signature to request a finite proof or to require a named
law in a companion `.antt`. A statement about a provider is useful
to a separate caller only when we can say exactly which statement
the caller used and check that this provider proves it.

- [x] **Read an explicit interface.** Compile the adjacent `.mli`
  first. Check its typed signature, imported interfaces and identity
  against the native build of the `.ml`. Keep inferred signatures
  working. Refuse an unaccounted attribute, a mismatched signature
  or a missing requested proof. Keep private helpers private.
- [x] **Link two checked units.** Resolve an ordinary qualified call
  to an operation in a checked signature by compiler identity.
  Bind the exact imported interface and the native objects used
  by the caller. Reject an unrelated object with the same basename.
- [x] **Use a law without seeing a body.** Prove a client theorem
  parametrically over its required operations and laws. Instantiate
  it with two implementations of one interface. Preserve the
  client source and proof byte for byte. Break one implementation
  without breaking its type and see the provider proof fail.
- [x] **Rebuild the right program.** Include a reproducible build
  rule. Edit the signature, implementation, proof and tool inputs
  separately. Catch a stale result before linking. Never let an
  unsupported construct or failed proof publish a successful result.
- [x] **Teach and measure the boundary.** Start in a blank directory,
  build both versions, run the checked client on several domains
  and measure proof cost separately from native execution. Keep
  the old clients and the two V9 tutorials passing on macOS and
  Linux with the standalone command and both AnTT kernels.

### V10 results

[Write the circuit from scratch](GUIDE.md#a-proof-that-survives-a-change-of-library)
or run the [installed suite](examples/circuit/) with
`make vox-circuit JOBS=4`. Use `vox build circuit.ml --using polarity.ml`
to get the path to the checked pair. The AnTT kernels check the
adapter's law, the parametric theorem and its application. The
standalone command needs no Lean. The client runs 8,190 cases on
one, two, four and eight domains with each implementation.

[Ten build rounds and twelve execution rounds](benchmarks/programs/INTERFACES.md)
on each host separate checking from using the checked code. On
the Mac the first build took a median 9.44 s and a repeat 0.96 s.
The Linux guest took 9.84 s and 1.25 s. A change to either module
still needs a full proof. Both pairs of checked native objects
matched independent builds byte for byte. The best batch medians
used eight domains on the Mac and four in the VM. The parallel
versions consumed more CPU and memory.

## V11 · Integers and array bounds

**Can I ask for a useful proof just by compiling my own module?**
Take an index from an untrusted caller. Increment it only when
there is room. Read the next element of an immutable array only
when that element exists. A later subtraction can conceal overflow
and a discarded result can conceal a failing access. Require an
obligation for every operation the program evaluates.

- [x] **Read the machine operations.** From the same native typed
  tree resolve integer literals, target limits, comparisons,
  guarded successors and predecessors, local bindings and immutable
  reads. Reject unsupported calls, misplaced markers and shadowed
  primitives. Capture the target integer width and array limit.
- [x] **Prove the executed path.** Generate a safety theorem per
  operation-bearing function, including helpers, without asking
  the programmer to write a proof. Discharge it with AnTT terms.
  Treat short-circuit operators as control flow. Distinguish
  explicit modular arithmetic from the default checked contract.
  Check both kernels and fail on a bad intermediate even if it
  cannot affect the answer.
- [x] **Check a real lookup.** Prove both bounds on the actual
  immutable array, accept a guarded next element, and reject an
  off-by-one and a check on the wrong array. Write one stronger
  postcondition in AnTT and one in OxCaml. Require the user's
  laws in addition to the generated safety obligations.
- [x] **Explain a failure at the source.** Give the operation,
  violated obligation and concrete inputs when a witness is
  available. Confirm overflow and the failing access in a native
  executable. Keep an unsupported expression, an open goal and a
  witnessed failure distinct. Reject edits to code, annotations,
  evidence and the target record.
- [x] **Teach and measure.** Start with a blank file. Compare
  the checked program with a direct native build, including
  edge values, empty inputs and parallel calls. Test the installed
  package on macOS and Linux. Regress the earlier proof paths and
  measure checking separately from execution.

Begin with signed unit steps and guarded reads. Admit further
arithmetic only with an explicit meaning and proof rule. The
operation model and its translation from the typed tree are
reviewable parts of the trust boundary. Kernel checking covers
the generated propositions. Keep those propositions visible.

### V11 results

Start at [a two-line program](GUIDE.md#getting-started-from-a-blank-directory)
or run `make vox-bounds JOBS=4`. On each host the installed
package proved the cursor’s seven obligations and a stronger
handwritten law. It checked nested array reads, replayed eight
witnesses in native code and let the author finish an open
goal by hand. The checked and direct builds agreed in 65,536
cases on one, two, four and eight domains.

[340 measurements](benchmarks/programs/BOUNDS.md) separate
proof cost from native execution. A fresh proof took a median
6.05 s on Mac and 6.58 s in the Linux VM. A repeat build with
four workers took 1.01 s and 1.52 s. The native cursor objects
matched direct compilation byte for byte. Publishing a Boolean
per position lost time when workers ran in parallel. Combining
256 answers per result gave a paired speedup of 5.78× on eight
domains on Mac and 2.80× on four in Linux compared with the
same grouping in a direct loop. The parallel client in this
experiment is tested separately from the proved cursor.

## V12 · Parallel callbacks

**What if my own function calls the scheduler?** Move the
parallel call into an ordinary `.ml` file. Give a worker a
position in an immutable input. Check its arithmetic, the values
it can read and what it can return or raise. Require the proof
to cover every position that might run, even after another
worker encounters an error.

- [x] **Find the operation.** Compile the caller with the actual
  Aurox implementation and signature. Resolve
  `Aurox.Parallel.init` by path, declaration identity and imported
  interface. Bind those native objects, the length, jobs, grain,
  callback and captures to the evidence. Reject a lookalike.
- [x] **Prove the callback.** Supply the position bounds, infer
  the reads and prove each executed step in the captured code.
  Support pure helpers and aliases of immutable inputs. Check a
  Boolean postcondition for every element. Permit an exact
  handwritten proof when automatic search stops.
- [x] **Prove publication order.** Derive a unique outcome for
  each in-range position. Show that every admitted schedule
  returns the sequential array or the same first failure.
  Keep the reviewed scheduler statements fixed. Require both
  AnTT kernels and report the assumptions.
- [x] **Enforce the boundary.** Refuse mutation, hidden effects,
  unchecked sharing, unsupported pools and cancellation. Show
  the position of a failing callback and reproduce the witness
  in native code. Change the worker, interface, runtime object,
  proof and evidence separately. A stale result must fail.
- [x] **Teach and measure a parallel program.** Start with one
  file and compare checked and unverified builds. Include empty
  inputs, aliased reads and two failures in different chunks.
  Measure proof cost and execution at one, two, four and eight
  domains. Check the installed package on macOS and Linux.

Start with inline execution and fresh workers that finish normally.
Make the boundary for cancellation explicit. A scheduler proof
about completed work says nothing about asynchronous termination.
Widen the language only with a separate rule for each new effect.

[The Guide](GUIDE.md#put-the-parallel-call-in-your-module) walks
through both [clients](examples/parallel/). A plain implementation
gives six automatic safety proofs. Its signature asks for a Boolean
postcondition and a seventh application claim by hand. See the
[340 measurements](benchmarks/programs/CALLBACKS.md) for fresh and
repeated builds and the cost of starting workers on each batch.

## V13 · Signed arithmetic

**Can I verify a window into an array?** A reader wants to
fetch element `i` of the `length` elements starting at `start`.
The machine must safely evaluate both the check for a valid
window and the expression `start + i`. Prove that all operations
fit, including intermediate results a later expression cancels.

- [x] **Capture both operands.** Support signed literals and
  ordinary addition and subtraction, including nested expressions
  and local calls. Preserve the target width, the compiler's
  meaning for each literal and the exact operation selected by
  `[@vox.wrap]`. Refuse a shadowed operator.
- [x] **Check the arithmetic.** Prove range obligations by
  combining input bounds and path conditions. Have both AnTT
  kernels check the combinations and the cancellations. Expose
  the target facts each theorem needs. Keep the exact goal
  available to a human when proof search stops.
- [x] **Find the first unsafe expression.** Produce a runnable
  counterexample for an overflowing guard, an out-of-range
  window and an incorrect claim about wrapping. Require an
  independent replay to distinguish a real failure from a gap
  in proof search. Test the same cases in the editor.
- [x] **Use the same operations in workers.** Check a window
  and an operation that saturates at both signed limits. Compare
  guarded, saturating and intentionally wrapping code with a
  wider reference. Include empty arrays, aliasing and both
  operand orders.
- [x] **Teach and measure.** Build from blank files with the
  installed command on macOS and Linux. Exercise both proof
  styles. Check the compiled objects against ordinary OxCaml,
  then measure proof and native costs on both hosts. Keep the
  previous programs as regression clients.

### V13 results

Start with a [guard that overflows](examples/arithmetic/guard.ml)
on an empty array. Check the [corrected window](examples/arithmetic/window.ml)
and a [parallel adjustment](examples/arithmetic/adjust.ml).
Both AnTT kernels checked the generated linear arithmetic,
including the carries in large constants. The [hand proof](examples/arithmetic/share.antt)
fills an integer gap in rational search without adding a
premise. The [Guide](GUIDE.md#how-far-does-a-window-reach)
walks through all three.

The installed commands passed 23 claims, six native
counterexamples and 32 changes to the source, target or
evidence on both hosts. Independent builds produced identical
linkable objects. A wider reference agreed on 65,536 pairs,
12,096 windows and 42 batches at each of four domain capacities.
[340 measurements](benchmarks/programs/ARITHMETIC.md) put a
fresh proof of the adjustment at a median of 8.86 seconds on
the Mac and 8.57 seconds in its Linux guest. Prefer one domain
for these small callbacks and inputs.

## V14 · Project builds

**Which proofs survive an edit?** Build an ordinary application
with several checked modules. Edit a function, its signature,
a provider shared by two clients or a handwritten proof. Report
what changed, recheck the affected calls and reuse the rest.

- [x] **Select the program.** Let `vox build .` read a short
  list of modules and provider relationships from `vox.project.json`.
  Keep a single source of truth for `.ml`, `.mli` and `.antt`
  discovery, native compilation, imported identities and proof
  replay. Reject ambiguous units and invalid dependencies.
- [x] **Reuse a checked result.** Share the local store with a
  single-file build. Split the requested jobs among independent
  checks. Compare unchanged, edited and clean builds. An edit
  to a provider must invalidate every dependent pair. The
  statement of an unrelated module must stay unchanged.
- [x] **Link once.** Give an ordinary native client one directory
  to link. Require identical objects for repeated providers and
  runtime units. Verify the project offline, including every
  original proof and each link object. A failing build must
  leave the last successful selection alone.
- [x] **Explain an edit.** Distinguish an unsupported operation,
  a concrete failure, a remaining goal and a stale proof. Use
  unsaved provider buffers when checking clients in the editor.
  Never award a proof on the strength of an editor diagnostic.
- [x] **Teach and measure.** Exercise an installed command on
  macOS and Linux from an empty directory. Run the native
  client with one, two, four and eight available domains.
  Measure a clean build, an unchanged build and edits with
  different numbers of affected modules. Check identical proof
  statements and native answers after a clean rebuild.

[The greenhouse station](examples/station/) links a shared
provider once. One edit to the lamp invalidates one proof.
An edit to the wire's companion invalidates two. A failed
build preserves the most recent verified selection.
[Measure all four job counts](benchmarks/programs/PROJECTS.md).
On the Mac a clean eight-job build took a median 12.17 s and
an unchanged build took 1.05 s. In the Linux VM those times
were 13.90 s and 1.77 s.

## V15 · Properties over data

**Can an author complete the very property that Vox tried?**
Use the same `[@@vox.check]` and `proof_f : Code.Goal_f` for
properties over data as for signed arithmetic. Preserve a
stronger `law_f` alongside that exact goal.

- [x] **Give the author a goal.** From a Boolean function in an
  implementation or signature, print the universal property,
  including arbitrary types and values. Make the exact template
  available before proof search and beyond its case limit.
- [x] **Use constructor cases.** Generate cases for variants,
  tuples, options and lists, leaving arbitrary fields and tails
  symbolic. Require a kernel proof of each case. Distinguish
  failed coverage, an unsupported operation and a false property.
- [x] **Finish by induction.** Check a proof for lists of any
  length, including the empty list. Require the exact goal in
  the kernel report. A changed program, extra premise or assumed
  theorem must fail even if the native program compiles.
- [x] **Work in the editor and a project.** Distinguish a pending
  proof from kernel acceptance, locate holes in the companion,
  and invalidate the affected module if its proof changes.
- [x] **Teach and measure.** Build and link the programs with
  an installed package on macOS and Linux. Compare direct and
  checked objects and measure the costs of the generated cases
  and the inductive proof.

[The readings example](examples/data/) demonstrates seven
generated cases and two proofs by induction. The installed
package on both hosts reproduced a failing input and rejected
the weaker proof after we required order preservation.
[The 440 observations](benchmarks/programs/DATA.md) include
compilation and proof replay, local reuse and a native client
that checked the payload of each reading.

## V16 · Options in checked arithmetic

**Can the same function be safe and precise about absence?**
Read an immutable array at a signed index. Return `None` outside
the array and `Some x` inside. Pass that answer through a checked
helper and reason about its payload. Extend this to parallel
workers whose input already contains gaps.

- [x] **Carry the value.** Construct and match options in
  ordinary OxCaml. Support integer, Boolean and arbitrary scalar
  payloads. Check each executed operation, including the
  calculation inside a discarded `Some`. Never treat absence
  as zero or as a failure of the worker.
- [x] **Specify the result.** Prove automatically that a lookup
  returns a value precisely at the valid indices. Take one
  generated goal into AnTT. Prove a separate public law that
  identifies the returned value at every valid position.
- [x] **Read a shared cell.** Relate repeated reads even if the
  equality of their indices is learned later. Prove a parallel
  operation over optional integers and distinguish results,
  absence and the first exception. Keep the scheduler statements
  and their assumptions fixed.
- [x] **Break the program.** Obtain native witnesses for
  out-of-range access, discarded and returned overflows,
  and a property falsified by an absent input. Reject unsupported
  patterns and mismatched proofs. Retain complete module and
  project replay.
- [x] **Teach and measure.** Link an installed client, compare
  the bytes with direct compilation and test signed limits on
  macOS and Linux. Measure proof, reuse and native execution
  with one to eight available domains.

[The installed example](examples/optional/) checked sixteen
claims, rejected a wrong-cell implementation and reproduced
eight native failures on each host. The checked objects matched
direct compilation. [All 340 observations](benchmarks/programs/OPTIONS.md)
cover the command line and two parallel operations on the
same input. Fresh workers were slower than a direct loop
on both operations at every multi-domain capacity tested.

## V17 · Named contracts

**Which inputs may I pass, and what answer do I get back?**
State a precondition or a result property using ordinary
OxCaml predicates. Use the same rule for a local call inside a
worker and a sequential call. Expose all assumptions at the
public boundary.

- [x] **Declare the rule.** Read `[@@vox.requires valid]` and
  `[@@vox.ensures selected]` from implementations and signatures.
  Resolve each predicate to an earlier definition, check its
  entire type and reject hidden restrictions on exported calls.
- [x] **Prove the definition.** Prove safety under the stated
  condition. Check the predicate itself for safe evaluation.
  Give the result predicate the original arguments and the
  computed answer. Include the condition in the actual kernel
  statement and the generated goal available to an author.
- [x] **Prove the caller.** Require a proof for each reached call,
  even when its result is discarded or it runs inside a parallel
  callback. Keep exception order and all scheduler assumptions.
  Never insert checks in the native executable.
- [x] **Show a failed promise.** Diagnose a missing guard,
  a stationary increment and a safe read at the wrong position.
  With explicit permission to run, repeat the call and evaluate
  an exported predicate with the same concrete arguments. Show
  the conditions in the proof and project reports.
- [x] **Teach and measure.** Compare two definitions with
  different obligations on the same input. Prove one contract
  by hand and the others automatically. Test an installed client
  at multiple capacities on both hosts. Compare direct and
  checked native objects, proof costs and execution time.

[Three installed modules](examples/contracts/) checked 26
claims on each host. Eight counterexamples replayed in native
code. For the input `[0, -1]` at position one, reading the first
cell met the bounds obligation and broke the result predicate.
All checked native objects matched direct compilation.
[The two-host comparison](benchmarks/programs/CONTRACTS.md)
covers 340 observations of proof cost and two native operations.

## V18 · Contracts across files

**Will a worker respect the rules of a library in another file?**
Write a library with its own implementation, signature and
hand proof. Use it from a sequential catalog and a parallel
dispatch program. Check the concrete implementations together
with the same `--using` and project commands as before.

- [x] **Bind the actual library.** Compare the compiler,
  target, interface identity, function UID and full type
  at each import. Accept consistent scalar instances of a
  polymorphic read. Keep the provider's private names and
  the client's local functions in different scopes.
- [x] **Check both sides.** Generate the two models and
  check their claims, including each author's own `.antt`.
  Require the provider's public conditions at every reached
  call. Keep proofs in separate namespaces and demand the
  correct goal in each one.
- [x] **Follow the failure.** Diagnose an unsatisfied domain
  inside a sequential or parallel client. Reproduce the
  caller's result and the library's predicate in the native
  program. Reject the wrong guard even when both units
  define a function of that name.
- [x] **Share a library.** Link both clients with one native
  provider and one scheduler. Swap in a second implementation
  without editing either client. Require fresh checks of both
  pairs and demonstrate reuse after restoring the first.
- [x] **Teach and measure.** Build from scratch with the
  installed command on both hosts. Compare direct and checked
  objects, fresh and repeated proofs and one to eight domains.
  Explain which part of the reasoning sees the implementation
  and where the earlier parametric proof still applies.

[The installed exercise](examples/dispatch/) ran the catalog
and dispatch worker unchanged with two shelf implementations.
Both clients rebuilt after the library changed and both reused
their earlier evidence after we restored it. The Linux and Mac
runs reproduced six native failures each. The worker missing
its precondition shipped an item from an empty shelf. Reading
one cell too far raised `Invalid_argument`. All native objects
matched direct compilation. [Measure the proof and two kinds
of result](benchmarks/programs/IMPORTS.md) in 340 observations.

## V19 · Immutable records

**Will the proof notice a swap of two fields of the same type?**
Issue and suspend badges. Keep the identity of the owner,
role and validity flag while changing one field. Prove that
a batch operation preserves the full list of owners, including
duplicates and order.

- [x] **Read the declaration.** Capture field order, label UIDs,
  type parameters and mutability from both native annotations.
  Check construction, projection, functional update and record
  patterns, including omitted fields. Reject mutable records.
- [x] **Generate the proof.** Translate each record to a nominal
  type with one constructor. Split finite fields where useful,
  leaving opaque payloads arbitrary. Check the cost before
  forming the product. Keep the exact manual goal available.
  Show its author alongside every direct claim in `vox check FILE.ml`.
- [x] **Prove preservation.** Check a polymorphic field law,
  a type-changing update and a proof by induction over a list
  of badges. Make a missing badge fail the order law even if
  every badge in the result is blocked.
- [x] **Reproduce the defect.** Catch a same-typed field swap,
  a no-op suspension and a reset of the wrong flag. Obtain
  native calls for each. Check the source, interface and
  proof evidence for changes.
- [x] **Teach and measure.** Use an installed package on macOS
  and Linux, compare the native objects with direct compilation
  and measure cold and steady proof costs and batch throughput
  with one to eight domains.

[The file report](GUIDE.md#who-proved-what) separates three
properties that Vox proved by cases from an exact induction
and three further laws in the companion. The installed
commands on Mac and Linux checked the source of each claim,
36 generated cases, 12 badges and 22,621 lists. They
reproduced three bad field assignments in native code.
Removing a badge passed the access check and failed the
separate owner law. The native objects matched direct builds.
[See 340 measurements](benchmarks/programs/RECORDS.md) of
checking and using the same module.

## V20 · Structural induction

**Can Vox prove something for every tree without an AnTT file?**
Choose a default photo for each empty tile. Prove that every
tile is filled. Then ask whether the algorithm also respected
the layout and the choice of photos.

- [x] **Read the recursive argument.** Use the typed application
  to specialize each polymorphic helper. Follow the argument
  that drives recursion through calls and local bindings. A
  second list argument can have a different element type.
- [x] **Generate induction.** For one recursive input, split
  direct constructors and open the nonrecursive fields one
  level. Apply the same theorem to each immediate child and
  let AnTT check the recursive proof. Count before expanding.
- [x] **Keep authors in control.** Keep the exact goal available
  with a zero case budget. Accept a hand proof in its place.
  Recheck the readings list automatically and by hand. Require
  an additional law on the public interface when requested.
  Show the proof source for each function in a whole
  project with `vox check .`.
- [x] **Distinguish two defects.** Report the incomplete branch
  and reproduce a compiled counterexample for a skipped page.
  Keep the proof of completeness for a reversed layout. Reject
  that change when the order law is present.
- [x] **Teach and measure.** Ship a Guide example and test it
  through the installed command on macOS and Linux. Compare
  direct builds and verified objects and test every layout
  through six tiles. Measure proof, reuse and parallel execution
  for balanced and skewed trees with the same leaf order.

[The installed exercise](examples/album/) used two defaults
on every layout through six tiles and one tree of depth
1,500. Both systems checked the generated induction and a
second law written in AnTT. Omitting a page produced a
compiled witness. Reversing two pages kept the generated
property but failed the other law. The native objects matched
a direct build. The project exercise showed the source of
a shared provider law in both clients. [Compare the two
layouts](benchmarks/programs/INDUCTION.md) in 340 observations.

## V21 · Pure callbacks

**Can we replace two traversals by one for arbitrary functions?**
Write an ordinary polymorphic `map`. Use it once with a composition
and twice with separate functions. Prove when callers may choose
either version.

- [x] **Read higher-order types.** Support a unary positional
  callback in a parameter. Preserve its type variables, including
  those introduced only in its result. Translate a named helper,
  an anonymous function, an exhaustive set of cases and a
  closure that captures an immutable value.
- [x] **Show the assumption.** A function supplied by an outside
  caller must be pure, deterministic and total. List each
  affected argument in the model, proof, build and offline
  record. Verify internal callback bodies. Reject effects,
  unhandled cases and recursion through an escaped reference.
- [x] **Prove composition.** Generate the list induction that
  establishes length. Allow a hand term at that exact type. Draft each case
  with `vox model file.ml --goal f --split`. Require every
  hole to be closed.
  Check a separate law for the complete result of composition
  across three arbitrary types. Use both AnTT kernels.
- [x] **Break the implementation.** Exhibit a concrete callback
  and list on which the length property fails. Reject a change
  in order even when length holds. Reject a saved result with
  a missing caller assumption. Keep project reuse working.
- [x] **Teach and measure.** Test both paths on native clients
  with type-changing callbacks on macOS and Linux. Use one
  checked executable to compare two traversals with one.
  Measure proof time, pooled throughput and allocation.

[The installed tests](examples/pipeline/) checked the
callback assumptions on new and reused proofs. Duplicating
a reading produced a compiled witness. A permutation kept
the length property and failed the law for composition.
Both systems compared 29,524 short lists and a list of
length 1,024 with two defaults. The [album exercise](examples/album/)
rejected three holes and then checked the completed draft
at the exact generated type. A regression for [literals
across files](ARCHITECTURE.md#shared-integer-literals)
also passed. [Compare one pass with two](benchmarks/programs/FUSION.md)
in 340 observations.

## V22 · Postconditions over data

**Can my signature say what a data operation returns?**
Use an ordinary Boolean function to describe how inputs and
a non-Boolean result are related. Derive and check a proof
about the actual operation, including structural recursion.

- [x] **Resolve a named predicate.** Check `[@@vox.ensures f]`
  in a pure implementation or signature. Share name and type
  resolution with arithmetic contracts. Check all arguments,
  the result argument and type variables. A public function's
  predicate must be public. Reject forward references.
- [x] **Use the actual answer.** Apply the predicate to the
  inputs and the compiled function's result in the generated
  theorem. Prove a structural case for all input lists. Let
  the author take the exact goal into AnTT or add a stronger
  law. Verify public and hidden helpers.
- [x] **Explain a failure.** Point to the result condition.
  With permission to run, test the same predicate on the native
  output. Reject a different law even when the postcondition
  still holds. Fail on an edited predicate identity.
- [x] **Keep every use checked.** Reuse a local result and
  expose the named condition with the rest of the proof record.
  Repeat the tests for machine checks, imports, callbacks,
  ordinary data and a parallel client.
- [x] **Teach and measure.** Split a list of rows into columns
  and reconstruct it. Verify both installed clients on Mac
  and Linux. Compare proof and build costs, allocations and
  native execution at multiple domain counts.

[The columns exercise](examples/columns/) asks for the two
lengths in an ordinary signature. Vox supplied the induction.
Shortening a column failed the predicate on a concrete input.
Exchanging two keys preserved both lengths and failed the
separate reconstruction law. Both systems checked 21,845
short tables and a table of 1,024 rows with duplicate keys.
The installed tests rejected twelve edits to the evidence
and checked a handwritten proof with automatic cases disabled.
Run `make vox-columns JOBS=4` from the checkout.
[Compare the two clients](benchmarks/programs/COLUMNS.md).

## V23 · Preconditions over data

**Can I tell that every call passed a valid argument?**
Let a library author specify a domain in the signature. Check
that the client respects it even if the return value goes unused.

- [x] **Keep both promises.** Give a data function a typed
  `[@@vox.requires p]`. Check its postcondition under that
  assumption. Allow an output variable absent from the input
  signature. Test the same case in the machine model.
- [x] **Check reached calls.** Model the evaluation of each
  argument and the control flow around each call. Cover
  recursive calls and short-circuiting. Reject passing a
  restricted function to a callback without a total wrapper.
- [x] **Preserve the goal.** Generate and check a call
  obligation even for a helper with no requested property.
  Combine it with any result claim. Expose the same type for
  an authored proof. Bind the checked calls to source ranges
  during offline replay.
- [x] **Reproduce a violation.** Show a discarded call on a
  concrete native input. Reject reversing the sides of a
  disjunction even if the result stays true. Prove a second
  law about the values a recursive caller collects.
- [x] **Teach and measure.** Run both installed clients on Mac
  and Linux, including a three-case proof of a nested match.
  Compare verification, local reuse, offline checking and
  pooled execution of two equivalent list operations.

[The inbox exercise](examples/inbox/) checks that every call to
`first` has a nonempty input. The installed tests rejected a
reversed disjunction and exposed an invalid call whose result
was thrown away. The native probe reproduced it with `[]`.
Both kernels checked the hand proof of the three cases of
`last` and the law about collecting messages. Both systems ran
29,524 short queues and one with 1,024 entries and rejected
twelve edits to the recorded proof and its inputs.
Run `make vox-inbox JOBS=4` from the checkout or
[compare the two clients](benchmarks/programs/DOMAINS.md).

## V24 · Mixed modules

**Can a single implementation contain state transitions and parallel arithmetic?**
Keep the source, interface, proof companion and native unit
together. Resolve dependencies before choosing how to verify
each group of functions.

- [x] **Resolve the groups.** Follow direct calls, references
  and named contracts in both directions. Assign each function
  once. Keep data and arithmetic groups independent. Reject
  unsupported combinations and name conflicts before proving.
- [x] **Keep one proof interface.** Generate data and machine
  definitions in one namespace. Share the case budget.
  Permit a hand proof of either kind, other laws and the
  scheduler obligations in the same run.
- [x] **Explain failures on either side.** Show a failing call
  in the data path and a violated machine precondition. Replay
  each in the same native unit. Fail if either proof is missing
  or claims more than the implementation delivers.
- [x] **Bind the evidence.** Record and replay both groups,
  their assumptions and typed inputs. Reuse the combined result
  locally. Compare the linkable unit to a direct compilation
  and run two clients with one to eight available domains.
- [x] **Teach and measure.** Run a timer and state machine.
  Document where the guarantees end at the client. Measure
  build and proof costs and compare the parallel calls with
  the direct loop on Mac and Linux.

[Timers](examples/timers/) uses one interface and one proof
companion. A bad state transition and an unguarded subtraction
each produced a native counterexample. The tests also rejected
a call across the two groups and a false law about closing
jobs. The installed command accepted a handwritten proof of
the terminal state property. Both systems ran 9,841 lists
of transitions and 66,305 timer positions at each capacity.
Run `make vox-timers JOBS=4` or
[compare updating and checking the clocks](benchmarks/programs/MIXED.md).

## V25 · Reusing a worker pool

**Do the guarantees survive the next batch?**
Use a caller-owned `Aurox.Parallel.pool` in a verified entry
point. Establish exactly what is checked at the call and what
the coordinator must promise for the lifetime of the pool.

- [x] **Recognize the handle.** Read the actual optional
  argument and the public pool type. Admit a first positional
  pool argument passed directly to `Parallel.init`. Reject
  captures, aliases, results and other uses of the handle.
- [x] **Check the reusable schedule.** Relate every reused
  batch to the existing mailbox and scheduler theorems.
  Require a report for each returning worker and retain the
  proof of least-index failure. Audit the exact checked
  scheduler statements without changing the reviewed inputs.
- [x] **Make the boundary visible.** Preserve the handle's
  identity, source range and argument position. Display the
  single-coordinator assumption. Replay a concrete overflow
  with a live pool. Fail verification on changed evidence.
- [x] **Share the proof.** Check the same operation in fresh
  and reusable forms. Apply a proof of one to the other in the
  companion. Reject a change to the worker with the same
  argument and return types.
- [x] **Teach and measure.** Run repeated batches, errors and
  successful restarts in both installed packages. Compare
  direct, fresh and retained workers on two identical input
  distributions, at one to eight domains on Mac and Linux.

[The readings exercise](examples/pools/) reuses two proofs
about fresh workers for calls that take a pool. Both kernels
checked six client and 24 scheduler claims. Both hosts ran
56 comparisons, 16 checks of the least failing index and
eight successful recoveries at each capacity. The caller must
own the pool for the whole call and run one batch at a time.
Run `make vox-pools JOBS=4` or
[compare the schedules](benchmarks/programs/POOLS.md).

## V26 · Parallel functions on data

**Can the proof for one input verify a parallel batch?**
Connect the proof of an ordinary data function to the proof of
the worker that calls it. Keep both forms of proof available
when the user takes over an obligation.

- [x] **Identify the operation.** Accept direct applications of
  a total unary data function to the current immutable cell.
  Check the argument, index, buffer, length, resolved operation
  and type substitution. Reject a different index, an extra
  expression or an unproved call condition.
- [x] **Specify every result.** State which value every live
  position returns, including polymorphic results. Connect the
  checked read to the data equations and audit the statement
  produced by both kernels. Keep the scheduling guarantees.
- [x] **Reuse an element proof.** Prove every Boolean result
  true from a property of one input. Use either generated
  induction or a hand proof of exactly the same property.
  Check the step to the whole batch in both cases.
- [x] **Break a weaker specification.** Give a communication
  plan a matching peer. Drop a label while preserving shape.
  Require a separate law that catches the change. Check
  rejection of a broken hand proof and changed metadata.
- [x] **Teach and measure.** Check recursive data, aliases,
  empty batches and reused workers in both installations.
  Compare direct and verified objects, build costs and native
  performance across domain counts on Mac and Linux.

[Dual plans](examples/duals/) use a compatibility test on one
input to check every element of a parallel result. Compatibility
alone permits a lost label. A round-trip law caught it. The tests
rejected a read at the wrong index and accepted both automatic
and manual proofs of compatibility. Both systems ran 53,646
small plans and 119,618 positions at each capacity. These are
proofs about plans. They say nothing about network delivery.
Run `make vox-duals JOBS=4` or
[compare the two clients](benchmarks/programs/MAPS.md).

## V27 · Parallel maps across files

**Can I use a verified data library from a parallel client?**
Build the worker in another compilation unit. Keep the
library's type names and the proofs that belong to it. Reuse
the library from the record example unchanged.

- [x] **Follow the typed interface.** Read a qualified data
  family through the provider selected by the compiler, both
  in the signature and in the implementation. Check the
  compiled interface, value identities, shape and full type
  substitution, including nested type parameters.
- [x] **Share the proofs.** Compile the provider once per
  checked pair. Retain its data definitions, generated
  results and required laws. Apply either a derived property
  or a proof of its exact goal to every live worker position.
- [x] **Expose the dependency.** Show both units and the
  mapping at each site. Keep the provider's assumptions
  visible. Share the case budget. Verify the statements,
  reuse a complete build and reject changed evidence.
- [x] **Try to substitute a different program.** Change a
  type path, interface, operation identity, property, index
  or hand proof. Reject a mismatched or unproved pair before
  publishing its objects.
- [x] **Run the two units.** Teach the library path using
  immutable records and lists. Compare both objects against
  direct native compilation. Measure checking and execution
  at multiple domain counts on Mac and Linux.

[Teams](examples/teams/) uses the actual record type from
the badge provider. Both kernels checked 34 claims including
the provider's proof on lists and its property of a single
badge. Both hosts linked the two objects and exercised 2,265
teams and 36,195 badges at each capacity.
Run `make vox-teams JOBS=4` or
[measure the caller](benchmarks/programs/ROSTER.md).

## V28 · Scheduling arguments

**Can the caller choose the worker count and grain at run time?**
Use the two labelled arguments from the original batch
example. Prove the result once for all positive choices and
explain exactly how the scheduler treats rejected settings.

- [x] **Capture the arguments.** Match `~jobs` and `~grain`
  in the implementation and in its optional interface.
  Preserve the native argument positions with and without
  a pool. Reject swapped, computed or captured settings.
- [x] **Cover signed inputs.** Match the order of the two
  validation steps in the typed scheduler. Model zero,
  negatives and positives. Keep a zero-length input subject
  to the same checks. Reject a changed guard.
- [x] **Prove all accepted schedules.** Derive the worker
  obligation independently of both scheduling parameters.
  State the checked relationship for arbitrary positive
  choices. Keep the original concrete theorems for fixed
  calls. Let the author request either exact goal.
- [x] **Explain and reproduce.** Report both settings in
  the evidence. Prove a decoder over data and show a native
  counterexample to an arithmetic worker. Include both
  arguments in the command used to reproduce that failure.
- [x] **Teach and measure.** Exercise the installed examples
  across capacities, signed extremes and chunk boundaries.
  Compare native objects, build time and the cost of two
  grain sizes on the very same program on both hosts.

[The decoder](examples/settings/) accepts the two scheduling
arguments in its signature. Both systems checked 270 valid
and 378 invalid configurations at each capacity, with fresh
workers and retained workers. A nonpositive job count takes
precedence over a nonpositive grain, even on empty input.
The result proof covers every positive setting.
Run `make vox-settings JOBS=4` or
[compare the two schedules](benchmarks/programs/SETTINGS.md).

## V29 · Integer fields

**Does correcting a negative reading preserve its station?**
Keep signed machine integers inside immutable data. Prove
that a worker copies its identifier and keeps all its valid
measurements, including both boundaries of the native range.

- [x] **Respect the arithmetic boundary.** Let data equations
  keep, compare and choose signed integers. Leave ordinary
  scalar functions on their existing proof path. Detect any
  arithmetic or array access even in a discarded expression.
- [x] **Cover every magnitude.** Represent the three signs by
  patterns. Count each split against the case budget. Compare
  negative magnitudes in reverse order. Exercise six comparisons
  on equal and distinct inputs of both signs.
- [x] **Check the useful property.** Prove nonnegativity by
  cases and exact correction in a separate AnTT law. Use the
  same library from two pooled workers at any positive job
  count and grain. Require both proofs across the interface.
- [x] **Break each promise.** Show a negative result in a
  native call. Reject a change that destroys the values or
  station numbers even when nonnegativity still holds.
  Check the boundaries and the order of readings.
- [x] **Teach and measure.** Build both units from an installed
  package on both hosts. Compare their objects with direct
  compilation. Time the proof and two uses of the same pool
  with one to eight domains.

[The gauge](examples/sensors/) clamps only negative readings.
The Boolean test proves that the result is nonnegative.
An independent law about the whole record catches changes to
the station or to a valid reading. Both hosts checked 108,525
readings at each capacity with the installed package.
Run `make vox-sensors JOBS=4` or
[measure both operations](benchmarks/programs/SENSORS.md).

## V30 · Arithmetic from records

**Can workers use an immutable record to bound an addition?**
Advance only the counters in an active, half-open band.
Prove the arithmetic and the full operation that the caller
expects. Keep the same band for the duration of a batch.

- [x] **Follow each field.** Carry the nominal record, its
  constructor, label identities, order and field types from
  native capture into the scalar model. Keep two records
  with the same label in different scopes distinct.
- [x] **Check the operation.** Bind separate signed bounds
  for every integer projection. Use the upper endpoint to
  prove an increment safe. Check the result against a
  conditional postcondition and the inactive case against
  an independent law.
- [x] **Close over immutable input.** Capture the record
  and input array at their actual parameter positions.
  Prove both pooled operations for every valid setting and
  expose the original assumptions to the user.
- [x] **Show what failed.** Reconstruct a bad record and
  an offending cell, run the compiled worker and compare
  the overflow. Make the postcondition and implementation
  share a mistake. Require the separate law to fail.
- [x] **Teach and measure.** Check the lower and upper
  machine bounds, equal endpoints, reversed bands and both
  flag values with installed commands on Mac and Linux.
  Compare the native code, verification and the two batches.

[The band example](examples/bands/) takes a shared record as
an argument. Changing a strict comparison at the upper bound
can let an increment overflow. The installed tests reproduced
overflow and rejected a change to the law for an inactive band.
Both systems ran 162 bands, 1,458 scalar inputs and 810 batch
settings at each capacity. Run `make vox-bands JOBS=4` or
[measure the two clients](benchmarks/programs/BANDS.md).

## V31 · Functional updates

**Can a worker construct a record and prove how it changed?**
Reserve a slot while preserving the original quota. Return
the new record. Ask separately about arithmetic, the public
contract and a promise that the caller never sees a change
to a paused quota.

- [x] **Construct a result.** Preserve the captured label
  positions in a literal, a let binding and a functional
  update. Bind the base once. Check each initializer, even
  if its result will be discarded.
- [x] **Check every field.** Derive a range predicate for
  each record result with integer fields. Check every such
  field before publishing a value. Pass results to a local
  operation and to a named postcondition.
- [x] **Return an array of records.** Build one quota per
  input limit in a pooled worker. Check a second worker that
  validates the result. Keep their signed configuration
  and scheduling conditions.
- [x] **Test independent claims.** Reproduce a lost update
  and a wrapped field in native code. Change a guard that
  the postcondition and implementation share. Require an
  independent theorem to fail for that change.
- [x] **Teach and measure.** Use the installed package on
  both hosts. Check signed limits, empty batches and results
  across domain counts. Compare the objects, build cost,
  throughput and allocation for records and Booleans.

[The reservation](examples/quotas/) constructs and updates a
record. The public predicate relates a reservation to its
input. A separate law checks that a paused account is left
alone. Both systems ran 162 quotas, nine openings and 48
batch settings at each capacity. Run `make vox-quotas JOBS=4`
or [measure the worker](benchmarks/programs/QUOTAS.md).

## V32 · Record arrays

**Can we read the same record twice and rely on its fields?**
A warehouse stores one immutable bin per position. The
worker may pick a single item above the floor unless a bin is
locked. Return an updated array while keeping the original
snapshot available.

- [x] **Model the array.** Give every position of an array
  of flat records its signed field bounds. Retain the true
  positions of the integer and Boolean labels. Check records
  with zero, one, two and three integer fields.
- [x] **Relate observations.** At equal indices in the same
  buffer, transport equality along each field projection.
  Use an equality learned even after the reads. Keep unrelated
  arrays, positions and same-typed fields independent.
- [x] **Prove both workers.** Return checked records from a
  pooled batch. Prove a second batch that compares two reads
  against a postcondition. Add a theorem protecting locked bins.
- [x] **Run counterexamples.** Reconstruct sparse record arrays
  in both the model and the native probe. Require a one-bin
  underflow, two different lock flags in two bins and rejection
  of a program that ignores the lock.
- [x] **Teach and measure.** Use the installed package on Mac
  and Linux with all pairs of indices in a small inventory.
  Check direct and verified objects, verification cost and
  steady throughput for both workloads at one to eight domains.

[The warehouse](examples/inventory/) stores immutable records in an
immutable array. A proof relates two reads when their indices
are equal. The checks cover the change to the count and
preservation of locked bins. Both hosts ran 162 bins, 26,896
index pairs and 42 batch settings at each capacity.
Run `make vox-inventory JOBS=4` or
[measure the two clients](benchmarks/programs/BINS.md).

## V33 · Scaling integers

**Can a literal factor help us read the right channel of a pixel?**
A row has red, green and blue at consecutive positions.
Check the signed multiplication, the offset and the read.
Handle a row that ends in the middle of a pixel.

- [x] **Resolve multiplication.** Match the compiler identity
  of integer `*`. Require a literal factor on either side.
  Support positive, zero and negative factors. Reject a
  variable product, a shadowing operator and an unsupported
  request for modular multiplication.
- [x] **Share the operand.** Represent the scale with a sequence
  of checked doublings and additions. Keep the translation
  proportional to the number of bits. Evaluate the operand
  once even at zero. Have AnTT check the equality between
  the signed prefix calculation and integer multiplication.
  Deliberately change a digit and require proof rejection.
- [x] **Separate safety from intent.** Compute a blue offset
  in a 16-bit index space. Specify the requested channel by
  addition in a postcondition. Prove the optional read safe
  and the batched property for all permitted settings.
- [x] **Run the broken programs.** Detect a green offset even
  when the read stays in range. Report the original multiplication
  in a worker overflow. Keep a failed addition visible through
  a zero product. Replay every witness natively.
- [x] **Teach and measure.** Compare all 65,536 valid indices
  and test truncated rows, invalid indices and multiple capacities
  with the installed command on Mac and Linux. Measure build
  time, native throughput and allocation for the two workers.

[The pixel reader](examples/pixels/) uses a literal multiplier
for the offset and a sum in its specification. A separate
length check permits incomplete inputs. The tests reject
unchecked arithmetic even in a discarded expression. Both
systems ran 65,536 offsets, 13 buffer lengths and 78 batch
settings at each capacity. Run `make vox-pixels JOBS=4` or
[compare the two clients](benchmarks/programs/PIXELS.md).

## V34 · A project of your own

**What has Vox proved across a whole project?**
Use a single installed command on the source files from
the Guide. Link them into an ordinary native application.

- [x] **Report scope.** Add `vox check . --summary` and the
  corresponding single-file command. Count functions with
  a direct claim once, even if they have several. Keep
  generated claims, hand proofs and additional laws separate.
  List the helpers without direct claims. Exclude repeated
  provider and scheduler proofs from the target totals.
- [x] **Build one project.** Collect the working libraries
  from the Guide without changing them. Keep the ordinary
  callers and intentional mistakes out of the manifest.
  Exercise both AnTT kernels for every target without Lean.
- [x] **Track one edit.** Change an author's proof without
  changing the code. Rebuild exactly the provider and its
  two callers. Refuse an incomplete proof even in summary
  mode. Recover the original selection with no fresh proofs.
- [x] **Link and run.** Use the audited link order for a
  greenhouse controller. Read the same sensors in the same
  order at one, two, four and eight domains. Distinguish
  verified operations from the surrounding native caller.
- [x] **Teach and measure.** Use the installed package on
  both macOS and Linux. Audit every target. Make the
  workbook reproducible and record the cost of a cold
  build, an edit and a repeat.

[The workbook](examples/workbook/) puts 44 Guide targets in one
project. It reports direct claims for 161 of 201 functions.
The 137 generated claims, ten explicit proofs and 24 additional
laws can overlap on a function. Both installations detected
an incomplete proof, rebuilt the three targets affected by a
proof edit and reused all 44 when the edit was undone.
Both ran a native greenhouse controller at capacities from
one to eight. Run `make vox-workbook JOBS=4` or
[measure the project](benchmarks/programs/WORKBOOK.md).

## V35 · One reader per project

**Can modules share preparation and keep their own evidence?**
Reduce the time and memory needed for project checks.
Keep source, object, dependency and proof audits local to
each target.

- [x] **Identify repeated work.** Trace the workbook from
  a cold store. Count reader and scheduler builds separately
  from calls to AnTT. Bound the saving before changing the
  code.
- [x] **Share the reader.** When several modules need fresh
  proofs, build a private reader once from this invocation's
  inputs. Validate its bytes before and after each use. Keep
  the compiler, typed tree and imports of each target in a
  separate build. On full reuse, audit each entry in
  order with one worker and start no reader.
- [x] **Share the scheduler.** Compile the checked library
  when a caller first needs it. Preserve the captured bytes
  and give every caller its own copies. Continue to check the
  interface, imported identifiers, binary content and schedule
  proofs for each caller.
- [x] **Test isolation.** Change the tool without moving its
  timestamp. Reject the change before proving. Mutate the
  consumer's report and show that the other consumers are
  unaffected. Retest the editor, failures and proof edits.
- [x] **Compare complete checks.** Interleave the two drivers
  on the same 44 targets on macOS and Linux. Require identical
  native objects, claims, checked statements and dependencies.
  Report time, CPU and memory for a cold check, one edit,
  reuse and offline verification.

The [workbook comparison](benchmarks/programs/PREPARATION.md)
kept the same targets, claims, statements, tools and native
objects while sharing the reader and scheduler preparation.
Changing a private tool without changing its timestamp failed
the check. Editing a proof still rebuilt the provider and two
clients. Run `make vox-workbook JOBS=4` for the installed
exercise or use the comparison to repeat the timing.

The [verifier experiment](benchmarks/programs/INPUTS.md)
computes the same input identity one file at a time. Both
installations rechecked all 44 modules, including twelve
pairs of offline audits on fixed stores.

[The follow-up](benchmarks/programs/TOOLCHAIN.md) groups the
compiler files by worker and checks the cost of fresh
proofs as well as reuse on both systems.

## V36 · Ordered alternatives and aliases

**Which address wins when two patterns match?**
Use ordinary alternatives and aliases in pure OxCaml.
Respect the order and identity of the values that the
compiler binds, including inside a nested match.

- [x] **Follow the binding.** Read the compiler's identifiers
  for a name that occurs in several alternatives. Carry the
  value in its actual position in each arm. Preserve a whole
  value bound with `as` even with wildcards or omitted fields.
  Retain the strict descent requirement on recursive calls.
- [x] **Preserve priority.** Check that overlapping choices
  use the leftmost alternative when either can bind the name.
  Exchanging their order must break the relevant AnTT proof.
  Avoid duplicating nested bodies and reject two independent
  groups of alternatives in one pattern before expansion.
- [x] **Find the finite cases.** Follow constructor tests into
  the functions used by a property. Split the tested Boolean
  and enumeration fields in the proof of an operation and in
  an induction on a list. Count every case before emitting
  the clauses and keep the exact goal for a hand proof.
- [x] **Check the native behavior.** Replay a missed stamp with
  permission to run the code. Reject a discarded address.
  Compare all small batches with an independent implementation
  and check the linked objects against direct compilation.
- [x] **Teach and measure.** Give a runnable example with
  generated properties and stronger laws. Compare stamping
  fresh and previously marked parcels on both hosts. Report
  verification costs, wall time, allocation and peak memory.

[The parcel](examples/parcel/) keeps the first address when two
patterns match. Its laws preserve the address through stamping
and distinguish the winner when both choices are present.
Both installations ran 66,430 batches, both defaults and nine
priority cases. Run `make vox-parcel JOBS=4` or
[measure the allocations](benchmarks/programs/STAMPING.md).

## V37 · Match guards

**Which calls does the program really make?**
Allow `when` in a pure pattern match and check the
preconditions of the calls it can reach. Use this to
prove that a scan can stop at the first eligible job.

- [x] **Read the condition.** Capture a guard from a typed
  match, function or callback in the same scope as its
  result. Reject effects, incomplete coverage, unsafe
  recursion and guarded machine matches.
- [x] **Preserve the choice.** Evaluate a subject once in
  the model. A false guard goes to the next arm. With
  overlapping alternatives, take the bindings of the first
  match and never try another alternative of that arm.
  Keep the model small under nesting.
- [x] **Check the reached calls.** Check a guard's own
  precondition before either outcome. Check the body only
  on success. Test that removing a protective arm fails
  even when the final value remains the same. Split the
  finite fields used by guards within the case budget.
- [x] **Prove the first result.** Generate obligations for
  presence and eligibility. Verify a separate specification
  of the selected value and prove by induction that stopping
  at the first match agrees with collecting every match.
  Reject a last-match implementation with the same type.
- [x] **Teach and measure.** Compile the chapter, compare
  the installed program with an independent native model,
  and replay failures. On Mac and Linux report proof and
  build costs, time, allocation and memory for both scans.

[The shift example](examples/shift/) protects the precondition
of a call in a guard. An independent law specifies the
successful job. A second law lets the search stop early.
Both installations ran 66,430 short queues and two long
waits. Run `make vox-shift JOBS=4` or
[measure the searches](benchmarks/programs/GUARDS.md).

## V38 · Guarded option workers

**Can a guard overflow before a worker returns?**
Keep the checks in a guard and the checks in its arm
separate. Give the author an example where the native
result is within range even though the guard overflowed.

- [x] **Resolve the payload.** Read a guarded match on
  an option from the typed compilation unit. Preserve the
  order of the arms for each constructor. Check variables
  in the scope of their own arm, including shadowing.
- [x] **Check only reached operations.** Inspect the
  subject once. Retain path facts through a failed guard.
  Share the final wildcard once in AnTT. Show that a nest
  of defaults has a small translation and that case limits
  still stop expensive proof searches.
- [x] **Distinguish a fallback from an exception.**
  Check a saturating counter, a lookup with a default
  and a worker that can fail in two different ways.
  Verify calls with preconditions, captured arrays and
  scheduling arguments. Reject a wrong answer with the
  requested postcondition.
- [x] **Run the same test natively.** Replay overflow
  both inside a guard and inside its arm. Test a broken
  bounds check in the scalar and the worker. Pass the
  right buffer to a precondition even when a pool and
  scheduling arguments precede it.
- [x] **Teach and measure.** Run the installed exercise
  on Mac and Linux. Confirm both orders of failure and
  the next use of the same pool. Compare proof, build
  and native costs for ticking counters and looking up
  optional indices.

[The meter](examples/meter/) checks the guard on a machine
integer, the guarded operation and the fallback. Both
installations reproduced failures in the test and the body.
Both ran ten readings, forty lookups, sixty settings and
both orders of failure at each capacity.
Run `make vox-meter JOBS=4` or
[measure both operations](benchmarks/programs/METER.md).

## V39 · A promise at every position

**Will the right answer reach every position of a parallel result?**
Let an author describe what one worker must return using only
the worker's data, a live position and the actual result.

- [x] **Read a named rule.** Accept `[@@vox.ensures_each p]`
  on a typed worker in a module or its signature. Reject
  ambiguous requests, the wrong argument order, a hidden
  predicate on an exported worker and a non-Boolean result.
- [x] **Bind the actual result.** Put the new condition under
  the worker's original safety test at the actual index.
  Exclude a raised exception on every admitted call. Apply
  the existing scheduler proof for fixed and supplied settings.
- [x] **Make a bad answer reproducible.** Check that a worker
  can pass a bounds proof and still break the result rule.
  Show the callback position and replay both predicate and
  implementation on native code. Reject a stationary counter
  and a worker that raises before returning.
- [x] **Keep the interface honest.** Inspect the exact theorem
  returned by both kernels. Reject changes to the signature,
  source, proof, scheduler and native objects. Bind all data
  arguments without capturing the predicate's own name.
- [x] **Teach and measure.** Advance a panel of counters. Include
  empty and uneven batches, both machine limits and repeated
  calls on the same pool. Compare the installed programs, proof
  and build costs and native executions on Mac and Linux.

[The panel](examples/panel/) uses the original array, position
and worker result in one predicate. A read at the wrong
position fails even when it is safe. Both hosts checked
ten fixed batches and 120 pooled batches at each capacity.
Run `make vox-panel JOBS=4` or
[measure fresh and retained workers](benchmarks/programs/PANEL.md).

## V40 · Number the rows

**Can we prove Rattle's row numbering rule in ordinary OxCaml?**
For every positive width and every position in an image,
return the number of its row. Include a short last row.
Keep the result immutable and state what this changes.

- [x] **Give the worker a domain.** Allow a data precondition
  and a result predicate on the same parallel operation.
  Require the precondition itself to be safe. Preserve it in
  generated and authored proof goals and in offline replay.
- [x] **Check division.** Model signed integer division by a
  positive divisor. Establish the bounds of the quotient for
  both signs. Cover discarded results, truncated negative
  quotients and errors while evaluating the operands.
- [x] **Use the result as an index.** Prove that the row
  number is between zero and the pixel position. Prove the
  color read is safe and that each output uses the required
  color even with caller-supplied scheduler settings.
- [x] **Show what goes wrong.** Reproduce a misplaced boundary
  and a zero-width division on native code. Reject changed
  signatures, division semantics and compiler objects. An
  unsupported divisor must not receive an unconditional proof.
- [x] **Teach and measure.** Check the reference exercise and
  its color variant on Mac and Linux. Compare against an
  independent column counter. Include uneven and empty images,
  very large widths, proof costs and native measurements.

[Rows](examples/rows/) checks the pixel values in Rattle's
parallel chunks exercise on immutable arrays. A bad width
raised division by zero. Shifting the numerator by one
put a pixel on the following row. Both installations
checked 90 numbered images and 450 painted images at each
capacity against a loop that counts columns without dividing.
Run `make vox-rows JOBS=4` or
[measure the workers](benchmarks/programs/ROWS.md).

## V41 · Ordinary assertions

**Can I start with the assertions I already write?**
Use the `assert` expressions in an ordinary implementation.
The check must establish every reached condition and explain
a violation without an extra proof file or special attribute.

- [x] **Read the original source.** Capture an assertion, its
  own span, its condition and the expression that follows it.
  Admit a terminal `assert false` in a branch that cannot run.
  Reject other unsupported statement forms.
- [x] **Prove it at the point of use.** Require safe evaluation
  and a true condition before continuing. Check the full
  assertion even if the following expression ignores its
  result. Keep short circuiting and branch conditions.
- [x] **Cover parallel workers.** Check every active callback.
  Keep an assertion failure distinct from the scheduler's
  modeled `Invalid_argument` outcome. Reject a reachable
  `assert false` even when that outcome would be allowed.
- [x] **Explain and replay.** Show a small input and the
  assertion's source range. Preserve ranges in the evidence.
  Opt in to reproducing a failure in native code. Distinguish
  an overflow in the test from a false assertion.
- [x] **Teach and measure.** Check clamping and inversion on
  macOS and Linux at both integer extremes. Compare proof,
  reuse, replay and the native cost of the two operations.
  Show a change that satisfies a range yet returns the wrong
  answer.

[Levels](examples/levels/) has no proof attribute and no
companion file. A brightness value can satisfy the range
assertion and fail the rule for its complement. Both
installations exposed the incorrect identity function with
a stronger assertion and ran 2,001 scalar inputs and 100
batches at each capacity. Run `make vox-levels JOBS=4` or
[compare the two workers](benchmarks/programs/ASSERTIONS.md).

## V42 · Integer helpers

**Can I use the familiar integer functions without rewriting them?**
Check the ordinary OCaml functions for comparing integers, taking
absolute values and moving to the next or previous integer.
Use adjacent sensor readings to exercise both ends of an array.

- [x] **Follow the compiler.** Recognize `min`, `max`, `abs`,
  `succ`, `pred` and their `Int` counterparts by identity.
  Respect local shadowing. Limit the comparisons to integers.
  Support `Int.t` and the two limits.
- [x] **Preserve evaluation.** Bind each operand exactly once
  using fresh slots. Check the unselected argument as well.
  Use the same translated expressions for the proof and the
  diagnostic interpreter. Reject wrapping without permission.
- [x] **Show real boundary failures.** Reproduce `abs min_int`,
  an overflowing argument to `min`, a shadowed function and
  two invalid reads. Run the model on a 31-bit target too.
- [x] **Check adjacent positions.** Compute the change before
  and after each reading. Clip the inputs before subtracting.
  Prove the range and both reads, including the first and
  last positions. Leave an empty signal empty. Reuse the
  exact proof for a terminal helper without skipping any
  argument, precondition or stronger result obligation.
- [x] **Teach and measure.** Compare an independent walk over
  pairs on both platforms. Publish the verification, reuse,
  offline checking and native measurements for both choices
  of neighbor. Compare generating the old and new proofs
  under the same compiler and check the native products.

[The signal](examples/signal/) uses `Int.min`, `Int.max`,
`abs`, `succ` and `pred` to compare adjacent readings.
The checks caught an overflowing absolute value, an unsafe
argument to a minimum, a shadowed helper and two invalid
reads. Both systems exercised 169 pairs and 100 batches at
each capacity. Run `make vox-signal JOBS=4` or
[compare the proofs and native programs](benchmarks/programs/NEIGHBORS.md).

## V43 · Optional values

**Can a default fail even if the value is present?**
Check ordinary uses of `Option.value`, `Option.get`,
`Option.is_some` and `Option.is_none` on optional integers.
Start with a common configuration bug. A caller supplies a
good reading and an unsafe expression for its default.

- [x] **Recognize the library operations.** Use the compiler's
  resolved names and argument labels. Respect shadowing.
  Keep each input expression exactly once, including a
  labelled argument supplied out of order.
- [x] **Check the default.** A function call evaluates the
  default even on `Some`. A pattern match can leave it alone.
  Expose an invalid read and an overflowing default. Reproduce
  both with `vox diagnose --run` and ordinary native code.
- [x] **Check the extraction.** Require evidence of presence
  at each use of `Option.get`. Accept a guard and a caller
  precondition. Reject a reversed test, an absent value
  and a guard that describes the wrong reading.
- [x] **State the result in OxCaml.** Give a parallel client
  a rule for each present and missing reading. Check it on
  both kernels without handwritten AnTT. Detect a wrong
  fallback even when it is in range.
- [x] **Teach and measure.** Build and run the client from the
  installed package. Compare the library call and an explicit
  match on the same inputs on Mac and Linux. Preserve a
  counterexample and show when the two versions differ.

[The configuration example](examples/defaults/) uses all
four operations. The installed tests catch a read from an
empty table, a wrapped addition, two wrong presence tests,
an unguarded worker and a worker that returns zero for
every missing entry. Run `make vox-defaults JOBS=4` or
[read the comparison](benchmarks/programs/DEFAULTS.md).

## V44 · Parallel results

**How much does it cost to return an answer in order?**
The [pixel measurements](benchmarks/programs/ROWS.md)
showed about 6 MiB above the cost of a fresh array for
262,144 results. Find out how much of that cost comes from
allocating a wrapper for every callback, even when they all
succeed. Keep the public signature and every caller's rule.

- [x] **Isolate the cost.** Measure the current implementation
  and alternatives on the same inputs. Include successful
  batches, failures, both dispatch paths and cheap and expensive
  work. Check the first and last elements and every result
  between them.
- [x] **Keep the ownership rule.** Check the real library code.
  Each position belongs to one callback. Store each value
  at its index and reduce exceptions by index. Reject gaps,
  duplicate writes, escaped storage and reading before join.
- [x] **Check what the caller sees.** Relate the representation
  of a finished position to the scheduler's published outcome.
  Check the order of results, the least failing position and
  reuse of a pool after an exception with both AnTT kernels.
- [x] **Replay real clients.** Run installed programs on macOS
  and Linux. Include empty inputs, short chunks, uneven work,
  several failures, heap values and both extremes of the grain.
  Verify that client contracts stay unchanged.
- [x] **Choose by measurement.** Compare paired time, CPU,
  memory and allocation for one, two, four and eight domains.
  Explain the tradeoff to users. Keep one implementation.
  If none improves the important paths without weakening a
  guarantee, record the result and retain the existing code.

[Parallel.init](lib/parallel.ml) uses a single array for
successful values. A worker keeps the least failing index
and its exception. The [proof](vox/proofs/Slots.antt)
covers arbitrary grouping and order of the same failures.
[Compare time and allocation](benchmarks/programs/SLOTS.md)
for success, failure and reuse.

## V45 · Direct array traversals

**Can I verify the loop I have today?**
Start with ordinary
`Iarray.init`, `Iarray.map` and `Iarray.mapi`. The direct loops
in [Number the rows](benchmarks/programs/ROWS.md) beat every
parallel run for a small amount of work per pixel. Give both
versions the same way to state a result.

- [x] **Read existing code.** Use the compiler's paths for
  the three calls. Check the array, index and element
  identities, captured inputs and the complete callback.
  Accept named functions and inline lambdas. Reject
  unsupported code before building a claim.
- [x] **Describe the whole result.** Prove a direct array has
  the input length and gives the actual answer at every
  valid position. State what we rely on in the standard
  library. Keep ordinary clients free of worker objects,
  scheduler claims and links to Aurox.
- [x] **Write one rule.** Check the same precondition and
  `[@@vox.ensures_each]` on two direct implementations and
  a pooled one. Check a bound, a wrong position and an
  incorrect value. Replay each mistake in the native program.
- [x] **Try the installed command.** Exercise both kernels
  and offline verification, handwritten proofs and a library
  call. Retain the empty case, one item, a partial batch and
  a window longer than the input. Keep an independent
  implementation for checking every result.
- [x] **Measure the choice.** Time the verified direct code
  and the parallel code with one, two, four and eight
  domains on both systems. Separate per-batch allocation
  from steady-state execution. Show a working programmer
  how to choose.

[The window](examples/window/) uses all three immutable
traversals and a pooled version. The direct part links on
its own. Removing a count check now gives a one-element
native overflow. Both hosts checked 72 pairs of direct calls
and 1,152 pooled windows at each capacity. Run
`make vox-window JOBS=4` or [inspect the measurements](benchmarks/programs/WINDOW.md).

## V46 · A direct reference

**Can I replace this loop with a pool and get the same answers?**
Let the working direct code state what the new version
should compute. Check the correspondence for every input
the two functions accept, including the empty array.

- [x] **Name the reference.** Put an attribute on a parallel
  entry point. Resolve a direct traversal from the same
  module. Check the arguments, precondition, length source
  and element type. Reject pairings that compare different
  inputs or give only a partial guarantee.
- [x] **Check the whole answer.** Prove the same length and
  equality at every position. Connect both sides to the
  actual values in the returned arrays. Require success at
  every valid position and preserve the scheduler's rules
  for invalid settings. Keep the pool out of the reference.
- [x] **Show a difference.** Find a safe implementation that
  computes a different value. Report the index and replay
  both versions on the same input. Show why a weak predicate
  that both satisfy would miss the difference.
- [x] **Try the installed command.** Exercise constant and
  caller-supplied settings, fresh and pooled workers, both
  proof kernels and offline verification. Refuse an edited
  reference, a changed claim and a stale result.
- [x] **Measure the comparison.** Compare a checked direct
  and parallel program on both systems. Keep verification
  out of both native loops. Time checking, reuse and replay
  separately and show the cost of each version.

[The audio limiter](examples/limiter/) agrees with its
direct reference at every position. A wrong worker still
returned an in-range sample. The stronger claim found 0
in place of 1. The audit found `Some 0` where it expected
`None`. Run `make vox-limiter JOBS=4` to see both cases
and [inspect the native comparison](benchmarks/programs/LIMITER.md).

## V47 · A running total

**Can I check an accumulator without writing an induction?**
Start with `Iarray.fold_left` on signed readings. A count of
nonnegative readings is always between zero and the number
of inputs visited. A sum of those readings can overflow on
the second item.

- [x] **Read the actual fold.** Preserve the function, initial
  value and input in the typed program. Use the standard
  library's order and model every intermediate calculation.
  Keep worker and proof objects out of a direct executable.
- [x] **Prove a step.** Let the programmer describe a loop
  invariant with a Boolean function in OxCaml. Prove it
  initially and after each step at every valid position.
  Keep the accumulator and the number of visited readings
  distinct. Generate induction over the real input length.
- [x] **Check the return value.** Use the final invariant to
  establish a postcondition on the returned accumulator.
  Include the empty case. Check both kernels and show the
  exact assumptions of the standard operation.
- [x] **Explain a failed step.** Distinguish a weak invariant
  from a real failing input. Reproduce an overflow in an
  ordinary native fold. Reject an invalid initial condition
  and a step that does not preserve the stated invariant.
- [x] **Teach the loop.** Write a working example, a mistake
  and a repair. Replay from the installed package. Compare
  the native object and its behavior with an ordinary build
  and measure checking, reuse and execution on both hosts.

[The ledger](examples/ledger/) checks the initial value, a
step and the final result of each fold. Both invariants are
private. The first overflow in a direct sum reproduced on
`[: -1; min_int :]`. A weak invariant triggered a request
for a proof. Run `make vox-ledger JOBS=4` to see the
difference or [measure both folds](benchmarks/programs/LEDGER.md).

## V48 · A private counter

**Can I check a for loop that updates a local variable?**
Start with an ordinary local reference and a forward
loop on an immutable array. Keep the mutation inside
one call. Read the typed code that the user will run.

- [x] **Identify the private state.** Recognize creation of
  a fresh integer cell, a loop and the final dereference.
  Follow the compiler's bindings through shadowing. Reject
  an alias, an escape or a write to a different cell.
- [x] **Check the loop bounds.** Connect the inclusive upper
  bound to the actual length. Show why subtracting one is
  safe on an empty input and why every visited position is
  in range. Preserve the order and the last update.
- [x] **Reuse the invariant.** Handle assignment, increment
  and skipped updates. Use the fold induction to prove an
  invariant on the state at every prefix. Check intermediate
  values even if nobody reads the final result. Let an
  optional step predicate constrain the actual change on
  every visit, in either a fold or a loop.
- [x] **Show what failed.** Point to an unsafe update or a
  bad index. Reproduce it in the actual imperative function.
  Check the interface and reject altered code or evidence.
- [x] **Compare the loops.** Run a direct and a mutable
  version on the same inputs, including empty and full
  rooms. Test both machine limits, compare objects, measure
  the cost on both hosts and teach the example in the Guide.

[The turnstile](examples/turnstile/) checks the same rule
with a private counter and an immutable fold. At capacity
two, starting at zero, `[: false; true :]` exposes a double
admission that satisfies the ordinary occupancy invariant.
The step rule rejects the jump from zero to two. Reproduce
it with `make vox-turnstile JOBS=4` or [compare the two
versions](benchmarks/programs/TURNSTILE.md).

## V49 · Filling a private array

**Can I prove every slot in my output gets the right value?**
Use an ordinary mutable scratch array, a single forward
loop and an immutable result. Keep the input stable and the
scratch storage private for the whole call.

- [x] **Find the owner.** Identify the fresh allocation,
  its size, each write and the final conversion by their
  compiler bindings. Reject aliases and early publication.
- [x] **Check every write.** Tie the destination to the
  loop index, the inclusive range to the actual input
  length and the right side to the typed source. Check
  bounds, arithmetic, assertions and helper calls.
- [x] **Prove coverage.** State a property of the store
  after each prefix. Show that the next write installs the
  value at its own index and preserves earlier answers.
  Connect the immutable result to the completed store.
- [x] **Break the loop.** Change the destination, skip a
  write, read too far or calculate the wrong value. Show
  which requirement failed. Run a concrete mistake.
- [x] **Check and measure.** Exercise empty and large inputs
  on both hosts, check both kernels, compare the native
  objects and measure a private buffer against a direct
  immutable traversal. Teach the example in the Guide.

[The exposure example](examples/exposure/) fills a private
array with a forward loop and copies it to an immutable
result. It verifies the answer at every index against the
same predicate as a standard map. Subtracting before
comparing turns black to white on `min_int`. Reproduce
the mistake with `make vox-exposure JOBS=4` or [measure the
two versions](benchmarks/programs/EXPOSURE.md).

## V50 · Write a predicate once

**Can I share a contract across different kinds of data?**
Let OxCaml infer an element type for a predicate that
only reads a length. Apply it safely to integers and
Booleans, without copying it or annotating an unused
parameter. Keep the inferred types visible.

- [x] **Check every occurrence.** Match the type of a
  predicate against the full argument list at its use.
  A repeated type parameter must get one consistent
  meaning. Keep the result Boolean.
- [x] **Show the instance.** Carry the chosen types into
  the generated proof, the exact checked statement and
  the model. Preserve the original compiler identities.
- [x] **Keep familiar names.** Let a user call an ordinary
  function `some` or `none` alongside the standard option
  constructors. Keep generated references unambiguous.
- [x] **Keep the promises.** Check the public interface,
  private invariants and actual failing inputs. Reject
  inconsistent arguments and proofs for another instance.
- [x] **Try both data sets.** Build and check the examples
  on both hosts and kernels. Compare objects and native
  costs, then explain what was inferred in the Guide.

[The probe](examples/probes/) attaches the same `inside`
predicate to two typed functions. The checker records
both uses and rejects the wrong type or a repeated check
of the first array. Use `make vox-probes JOBS=4` or
[measure two patterns of availability](benchmarks/programs/PROBES.md).

## V51 · Replace a loop without changing answers

**Can I remove a temporary array and prove the result is unchanged?**
The camera example pays for an extra copy. Start from a
checked private fill. Replace it with a direct immutable
map. Then distribute the same calculation across domains.

- [x] **Name the reference.** Use `[@@vox.same_as]` with an
  earlier checked implementation on the same arguments
  and input length. Preserve the same precondition.
- [x] **Relate the results.** Check each calculation and
  compare the two lengths and actual values at every live
  position. Use the store theorem for the original fill.
- [x] **Keep the fast path direct.** Run the immutable
  version without calling the reference or linking a
  scheduler. Check the parallel implementation separately.
- [x] **Show the first difference.** Break one proposed
  replacement while keeping its answers in range. Run
  both compiled versions and point out the first mismatch.
- [x] **Measure the change.** Check both kernels and native
  objects, count the bytes saved, compare multiple domains
  on both hosts and teach the refactoring in the Guide.

[The photo negative](examples/negative/) compares a loop,
a map and a worker. The original loop has a rule for each
pixel. The other functions agree with that loop wherever
it is defined. Run `make vox-negative JOBS=4` or
[measure the three versions](benchmarks/programs/NEGATIVE.md).

## V52 · Disjoint writes

**Can I give workers separate pieces of one output array?**
Keep the loop that writes a private array and divide its
index space between workers. Return one immutable copy
after they have all finished. Keep the ownership argument
visible even when the last piece is short.

- [x] **Check the call.** Read a complete `Aurox.Scheduler.map`
  from compiler annotations. Bind the calls to the exact
  signature, implementation and native objects. Check the
  actual partition and the wait for all workers.
- [x] **Keep one owner.** Allocate the array inside the
  function. Each worker writes just the current index from
  its lower bound through one before its upper bound. Reject
  gaps, overlaps, aliases, reading a neighbor's output and
  an early return.
- [x] **Relate every write to its value.** For each live
  index prove that exactly one range owns it. Prove a
  write in that range is safe and that the completed array
  has the promised contents, independent of worker order.
  Identify what the argument assumes about memory.
- [x] **Break a boundary.** Show how Vox reports an extra
  iteration and a missing write. Exercise empty input, a
  short last range, uneven work and several worker counts.
  Check every position against a separate calculation.
- [x] **Measure the design.** Run both kernels, compare
  the native objects and measure total time and storage
  on both hosts. Explain when a private array per batch is
  worthwhile and where an ordinary map is cheaper.

[Word boundaries](examples/words/) illustrate a shared read
and disjoint writes. Each range owns a separate part of
one result array. The [proof](vox/translate/templates/slices.in) follows any
cell to publication. Run `make vox-words JOBS=4` or
[compare the three versions](benchmarks/programs/WORDS.md).

## V53 · Range arguments

**Can the caller choose how to split the writes?**
Accept labelled jobs and grain at the boundary of a
parallel fill. Match the behavior of `Scheduler.map`
when a caller supplies a bad setting. Keep the working
code identical for callers that have proved their inputs.

- [x] **Check both bindings.** A schedule may use positive
  literals, labelled parameters or a mixture. Resolve each
  argument against its actual call site and signature. Do
  this with and without a pool.
- [x] **Preserve the order of checks.** Show what happens
  when both arguments are invalid. Identify the first
  failing call, including at length zero. Compare the
  answers with the native implementation.
- [x] **Check every admitted schedule.** Require positive
  settings before calculating ranges. Prove the result at
  every index for all settings permitted by the caller's
  precondition. Keep template proofs usable.
- [x] **Exercise the boundary.** Run through a checked
  interface and an installed package. Compare empty,
  short and uneven batches. Include the largest legal
  grain, bogus arguments and a changed destination.
- [x] **Measure the calls.** Compare fixed and configurable
  settings at identical grains and worker counts on both
  hosts. Include a direct loop. Count the range replies
  and the final immutable copy.

[The temperature mask](examples/heat/) uses a common
predicate with a direct map, an initializer and three
range workers. Run `make vox-heat JOBS=4` or
[compare two ways to set the grain](benchmarks/programs/HEAT.md).

## V54 · Parallel replacement loops

**Can I split a working loop without changing its answers?**
Keep a direct reference in the file and give a parallel
fill `[@@vox.same_as reference]`. Use this to check a real
optimization before taking a timing. Do not call the
reference in the parallel implementation.

- [x] **Capture both loops.** Accept an earlier checked
  direct traversal, including a private fill. Check the
  shapes, types and data bindings in the implementation
  and signature. Never let the reference read the output.
- [x] **Prove agreement.** Compare the worker's value to the
  reference at every live position. Cover empty arrays,
  short ranges and the order of checks for caller settings.
  Include length and unique writes in the result.
- [x] **Keep an open proof useful.** Allow a companion proof
  at one index. Reject weakened comparison targets, missing
  checks, mixed references and a changed call.
- [x] **Explain a disagreement.** Report both answers and
  the range that owns the position. Run both native versions
  when requested and account for temporary storage in the
  replay budget.
- [x] **Try a real replacement.** Exercise fixed settings
  and caller-selected grains in an installed client. Compare
  the objects, outcomes and paired timings against the direct
  program. Include memory and allocation on both platforms.

The [signal example](examples/edges/) keeps each reference
in ordinary OxCaml. The first position in a range may
read a neighbor outside that range on the immutable input.
Each worker writes only its own positions. Run
`make vox-edges JOBS=4` or [compare the results](benchmarks/programs/EDGES.md).

## V55 · Find the first match

**Which reading first crossed the limit?**
A client wants an index it can use, or a reliable answer
that the whole batch was clear. Start with the standard
`Iarray.find_index` call and a Boolean function in OxCaml.

- [x] **Capture the search.** Follow the compiler identity,
  data arguments, element type and predicate, including
  captures and calls. Account for evaluations in their
  actual order. Reject hidden effects and partial calls.
- [x] **Prove the answer.** A hit is in bounds and satisfies
  the predicate. Every earlier position failed the test.
  Absence rules out a hit at every live position. Include
  the empty case, duplicate matches and signed limits.
- [x] **Check the intended test.** Let a programmer specify
  the criterion in ordinary OxCaml. Distinguish a strict
  comparison from a non-strict one. Preserve the criterion
  through an exported signature and a companion proof.
- [x] **Reproduce an error.** Show the first relevant index
  and the modeled and native results. Keep native replay
  optional and bounded. Do not blame a callback the search
  never reaches.
- [x] **Try the installed program.** Check both kernels,
  stale code and changed claims. Measure direct search and
  a batch of independent searches with early, late and
  absent matches. Report the work and memory on both hosts.

[The latency monitor](examples/latency/) checks whether
a request exceeded its budget. The native test makes
27,447 comparisons, including repeated and absent hits.
Run `make vox-latency JOBS=4` or [time two batches](benchmarks/programs/LATENCY.md).

## V56 · Retrieve the first match

**Which item did the search find?**
Sometimes a caller needs the value, with no second array
read. Check a direct `Iarray.find_opt` and connect its answer
to the same first position used by an index search.

- [x] **Read the actual library call.** Capture ordinary
  applications to an immutable array and a checked test.
  Retain the element type, captures and source location.
  Reject a shadowed operator and a changed array identity.
- [x] **Identify the returned element.** Prove a present
  result comes from the first matching position. A missing
  result excludes every hit. Use the same induction as for
  `Iarray.find_index`. Keep the test and extraction in
  the correct order.
- [x] **Share one criterion.** Apply the same Boolean rule
  to both kinds of search. Check the two results even
  with a shared precondition and typed element options.
  Check an authored proof at a single position.
- [x] **Replay a different answer.** Include a case with
  more than one possible match. Check the actual value
  that a native client received. Keep an unproved stronger
  obligation distinct from an observable disagreement.
- [x] **Measure the choice.** Use an installed program
  to compare returning an item with returning its position
  and reading it. Exercise short and empty inputs, repeated
  hits and an absent item. Report elapsed time, CPU,
  allocation and memory on both systems.

[The quote reader](examples/offers/) uses the same
criterion for a position and a price. A separate search
distinguishes an absent quote from an empty queue. Run
`make vox-offers JOBS=4` to check both or [time the two
versions](benchmarks/programs/OFFERS.md).

## V57 · Check a whole batch

**Do all these readings meet the rule?**
Working programs often need one Boolean about the whole
input. Support the two standard short-circuit searches
and give both positive and negative results a meaning.

- [x] **Use both standard calls.** Capture `Iarray.exists`
  and `Iarray.for_all`, their actual callback, the typed
  input and captured values. Reject effects and forms that
  would change the order of evaluation.
- [x] **Prove both directions.** A successful existential
  test supplies a witness. Its failure excludes every
  witness. Universal success covers all items. Failure
  identifies a bad position. Derive these facts from
  the checked search, including the empty input.
- [x] **Name the test in OxCaml.** Check the requested
  Boolean criterion at a live index. Preserve the criterion
  in a checked signature and in a local hand proof. Cover
  optional readings, repeated values and signed limits.
- [x] **Explain a disagreement.** Run each check from
  the beginning. Reproduce a wrong Boolean answer and a
  reached failure on the native program. Never infer an
  observable error from a different local verdict alone.
- [x] **Compare two formulations.** Use the installed
  package to check a realistic batch. Measure two ways
  to validate it on the same inputs. Record work,
  allocation and memory for direct and pooled calls on
  both hosts.

[The frame checker](examples/frames/) checks every
size against the limit or stops at the first invalid
one. The replay distinguishes an empty input from a
zero-size frame. Try `make vox-frames JOBS=4` or
[compare the two formulations](benchmarks/programs/FRAMES.md).

## V58 · A condition on every input

**Can one validation protect the rest of the work?**
Many programs start by checking an entire array. Carry
that fact to each worker. Start with an ordinary named
`Iarray.for_all` precondition on an immutable input.

- [x] **Bind the real precondition.** Require a verified
  universal test over the same input arguments. Check
  types, the signature and dependencies. Reject a
  changed function or a switch to an existential test.
- [x] **Prove the implication.** If the real check succeeds,
  its test holds at every valid position. Instantiate
  this fact at the worker position. Keep the guard
  visible in the conclusion and in a handwritten proof.
- [x] **Use the fact.** Prove a direct and a parallel
  computation that can overflow without the guard.
  Cover empty, repeated, edge and negative inputs.
  Distinguish an invalid input from an invalid worker.
- [x] **Find a weak guard.** Weaken the rule by one unit.
  Reproduce a reached error on an input passing the
  guard. Recheck the entire guard before blaming an
  actual call and exercise bounded native replay.
- [x] **Use an installed build.** Check both kernels and
  stale signatures, compile the unmodified OxCaml and
  compare proof and run costs. Measure validation as
  well as computation on both systems.

[The counter module](examples/counters/) protects a
direct increment and its parallel replacement with
the same universal check. It also unwraps an array
of optional readings under a different rule. Run
`make vox-counters JOBS=4` to check the signature and
the mistake or [measure both callers](benchmarks/programs/COUNTERS.md).

## V59 · A checked entry point

**Can Vox check that my caller really tests the array?**
A precondition is useful. A public function that discharges
it for every call removes that obligation from the next
caller. Check the ordinary branch that validates its input
and returns an optional array.

- [x] **Follow the calls.** Read the validator, the
  guarded function, the actual arguments and both
  branches. Resolve names in the typed tree. Reject a
  different guard, false branch or input.
- [x] **Check the whole operation.** Establish a result
  for every input without requiring the guard at entry.
  On rejection return `None`. On acceptance return the
  checked result wrapped in `Some`. Include empty arrays.
- [x] **Retain the worker result.** Preserve the original
  statement and the input guard. Keep proofs out of the
  executable. Expose the calls and linked statements in
  inspection, the audit and the project report.
- [x] **Break the connection.** Catch a validation on
  another argument, inverted branches, a removed check
  and an implementation whose promise no longer holds.
  Verify the accepted code with both kernels.
- [x] **Run a client.** Try a public interface, native
  test and ordinary caller from the installed package.
  Measure acceptance and rejection separately, including
  proof and execution costs on both hosts.

[The intake module](examples/intake/) exposes two
public functions on arbitrary inputs. Each checks the
condition of its private worker before invoking it.
Run `make vox-intake JOBS=4` to check both paths and
compare 13,237 native calls to list implementations.
[Measure the complete operation](benchmarks/programs/INTAKE.md).

## V60 · Validate before parallel work

**Can the public function start a pool only on acceptance?**
Keep the result check from the direct version when
the worker constructs its output in parallel. Use the
same input for validation and execution.

- [x] **Resolve the parallel call.** Require the actual
  guard, the actual initializer and the original
  arguments. Keep the direct case working.
- [x] **Keep the schedule.** Check the partition and
  publication on the success branch. Rule out failing
  callbacks. The other branch returns `None`.
- [x] **Preserve the promise.** Tie every position
  of the successful answer to the checked worker result.
  Retain the calls and settings in the report.
- [x] **Challenge the result.** Reject a bad predicate,
  an invalid input on the success branch and a worker
  that might fail. Require both kernels.
- [x] **Measure a full call.** Build and run a public
  interface with the installed package. Compare
  validation plus construction on both hosts.

[The telemetry module](examples/telemetry/) checks two
public functions on arbitrary arrays of optional readings.
On acceptance every permitted schedule returns the complete
result in order. On rejection the worker never runs.
Check both with `make vox-telemetry JOBS=4` and [measure
the whole call](benchmarks/programs/TELEMETRY.md).

## V61 · Reuse a pool behind a checked call

**Can the caller supply the pool?**
Keep an immutable input check in the public function.
Pass an existing pool through the true branch only.
Keep the capability out of the validator.

- [x] **Identify the handle.** Match a pool in first
  position on the caller and its worker. Check the
  input identities independently of the pool. Reject
  another capability or a different argument.
- [x] **Follow reuse.** Keep the worker in the checked
  caller and carry the reused schedule into the
  publication result. Preserve the ordinary direct
  and fresh cases.
- [x] **Show the obligation.** State the ownership and
  lifetime assumptions at the public boundary. Keep the
  data check and the pool distinct in the report.
- [x] **Exercise the boundary.** Accept, decline, then
  accept another batch on the same pool. Reject a bad
  handle, an altered call and an unsafe result.
- [x] **Measure reuse.** Compare two verified entry
  points over identical data. Isolate the cost of
  constructing a pool. Include the installed example,
  both kernels and measurements on both hosts.

[The photos library](examples/photos/) passes a pool
through the accepted branch. Every legal execution of
the initializer must publish a negative in pixel order.
The caller owns the pool. Run `make vox-photos JOBS=4` to
test acceptance after a rejection, or [measure fresh
and reused calls](benchmarks/programs/PHOTOS.md).

## V62 · Callers with settings

**Can the caller choose the schedule as well?**
Let the caller pass worker counts and grain sizes
through a checked validation. Preserve the evaluation
order of the actual operations.

- [x] **Follow argument labels.** Read typed calls
  with `~jobs`, `~grain` or both. Resolve each formal
  argument. Keep the pool separate. Refuse changed
  settings or data.
- [x] **Respect branch order.** Validation happens
  first. A rejected input returns `None` even if a
  scheduling argument is invalid.
- [x] **Check the selected operation.** After acceptance
  preserve the initializer's validation exceptions.
  With valid settings retain every checked result
  and publication for every allowed schedule.
- [x] **Show both obligations.** Explain settings at
  the public call and in the audit. Exercise one or
  both labels, fresh workers and a reused pool.
- [x] **Run and measure.** Check an installed example
  through both kernels. Reproduce both invalid settings
  and an incorrect worker. Time the complete calls on
  both hosts.

[The ticket module](examples/tickets/) checks a whole
batch before it uses either scheduling argument. A
legal schedule publishes the updated tickets in order.
Try `make vox-tickets JOBS=4` or [time two chunk sizes](benchmarks/programs/TICKETS.md).

## V63 · Check part of an existing file

**Can I verify a function without rewriting the rest of the file?**
Keep ordinary logging, I/O and a main program in the
same source. Give the reader explicit roots. Verify
their dependencies and show the part left outside.

- [x] **Select the functions.** Identify an explicit
  source selection and follow references to earlier
  helpers with the compiler's binding identities.
  Keep whole-file checking as the default.
- [x] **Keep every obligation.** Include the functions
  named by contracts and all selected bodies. Reject
  a dependency the model cannot handle. Never infer
  a proof for a call from its type.
- [x] **Explain coverage.** Print the requested roots,
  dependencies and omissions. Tie those facts to the
  verified source and native object. Distinguish
  program effects from verified behavior.
- [x] **Test the boundary.** Break a selected helper,
  change a root and try a hidden annotation. Check
  the unverified main program never runs during
  checking. Exercise both kernels and fresh replay.
- [x] **Ship a runnable example.** Link the checked
  object containing the original caller. Run it as
  an ordinary executable, time both hosts and show
  how to check another file in the Guide.

[The radio](examples/radio/) selects a function and its
helpers inside an executable file. The summary names the
printer and the initializer outside the proof. Try
`make vox-radio JOBS=4` or [measure both inputs](benchmarks/programs/RADIO.md).

## V64 · Check part of a library

**Can I publish a checked function alongside ordinary I/O?**
Keep the original interface. Select a function in the
implementation and put its contract in the signature.
Keep every obligation and report every unchecked export.

- [x] **Read both typed files.** Resolve the selection
  against the implementation. Include helpers named
  by the interface. Preserve compiled signature identity
  and the type checks on every selected export.
- [x] **Respect the boundary.** List every unchecked
  public value with its signature location. Distinguish
  exported functions, private helpers and omitted code.
  Reject markers on excluded declarations.
- [x] **Protect callers.** Allow a second checked module
  to use the selected export under its verified contract.
  Reject calls to uncovered exports, even when their
  types alone would be supported.
- [x] **Exercise replay.** Change an unchecked export,
  a contract and an interface. Reject stale or misleading
  evidence and check the compiled client on both systems.
- [x] **Teach gradual adoption.** Build and run an ordinary
  client of the same library, then time verified calls.
  Show how to read the report in the Guide.

[The player](examples/cinema/) verifies a call across
an interface that still exports two unverified functions.
Try `make vox-cinema JOBS=4` or [measure the two kinds
of request](benchmarks/programs/CINEMA.md).

## V65 · Keep a promised result

**Can a build catch a missing guarantee?**
An edit can remove an annotation while leaving the code
safe. Let a reviewer require a named public contract
when checking a file or project.

- [x] **State the expectation.** Accept a qualified
  function name and ordinary contract clauses on
  `vox check`. Let a caller require several public
  promises in one check.
- [x] **Use audited facts.** Inspect the effective
  clauses and claims on each verified function.
  Refuse an excluded or private binding, an unrelated
  law or a proof of safety alone.
- [x] **Keep the domain.** Catch an added or changed
  precondition as well as a dropped or replaced
  postcondition. State what still needs review when
  the same predicate name has a different body.
- [x] **Check every route.** Test a single unit, an
  imported contract and a project on fresh and reused
  evidence. Make the missing guarantee visible in
  text and JSON. Retain normal failures from the prover.
- [x] **Teach the regression.** Check a successful change
  and an accidental weakening in a complete example.
  Measure build and native cost on both hosts. Explain
  which command a team can use in CI.

[The shipping example](examples/postage/) requires a
named result rule and a property on the caller. The check
detects a missing promise even when coverage stays at five
out of five. Run `make vox-postage JOBS=4` or [time both
workloads](benchmarks/programs/POSTAGE.md).

## V66 · Review a change to a predicate

**Can I tell when the promise itself has changed?**
A named condition can become weaker without changing
its name. Give reviewers a way to recognize a change to
the actual condition or one of its dependencies.

- [x] **Start with the checked terms.** Identify a public
  contract and the typed definitions of its predicates
  in the captured module. Include the domain, arguments
  and result type. Report what the comparison covers.
- [x] **Include the helpers.** Follow calls by compiler
  identity and keep the order of arguments, cases and
  operations. Cover supported transitive dependencies
  and diagnose unsupported ones.
- [x] **Keep routine edits quiet.** Moving a definition,
  changing a comment or implementing the same API with
  a different algorithm should not change an independent
  result predicate. Exercise all three edits.
- [x] **Reject a weaker rule.** Change one comparison,
  return true unconditionally and alter an indirect
  helper. Show the change both before and after local
  proof reuse. Offer a command a reviewer can repeat.
- [x] **Explain the decision.** Show how to record the
  reviewed predicate, examine a change and accept a new
  version deliberately. Measure both hosts and describe
  why a change report cannot prove logical equivalence.

[The ticket example](examples/fares/) keeps its rule's
name while an adult rides for free. Run
`make vox-fares JOBS=4` to see the review refuse it, or
[measure the review](benchmarks/programs/FARES.md).

## V67 · Follow a promise through the project

**Which callers relied on the rule I just changed?**
Today a checked caller uses one library and that library
stands alone. A real program has layers. Prove each module
once and let its callers rely on what it promises.

- [x] **Accept a real graph.** Let a module use several
  checked modules, each with its own dependencies. Check
  them in dependency order, share one proof of a common
  library and report a cycle with the files that form it.
- [x] **Compose the proofs.** Check a caller against the
  contract of each library, with the implementation left
  abstract. Show that a private change to the library
  leaves its callers' proofs alone and a changed contract
  does not.
- [x] **Keep promises across layers.** Accept `--expect`
  and `--review` for a module at any depth. List every
  caller that depends on a changed rule.
- [x] **Catch a realistic mistake.** Weaken a pricing rule
  in the bottom module and show the failure in a checkout
  two layers above it. Repair it and check the whole
  project again.
- [x] **Measure the project.** On both hosts, time a first
  build, a private edit to the bottom module and a changed
  contract. Check independent modules in parallel and
  compare the result with a single job.

[Measure the project](benchmarks/programs/LAYERS.md) shows that a
private edit saves the callers' kernel runs but little waiting.

**What a caller sees.** Each library gets a small generated
interface. It has the library's predicates, the functions with
no result rule and one rule for each function that has
`[@@vox.ensures]`. The library proves that its own function
keeps the rule. The caller is a theorem about any function that
does. Vox reads the statements the kernels print and accepts
only the rules of the libraries a function calls.

A different algorithm at the bottom changes no AnTT above it. A
bottom rule weakened to `true` still has a proof of its own, and
the middle module is refused.

**One answer, in range.** Vox already proves that a function
establishes its own result rule. The checked form of a program
also records that it has exactly one result.
[Promise](vox/translate/templates/promise.in) combines the two once, for every checked
function. Two calls with the same arguments share their answer,
even with the implementation hidden. Whole-array traversals stay
visible to callers.

**The boundary.** The definitions of predicates belong to the
interface, so changing one affects its callers. A function with
no result rule has nothing to promise, so callers see its
definition and depend on it. OxCaml may inline a library, so a
private edit still compiles every caller again. A library of
pure data keeps the older protocol, with one library and no
dependencies of its own. The step from the separate theorems to
one theorem about the whole program is an argument about the
construction. The kernels do not check it as one term.

## Vox in its own language

**Why does a verifier for OxCaml need Python?**
It doesn't. Vox is now one OxCaml program, and Rox one Rust program.
They share the core of the editor extension, formats and test cases
as data, and use the same names for the same jobs. Rox's COMMON.md
lists them.

Each part of the proof code moved the same way. Write it in OxCaml,
run both versions on the same inputs, require the same bytes, then
delete the Python. A difference was a bug in one of them, and three
were in the Python.

- [x] **Solve the arithmetic.** The [solver](vox/solver/linear.mli) agrees
  on 1,011 systems from the checkout and 6,000 random ones.
- [x] **Translate to AnTT.** The [translation](vox/translate/) has no global
  state. It agrees on all 72 examples and about 310,000 damaged
  programs, with the same errors.
- [x] **Run the build.** The [store and builds](vox/build/), the
  [kernels](vox/kernels/), the [reports](vox/report/) and the
  [command](vox/command/) agree on 1,755 commands from the examples.
- [x] **Move the reviewed proofs.** [The suite](vox/suite/) proves the same
  163 claims and refuses the same changed programs.
- [x] **Move the tests and tools.** Each example has a [test](examples/first/test.t)
  that a reader can run by hand. [One program](vox/dev/) checks the Guide,
  makes the download page and assembles the image with AnTT.
- [ ] **Ship it.** There is one VSIX for each kind of computer, without
  an interpreter. Install it on an empty machine on macOS and Linux.
- [ ] **Measure it.** Repeat the checkout timings on both hosts,
  with one job and with many.

Some things went away with the old driver, because nothing else used
them: `vox prove` on a folder with a separate specification,
`vox prove --recall`, the evidence bundles of the reviewed proofs, the
driver inside the Aurox package and `vox typesec` in a terminal. Vox
0.7.2 still has them.

## V68 · More everyday OxCaml

**Can I keep the accumulator and the equality I wrote?**
Remove the rewrites that programmers meet most often.

- [x] **Fold into more types.** Accept Boolean, option and
  immutable record accumulators with the invariants that
  integer folds have now. [Summarize a day](GUIDE.md#can-i-summarize-a-day-in-one-pass)
  with all three.
- [x] **Compare more values.** Support structural equality
  on immutable data with supported fields. Keep refusing
  functions and mutable values, and say why.
- [x] **Read text.** Give string length, indexing and
  equality a model that matches the native bytes. Prove a
  small validator before adding any library functions.
  [Is this a name?](GUIDE.md#is-this-a-name) does. Match on
  characters, strings and integers. Two strings can be compared
  with `=`, and [joined](GUIDE.md#put-two-strings-together) with `^`, but
  not put in order. A proof covers strings of every length up to
  `max_int`, although a computer can only hold much shorter ones. To
  use that limit without `[@@vox.requires]` is still open.
- [ ] **Start from existing programs.** Choose the cases
  from real files that Vox refuses, and record each
  refusal and rewrite before adding the feature.
  The list below has them. [What is left after a
  division?](GUIDE.md#what-is-left-after-a-division) uses the first five,
  [Where is that square?](GUIDE.md#where-is-that-square) multiplies, and
  [the kitchen](GUIDE.md#what-was-wrong-with-that-order) returns results.
  [The badges](GUIDE.md#what-goes-on-the-badge) keep strings in records.
- [ ] **Check the native meaning.** Compare every new
  operation with the compiled program at its boundaries,
  and measure the proofs on both hosts. The comparison
  is [a unit test](vox/translate/test/native_meaning.ml) now, with
  26,460 operations on this machine. The timings are missing.

The move made three more limits plain.

- [x] **Match on a pair.** Follow the code into tuples, options
  and lists when choosing the automatic cases.
- [x] **Share a name.** Accept a type and a function with
  the same name, also in a library.
- [x] **Import a type.** Use a data type from another
  module's interface, with the functions on it.
  [Two files share an account](GUIDE.md#can-two-files-share-a-type).
- [x] **Mix fields.** Prove facts about integers in a record
  that also has a choice, and take both apart with patterns.
  [A traffic light counts down](GUIDE.md#can-a-record-mix-a-choice-with-a-number).
- [x] **Nest them.** Put options and records into records, and
  return tuples, next to machine arithmetic.
  [A receipt adds up](GUIDE.md#can-records-options-and-choices-nest).
- [x] **Match on constants inside patterns.** Accept `0, _`
  and `{ size = 0 | 1; _ }`.
- [x] **Keep my names.** Accept a prime in a name. Refuse only
  the names that the proof itself uses, and say so.

The refusals come from ordinary snippets and from the functions
of the standard library, tried one at a time.

| Refused | Until then, write | Now |
| --- | --- | --- |
| `let limit = 100`, also from a library | the number at each use | Accepted |
| `type size = int`, and types joined with `and` | `int`, and one type after another | Accepted |
| `n mod 60` | `n - n / 60 * 60` | Accepted, for a positive divisor |
| Labels other than `~jobs` and `~grain` | positions | Accepted |
| `Int.equal`, `Int.compare`, `Char.equal`, `Bool.equal` | `=` and `compare` | Accepted |
| `a * b`, when both vary | a table, or repeated addition | Accepted |
| `result`, and types with parameters next to integers | a type of your own | Accepted |
| Recursion on integers, with a proof that it ends | a fold over an array | Accepted |
| Recursion on a list or a tree next to integers | a fold over an array | Accepted |
| Arrays, strings and characters inside a declared type | separate arguments | Accepted |
| A string constant as a value | a match where it is used | Accepted, up to 256 bytes |
| `a ^ b` and `String.cat` | nothing | Accepted |
| `String.sub`, `starts_with` and `ends_with` | nothing | Accepted |
| `String.map`, `mapi` and `init`, and loops that make an array | a claim about each element | Accepted. A promise about each element needs a function with only the loop |
| What such a loop makes, in another function's claim | a claim about each element | Accepted, except from parallel work, a library, or a `requires` about each element |
| `Iarray.exists`, `for_all`, `find_index`, `find_opt`, `fold_left` and those of `String`, inside another expression or a claim | a function with only the search | Accepted, unless they use a function that is passed in |
| `String.make`, `contains` and `index_opt` | `String.init` and `exists` with a function | Accepted, `make` only with the length of an array or a string. What `index_opt` returns is in the string and has the character. That it is the first such place isn't known |
| `String.concat` | nothing, if there is enough memory, as for `a ^ b` | Accepted |
| That two strings made in different ways are equal, as in `"" ^ s = s` | a claim about each character | Accepted for `^` and `String.sub` |
| `Option.map`, `Result.bind` and the like | a match | Accepted |
| `List.fold_left`, `map`, `filter` and fifteen more | a function that calls itself | Accepted |
| A function inside a function, also a recursive one | a top-level one | Accepted |
| `raise`, `failwith`, `invalid_arg` as a value | an option | Accepted, where nothing gets there |
| Optional parameters | an option | Accepted |
| `unit`, as in `Error ()` | a type of your own | Accepted |
| A type of your own next to calls into an arithmetic library | integers | Accepted |
| `land`, `lsl` and `asr` | arithmetic | Accepted, with a constant such as `n land 7` |
| `lor`, `lxor`, `lsr`, `Char.chr` | a table or arithmetic | Open |
| `compare` on integers and characters | `Int.compare` | Accepted |
| Functions that need each other | one function | Accepted, if at most one calls itself or their types agree |
| A list of itself in a type, as in `Node of bool * tree list` | a list type of its own | Accepted, also with integer arithmetic |
| Types joined with `and` that need each other | one type | Accepted, also with integer arithmetic |
| Submodules | a file for each | Accepted, also in a signature |
| An abstract type in a signature | a public type | Accepted, without a rule for all of its values |
| `while`, `for` and references in general code | the loops of the Guide | Accepted, for references that stay inside |
| Floating point | integers | Open |
| A negative divisor | divide the opposite | Accepted, for a constant |

AnTT refuses a type that contains a list of itself, but it accepts
types in one `mutual` block. So `tree list` becomes a type of its own
there, with the two constructors of a list. A function that calls itself
inside `List.for_all` becomes two functions in a `mutual` block, and so
does its proof. Types joined with `and` share a block in the same way.
Sums and sizes of such trees work the same way, with their contracts
in one `mutual` block.

A property can use the ones before it. AnTT rewrites with them, from
left to right, unless that would never end. So the proof that a small
compiler is right needs one property about `@`, and no proof by hand.
A property can also have a condition, as in `if sorted l then sorted
(insert x l) else true`. A sort is proved that way. All of this works on
plain data and next to integer arithmetic. The second prover looks for
the arguments of an earlier property among the calls on its path.

## V69 · Review in the editor

**Can I read and accept a changed rule where I edit it?**
Bring the V66 review into VS Code.

- [ ] **Show the whole promise.** Open the predicates,
  helpers and types behind a contract from its name.
- [ ] **Show what changed.** Compare the current
  definitions with the reviewed version and open each
  difference at its source.
- [x] **Accept it deliberately.** Record a new review only
  on request, in a file the project can commit and CI can
  check with the same command, `vox check --approved FILE`.
- [ ] **Name the callers.** List the modules from V67 that
  depend on the rule before the reviewer accepts it.
- [ ] **Try it as a new user.** Repeat the exercise from an
  installed extension on Intel and Apple Silicon.

## V70 · Follow one assertion

**Active, 1 January 2027.** Start with [three assertions](DESIGN.md#from-a-test-to-a-proof).
The first product is a local comparison that anyone can repeat. Keep the
two checks about a test separate from the proof of the function.

### Replay the starting point

Use the [checkout setup](#start-here-today) and configured kernels.
These existing tests include the original programs, changes that must
fail and the repairs. They exercise today's checker without a Den.

```sh
make vox-arithmetic vox-fares vox-seats vox-filter JOBS=4
vox check examples/arithmetic/window.ml
vox check examples/arithmetic/share.ml
vox model examples/arithmetic/share.ml --goal indivisible
```

Read [the three lines](examples/arithmetic/tests/native.ml#L22-L24)
beside the output. Expect a companion proof for `indivisible`, an
automatic property for `byte`, and only safety for `clamp`. Try extracting
the third assertion by hand in a temporary copy. This is the first
experiment the proposed automatic extraction must reproduce.

```sh
(
  set -e
  work=$(mktemp -d)
  cp examples/arithmetic/window.ml "$work/window.ml"
  cd "$work"
  cat >> window.ml <<'EOF'

let exact x = clamp x = min 255 (max 0 x) [@@vox.check]
EOF
  vox check window.ml --only exact
  sed 's/^let clamp x = .*/let clamp (x : int) = 0/' window.ml > zero.ml
  vox check zero.ml --only byte
  vox diagnose zero.ml --run
)
```

The last command should exit with 1. The acceptance test must show a proof
of the new property on the original, a surviving range proof on the
changed file and a native counterexample to equality there. A proof of
`exact` uses the implementation. To decide
whether *range alone* suffices, use an arbitrary result in its place.

### Bind the answers

- [x] **Capture privately with Rox and Rat.** A synthetic test has two
  assertions about one call, `clamp 12 10`. Bind both to the same upper
  bound. Capture a negative input in a separate snapshot. Compare the
  three forward lookups, the two reverse lookups and a miss. Count
  matches by identity even when the readers return different orders.
- [ ] **Check five named claims with Vox.** Use
  [the existing request and replay protocol](vox/command/test/claims.t).
  Check the contract, `valid 12 10`, `not (valid (-1) 10)`, and the two
  implications below as separate properties. Share admission only for
  identical inputs under the same requirement. For the excluded input
  stop after proving the negation. Save raw answers and replay into a
  second new folder. Require identical files and the expected verdict
  for each selector, including the deliberately false implication.

  ```ocaml
  let bound result = not (bounded 12 10 result) || result <= 10 [@@vox.check]
  let exact result = not (bounded 12 10 result) || result = 10 [@@vox.check]
  ```

- [ ] **Check the correspondence.** Starting with a separately reviewed
  inventory of assertions, reconstruct the typed call, argument order,
  path guard, predicate and assertion independently of the proposed
  helper. Compare the expected goals with the selected statements.
  Refuse a helper about the wrong assertion even if both kernels accept
  it. Keep the mapping review, rule approval and native test result
  independent. Use the [binding rules](ARCHITECTURE.md#proof-lineage).
- [ ] **Break it.** Return zero everywhere. The bound still holds and
  the equality test fails. Strengthen the rule to `result = min x maximum`
  on the original program. Both positive assertions should follow and
  the negative one should remain excluded. Remove the equality row, swap
  selectors, change an argument, duplicate a link, supply evidence from
  the other snapshot and change an imported predicate. Each must prevent
  credit for the affected case and name the reason.
- [ ] **Test in Vox.** Put the comparison in the command tests using
  the arithmetic example above. Add the guarded [`Rate.undo` test](examples/contracts/tests/native.ml)
  and the two [fare assertions](examples/fares/tests/native.ml). Report
  every assertion in scope, including unsupported ones. Run as part of
  `make vox-test` without the private readers. Exchange the same inputs
  and expected outcomes with Rat and Rox for their integration tests.

**Record, 1 January.** The private readers agreed on six queries. The
positive reverse lookup found two distinct assertions, the negative one
found one and the miss returned none. The file comparison rejected a
swapped reply, a wrong snapshot digest and even two matching replies
that both omitted the equality. Rat checked the three proposed bindings
against the inventory. The snapshots have zero observations.
All three admission and all three implication answers in the draft are
unknown. The table in the design is the expected reasoning. No proof,
approval or public release follows from these lookups.

## V71 · Derive a missing fact

Use V70 to detect a weakened result. Count failed attempts against
[one budget](ROADMAP.md#4-one-search-with-one-budget).

- [ ] **Propose a property.** Recover the equality in the arithmetic test
  and the expected fare from typed bindings, without copying the function
  under test into its own specification. Show a distinguishing input and
  the candidate as an editable diff. Preserve the guard around `Rate.undo`.
  A literal example alone can suggest several rules. Never approve one.
- [ ] **Find a helper.** Mask `still_below` in [seats](examples/seats/test.t)
  and the check on `in_turn` in [filter](examples/filter/test.t). Today's
  tests record V302. Save the first open goal and derive guarded candidates
  from its calls. Reuse [the interpreter and samples](vox/translate/guesses.ml).
  Discard a candidate only on a real disproof or a reported search limit.
  Cache attempts by goal, premises, relevant definitions and remaining work.
- [ ] **Check the original.** Recover both proofs with the helpers hidden.
  Keep the wrong-side insertion and missing `Flip` counterexamples. Verify
  that rejecting a false candidate never blames the program. Force V402
  on a small budget. Compare the original statements and dependencies.
- [ ] **Measure the gain.** Freeze the input list, original outcomes and
  budgets before tuning. Include the [opam sample](ROADMAP.md#3-measure-on-code-we-didnt-write)
  as a separate holdout. Compare automatic proofs, remaining open cases,
  work, wall time, allocations and peak memory at one and eight jobs.
  Interleave builds and report minima, medians and paired ratios. Require
  the same chosen evidence across job counts and no lost proofs at matched
  work. Keep trials and counterexamples out of proof counts.

## V72 · Finish one case

- [ ] **Let a person try the same helper.** With inference off, select
  the `Not` case of `correct`. Show the stack, induction hypothesis,
  failed rewrite and wanted equation. Try `in_turn` without saving.
  A wrong equation gets its own counterexample. Saving the right one
  closes the original goal and leaves its public rule digest unchanged.
- [ ] **Ask for just the remaining term.** Split the interval in
  [`indivisible`](examples/arithmetic/share.antt) at zero. Leave one
  branch for the author in a draft and prove the other. Match the
  checked whole goal of the existing proof. Count authored lines and
  branches before and after. Preserve a neighboring law, reject a hole,
  added premise, stale case or dependency cycle. Require an independent
  [audit of the full statement](ROADMAP.md#5-trust-less) before reuse.
- [ ] **Explain the proof.** Terminal and editor show which facts the
  final term uses, who supplied each step where known, and which
  assumptions remain. A change to a proof body requires replay. A change
  to the promise also reopens review. Neither path writes an approval.

## V73 · Keep the history

- [ ] **Rehearse privately with Rat and Rox.** Follow a fare assertion
  to the client and library, and back. Show who owes each premise.
  Change the fare and rule together. A new proof can pass while V306
  rejects the change. Display the lost assertion alongside the new proof.
- [ ] **Compare revisions.** In a private Den, import the same observation
  twice, change the compiler, interrupt replay, recover, withdraw and
  replay again. Keep the gap and distinguish first observed, kept, lost,
  restored and unknown. One gain must never hide a loss. An incomplete
  inventory has no coverage percentage.
- [ ] **Compare readers.** Require the same direct links, reasons and
  unresolved cases in Rat, the Rox editor and the Den. A private peer
  must contribute no public name, count or inferred connection. Publication
  is a separate decision.

## Trust less

This runs alongside the milestones above. The kernels
check the generated AnTT. They do not check that it means
what the OxCaml program means. Write down each step of
that translation, shrink the code that performs it, and
check a step independently wherever a second reading of
the typed tree can be compared with the first.

- [x] **Run the resolved program.** Compare it with the
  compiler's program on boundary inputs before each proof
  about machine integers.
- [ ] **Run the AnTT program.** Compare what AnTT computes
  for the same inputs.
- [ ] **Do the same for plain data.**
