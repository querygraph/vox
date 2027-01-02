# Implementation notes

[Vox](VERIFIED_OXCAML.md) describes the verifier
for the OxCaml implementation, starting with the range arithmetic in
[`Parallel`](lib/parallel.ml). The [current scheduler proof](proofs/Scheduler.lean)
covers its mathematical model. The implementation below is unchanged.

The design follows slean's separate term store, checker, build scheduling and reference oracle. Leanox uses the mathematical content of the export as its interchange format. It currently has no Lean C ABI.

| slean area | Leanox implementation | Status |
| --- | --- | --- |
| slean-term | `lib/term.ml`, `lib/level.ml` | Shared expression DAG, universe substitution, closed instantiation and abstraction |
| slean-export, slean-ndjson | `lib/record.ml`, `lib/record_stream.ml`, `lib/reader.ml`, `lib/export_store.ml`, `lib/export.ml`, `lib/emit.ml` | Format 3.x reader, sparse references, typed applications and binders and parallel 3.1 writer |
| slean-olean | `lib/compact.ml`, `lib/olean_decode.ml`, `lib/olean.ml`, `lib/olean_extensions.ml`, `lib/imports.ml` | Read compacted module parts, decode kernel declarations and order their dependencies |
| slean-olean, slean-term | `lib/compact_write.ml`, `lib/lean_hash.ml`, `lib/olean_encode.ml`, `lib/olean_write.ml` | Encode ordinary and multipart binary modules and validate the staged output |
| slean-kernel (nbe) | `lib/nbe.ml`, `lib/store_recursor.ml`, `lib/store.ml`, `lib/ints.ml`, `lib/int_table.ml`, `lib/memo_cache.ml` | Evaluation kernel for definitions, theorems, opaque constants and axioms. See The evaluation kernel |
| slean-kernel (tc) | `lib/type_checker.ml`, `lib/kernel.ml`, `lib/inductive.ml`, `lib/recursor.ml`, `lib/quotient.ml`, `lib/primitive.ml`, `lib/natural.ml` | Substitution checker for inductive blocks, quotients and the elaborator; parallel declaration scheduling; reconstruction of eliminators |
| slean-parser, slean-elab | `lib/lexer.mll`, `lib/parser.ml`, `lib/scope.ml`, `lib/section.ml`, `lib/application.ml`, `lib/native.ml` | Bidirectional elaboration, universe constraints, binder inference, class search, projections and inductive groups |
| slean-elab | `lib/decl_name_gen.ml`, `lib/auto_bound.ml` | Generate names from elaborated signatures and infer omitted binder types and universes |
| slean-tactic | `lib/derive.ml`, `lib/derive_beq.ml`, `lib/derive_unary.ml` | Derive defaults, equality tests and laws, printers and hash functions |
| slean-elab-do | `lib/parser.ml`, `lib/do_notation.ml` | Ordered actions, nested lifts, binding patterns and early returns |
| slean-meta | `lib/constraints.ml`, `lib/class_info.ml`, `lib/synth_instance.ml` | First-order constraints, class outputs, prerequisite ordering and backtracking |
| slean-meta-match, slean-tactic | `lib/matcher.ml`, `lib/match_pattern.ml`, `lib/unify.ml`, `lib/tactic.ml`, `lib/simp_index.ml` | Pattern compilation, structural recursion, case analysis, induction, indexed simplification and equality transport |
| slean-frontend | `bin/frontend.ml`, `bridge/Frontend.lean` | Reference bootstrap via Lean's frontend and exporter |
| slean-build | `lib/parallel.ml`, `lib/project.ml`, `lib/native.ml`, `lib/reads.ml`, `lib/incremental.ml` | Source import graph, parallel declaration layers and in-process incremental checking |
| slean-compiler, slean-compiler-ir | `lib/lower.ml`, `lib/specialize.ml`, `lib/codegen.ml`, `bin/compiler.ml` | Erasure, direct applications, recursor specialization and parallel OxCaml object compilation |
| slean-ir | `lib/lean_ir.ml`, `lib/lean_abi.ml`, `lib/lean_layout.ml`, `lib/lean_ir_encode.ml` | Generate interpreter code, read boxed function signatures and encode Lean compiler metadata |
| slean-rt | `runtime/runtime.ml`, `runtime/pretty.ml`, `lib/hash64.ml`, `runtime/driver.ml`, `runtime/bindings.ml` | Shared data, closures, arithmetic, formatting and hashing with a JSON driver or typed OCaml bindings |
| slean-oracle | `test/dune`, `proofs/` | Reference source checking and independent replay |

## Vox

Vox is one OxCaml program. Its parts are libraries that depend only on
those above them in this table.

| Folder | Job |
| --- | --- |
| [system](vox/system/) | Run other programs, take turns while they run, and hash files |
| [solver](vox/solver/) | Find arithmetic certificates, for the kernels to check |
| [reader](vox/reader/) | Read the compiler's typed tree into a small language |
| [translate](vox/translate/) | Turn that language into AnTT, with its proofs, and find counterexamples |
| [kernels](vox/kernels/) | Send files to both AnTT kernels and read what they say |
| [build](vox/build/) | Compile privately, keep results, and check a project |
| [report](vox/report/) | Say what was proved, by what and about which bytes |
| [command](vox/command/) | The `vox` command, the editor's worker and the language server |

Two more programs are for developers of Vox. The [suite](vox/suite/) checks
the reviewed proofs about Aurox and TypeSec. [dev](vox/dev/) checks the Guide
and its reading editions, makes the download page and assembles the image
with AnTT.

Several checks can overlap in one process. The compiler's library keeps
state between calls, so [Tasks](vox/system/tasks.mli) lets one piece of
work run OCaml at a time, and gives way only while it waits for a
compiler or a prover.

### Proof lineage

**Implemented in Vox.** [`vox claims`](vox/command/claims.ml) takes an
`engine-request-1` with a target and named questions. Each selects one
unit, file and symbol. Vox derives the kind from the source, rejects a
different requested kind and checks each selection in a temporary store.
[`engine-claims-1`](vox/command/test/claims.t) includes the inputs
(including absent companions), tools, statement, premises, native
verdict and any checked AnTT statements or counterexample. Replay
recomputes and compares the whole answer folder. Check the per-question
verdict and replay status. The process exit summarizes the request.

[`verdicts-1`](vox/command/verdicts.ml) inventories functions.
[`Functions`](vox/report/functions.ml) distinguishes an author's term
from generated code and records selected `using` relationships. Neither
is a history of tests. A kernel's count of dependencies cannot identify
which helper discharged a particular obligation.

**Private integration with Rat and Rox.** Rox captures a committed
`rox-lineage-map-1` as a `rat-history-store-1` snapshot. The store can
contain whole source files. A trusted caller supplies its digest
independently. Rat's offline `rat-history-1` response has direct
`matches` and grouped `entries`. The latter include sibling targets
of the selected assertions. Match by store and link digests, never
by array position. A source marker, digest or mapping alone supplies
neither a proof nor an approval. No reader needs to run project code.

**Proposed binding for [V70](VERIFIED_OXCAML.md#v70--follow-one-assertion).**
Keep a separate record alongside the immutable snapshot. Start from an
independent inventory, including untouched, omitted and unmapped assertions.
For each link and typed input bind the source spans, request and raw report
digests, target, settings, tools, rule, assumptions and artifacts. Select
each question uniquely by name, kind and ordered units, then check its
symbol, statement and inputs. Record the polarity of each question.
An answer to `not (valid x m)` has the opposite meaning to an answer
to `valid x m`.

| Field in the proposed record | Evidence needed |
| --- | --- |
| Implementation | Matching contract or property proved in a fresh or independently replayed check under the required configuration |
| `input_admission` | `admitted` on checked membership, `excluded` on checked nonmembership, otherwise `unknown` |
| `assertion_entailment` | `entailed` on the checked implication, `not_entailed` on a checked permitted result violating the assertion, `not_applicable` on exclusion, otherwise `unknown` |

Credit a case only with a verified correspondence, a current implementation
proof, admission and entailment under the same semantics. Show outstanding
assumptions and review status separately. Failure to find a proof supplies
no witness. A changed, missing, duplicated or ambiguous binding leaves
current support unconfirmed. Keep prior observations available for
comparison. Never read expected test outcomes as observations. These
checks do not change the package report, proof kernel or native runtime.

### Verify a function in VS Code

The [editor](editors/vscode/README.md) calls `vox functions`
with the visible UTF-8 buffer on standard input. OxCaml's
parser returns the SHA-256 digest and byte ranges of top-level
functions. The editor converts these to UTF-16 positions. Parsing
does not evaluate the source or start any proof.

A command takes a private snapshot of the module and adjacent
inputs, including unsaved changes. It runs `vox check --only`
in extension storage. [Selection](vox/reader/focus.ml) starts from a
typed binding and follows compiler identities and named contract
dependencies. A temporary selection has its own cache identity.
The whole module still goes through the native compiler.

The [report reader](editors/vscode/protocol.ts) checks the
selection, source digests, direct claims, both AnTT kernels and
the empty axiom list. The editor distinguishes safety from a result
contract and lists the bindings outside the proof. Everything that is
not about OxCaml is in a [core](editors/vscode/README.md#the-code) shared
with Rox, and an [adapter](editors/vscode/language.ts) connects the two. The
worker adds the digest of a public function's rule to its proof. The
editor compares it with the approved one. The core discards
stale results and checks the generated file's digest before
opening it. Normal checks use local tools. The optional SSH
transport is a machine setting. It sends a proof archive to a
trusted host and never reads commands from a project file.

A selected proof runs in a [single editor session](vox/command/editor.ml).
One worker serializes requests. A hit on a complete build checks
its inputs, toolchain and saved evidence. A different source gets
a fresh typed snapshot. The reader key covers its own inputs, the
compiler and the libraries.

The session shares [kernel runs](#local-module-builds) with the
command line. When an edit leaves the generated AnTT, the claims,
the tools and the policy unchanged, stage the same files and the
original log. Vox repeats the statement and dependency checks,
writes the new native objects and audits the new evidence before
showing a result. `replaySource` reports the build that ran the
kernels. The new build has its own key. A failed or cancelled
request leaves nothing for a later one to reuse.

The [AnTT driver](vox/kernels/antt.sh) overlaps independent controls with
positive elaboration within the requested job budget. Each group has
a private cache, separate output and an exit status. It waits for
all groups and reads diagnostics in the same order as the serial
driver. Both kernel results and every expected rejection are required.

The [packager](editors/vscode/build.ts) puts `vox` for one computer and the
checker image into a VSIX with fixed order, permissions and dates.

### Use the switch already on the machine

[Check Setup](vox/command/setup.ml) tests exactly the two sides of a
file check. `vox doctor --editor` compiles bytecode with the
compiler libraries and a separate native object. It also runs
a fixed AnTT judgement through the regular checker, controls
and statement audit. Both tests use private directories and
report errors independently. No proof result for an open
file can come from setup.

A private editor worker can opt into progress messages. The
ordinary one-request, one-response protocol stays unchanged
until `vox editor --progress` selects it. Emit a single phase
name when starting a step, keep the request pending and accept
only a separate final report. Cancellation retires the worker,
including any updates still in flight.

Only a file that uses Aurox needs its parallel runtime. Build the
wrapper and scheduler from the captured sources with the same logical
source root and flags that Dune uses. The [comparison](vox/build/test/)
checks fourteen object, interface and annotation files byte for byte,
then asks both readers to interpret Parallel and Scheduler, including
both signatures.
This keeps the quick path tied to the normal native library.

### Use the offline AnTT image

The [packaging tools](tools/portable/README.md) archive the existing
Linux x86-64 frontend, kernel binary and Git library. The image contains
no native application code. On Apple Silicon the editor process and
OxCaml run natively, and Docker provides x86-64 emulation. An explicit
machine configuration can still choose a separate installation or SSH.
The [local image path](vox/kernels/check.ml) rejects a remote Docker endpoint.

A warm check hashes the archive without contacting Docker. A fresh
check reads the pinned Git archive inside the image, sends the usual
bundle and requires the executable hashes emitted during replay to
agree with the pins. Loading the image uses checked bytes on stdin.
The runner validates the actual layer and configuration and selects
its immutable image ID. Docker starts one unprivileged, read-only
container per command and removes it afterwards. The checker sees
the proof inputs through stdin and a writable temporary filesystem.
The release checks compare the VSIX, driver, image and matching
Debian source distribution across hosts.

### One download for two interfaces

The [site builder](vox/dev/site.ml) reads the version from the book and
extension manifests and checks the release files. It publishes the
VSIX for each computer and an identical copy of the image inside them.
The CLI installer checks the digest of the VSIX for its computer
before it extracts the command, image and examples. It installs a
launcher last. A failed download keeps the earlier command.

The [Mac installer](docs/start/mac-oxcaml.sh) creates the same named
OxCaml switch that the extension searches. On Intel it verifies the
assembler input and the result of guarding one ELF note for Mach-O.
The proof command puts a time limit on Docker setup requests. It
does not use a setup timeout to decide a theorem.

[The setup test](docs/start/test-setup.sh) runs the installed command
with an isolated home, a compiler switch and the local Docker socket.
It checks a wrong answer and a repair. Follow
[the Mac test procedure](docs/start/README.md#try-the-first-check-with-a-clean-mac-switch)
to build the switch from scratch and check that a second installation
preserves both compiler binaries.

### A TypeSec lesson with two kinds of evidence

The [editable exercise](editors/vscode/example/privacy.ml)
isolates the choice between a suppressed match and a redacted
stub. The extension copies it on first open. The command-line
installer preserves edits to both starter files on upgrade.
The [Guide builder](vox/dev/guide.ml) compares the printed
exercises with those two sources.

The [pattern translator](vox/translate/product.ml) wraps a pair
before eliminating it. Give that wrapper the product type known
to the compiler. Without this annotation AnTT cannot infer the
parameter of the wrapper in a match on clearance and answer.
The generated theorem still states the user’s original predicate.
The small exercise has one contract and its own proof.

The full lesson has the eleven released TypeSec examples, their native
dependencies and the expected transcripts in a [source archive](editors/vscode/dev/typesec.sh)
with the upstream license. Each [run](editors/vscode/typesec.ts) unpacks
it into a fresh directory, builds the examples against the packaged
Aurox and compares their output. No settings, tasks or build files in
the open workspace choose code for this demonstration.

[policy.ml](editors/vscode/example/policy.ml) has the released policy
tables and four rules about them. The run compares the tables with those
in the archive, checks the rules with the ordinary command, then tries
two wrong edits and requires a refusal of each. The [view](editors/vscode/typesecPanel.ts)
keeps the two kinds of evidence apart. It shows the proof only after all
of this has succeeded.

### The reviewed proofs

[The suite](vox/suite/suite.ml) checks theorems that people wrote about
Aurox, the streaming reader and the TypeSec recall client. They are about
the sources of this repository, so everything starts there.

1. [Tree](vox/suite/tree.ml) copies the sources to a private folder and
   builds the copy with the release options and native annotations.
   The Dune cache and sandbox are off, because an annotation is a side
   output of the compiler that Dune doesn't know about.
2. [Lock](vox/suite/lock.ml) compares the proofs, statements and tools with
   the [reviewed list](vox/contracts.lock.json). The suite never changes
   this list. Review an edit to it together with the definitions and
   assumptions.
3. The [reader](vox/reader/reading.ml) checks the unit, digest and
   identifiers of each annotation and reads the program from it.
   Paths must resolve to the supported global primitives.
   [Controls](vox/suite/controls.ml) are 189 edits that it must refuse and
   27 that it must follow.
4. [Schedules](vox/suite/schedules.ml) compares the arithmetic that was read
   with the compiled functions, on 12,552 calls that include the limits
   of an integer. [Probes](vox/suite/probes.ml) use real domains.
5. [Run](vox/suite/run.ml) assembles one AnTT library from the program and
   the proofs. Both kernels check 163 claims without axioms or native
   answers, and refuse 35 changed programs, each for the reason that
   the change should give.
6. [Lean](vox/suite/lean.ml) checks three facts about the scheduler from
   the same arithmetic, and `leanchecker` replays them. They depend on
   `Classical.choice`, `Quot.sound` and `propext`.

The [arithmetic](vox/translate/arithmetic.ml) is written once and printed
for AnTT and for Lean. The same [scheduler](vox/translate/scheduler.ml)
fragments go into the proof of any program that uses Aurox.

An addition or multiplication needs an upper bound, a subtraction ordered
operands and a division a positive divisor. The theorems hold for every
array and integer limit, including those of this target. They trust the
compiler, the reader and the templates.

### Failure in a generated support file

If AnTT cannot elaborate a shared definition, a later
handwritten proof can be skipped. [Module feedback](vox/kernels/log.ml)
identifies the first cause inside a generated `Code/`
module before looking for the user's failed obligation.
It reports the module and the original line and column
as V501. The scan is confined to the positive elaboration
and the modules actually supplied. Failed negative
controls, later kernel diagnostics and unrelated paths
cannot become source goals through this path.

### The language server

[The server](vox/command/language_server.ml) looks for problems in the text
on the screen, without AnTT. It ignores documents that a newer version
has replaced and counts columns in UTF-16. A problem in another file keeps
the path and place of that file. Nothing that it says is a proof.

### Release evidence

`make vox-release` runs the tests of the command, the reviewed proofs,
every example, the comparison with TypeSec's published policy, the checks
of the Guide and those of the extension. An [example's test](examples/counters/test.t)
lists commands and their exact output, including the claims by name and
what Vox says about a mistake. The examples also run on 1, 2, 4 and 8
domains, linked with the objects that were checked.

### Authored OxCaml modules

The [standalone command](vox/command/vox.ml) uses the caller's working
directory for the application and a fresh directory for the
compiler. [The builder](vox/build/builds.ml) selects the native
5.4.0+ox compiler. One invocation with `-O3 -bin-annot` creates
the typed implementation and native object together.
Vox checks the invocation, filename, compilation unit, source
digest and compiler identity. It checks the digests of the compiled
interfaces against the imports recorded in the typed tree. The
authoring path builds this same reader as bytecode with debugging
information disabled. See [the comparison](benchmarks/programs/).

Without a signature, the implementation also produces the interface.
With an adjacent `.mli`, compile it first and compare the signature
digest to the self imports of the `.cmti` and `.cmt`. Verify those
imports against the same `.cmi` before and after compiling the
implementation. [Read the signature](vox/reader/pure_signature.ml) using
the same numbered type variables and resolved data paths as the
implementation. [Match the full types](vox/translate/translate.ml), rejecting
specialization. A hidden helper becomes a private AnTT abbreviation.
The proof can use the exported function by computation but cannot
import its helper. The current fragment admits explicit variants,
immutable records and positional function signatures. It makes no representation
independence claim.

[Proof requests](vox/reader/markers.ml) on a public `val` may name a
Boolean property or require an authored law. A repeated property
request on the implementation contributes just one obligation.
The location in the public signature takes precedence. When
checking attribute placement, the parser uses the same local
filenames as the compiler. This keeps a rejected attribute in
the right file even if the staged source has an absolute path.
A missing authored theorem is an error even when every automatic
check passes.

[Pure_types](vox/reader/pure_types.ml) resolves the paths of Booleans,
options, lists and local algebraic types. It numbers type
parameters within each declaration. [Pure](vox/reader/pure.ml) visits the
whole typed structure in order. It resolves names with compiler
identities, numbers local binders and accepts only direct calls
of the right arity to known functions and a few primitives.
One separate parse compares the source positions of **all** Vox
attributes against the top-level typed bindings. This catches
misplaced or silently dropped requests. Only the compiler's typed
implementation supplies expressions and types.

[The translator](vox/translate/equations.ml) assigns fresh names distinct from
admitted source identifiers, emits a closed AnTT module and
rechecks binder scope. A top-level match on a parameter becomes
ordered clauses. If the original parameter is also used, rebuild it
from the pattern in that clause. Only calls on a strictly smaller
pattern component at the same argument position can be recursive.
AnTT checks the resulting definitions for coverage and termination.
Conditionals and short-circuit Boolean operators denote their
values in a pure total fragment. The proof observes neither
allocation nor branch cost.

[Case generation](vox/translate/prove.ml) uses one outer constructor per
input for a marked Boolean function. A tuple supplies one shape,
an option two and a variant one per constructor. A record
can have several cases for its finite fields. A variant
can split the finite fields it inspects. Other fields
stay arbitrary, including the tail of a list. A bare type parameter
remains universally quantified. Preserve the implicit type
arguments even when they cannot be inferred. Enumerate the
Cartesian product of the shapes. Charge it before constructing
any clauses. A finite equality on nullary tags uses identical-tag
cases and a negative default. Equality on arbitrary payloads
requires an authored relation.

[The predicate](vox/translate/equations.ml) binds all type parameters and inputs,
applies the actual function and requires equality with true. Try
reflexivity or structural induction. Both kernels check coverage.
Alternatively, use the same predicate with explicit type parameters
in an exported `Code.Goal_f`. The user's `proof_f` must have that
exact type in the checked object. Even an extra premise of the
same type invalidates the result. Keep the generated declaration
in `written` in the result. A template can be requested before
case generation, even when there is no budget. [Run both forms](examples/data/).
For a linked data proof the client and provider still use finite
automatic inputs and abstract authored laws.

[Native sampling](vox/translate/trial.ml) uses the same constructor
shapes after a successful translation. Only an explicit `--run`
can invoke it. Instantiate free variables at bool, enumerate
bounded calls, link the captured object and ask the client to
report the first failing call by number. A diagnostic shows the
actual typed call. No observation from this process feeds the
proof or the editor.

`vox model` emits the generated declarations and makes no proof
claim. For `vox prove`, the generated `Code.antt` and imported
`Lib.antt` live in distinct modules. Optional handwritten laws
cannot extend the generated program's lexical scope. A signature
named `law_f` selects the exported function `f`. The elaborated
conclusion in the kernel report must contain the exact qualified
reference `vox.Code.f` in a path equality. A mention confined to
a premise is insufficient. This guards the connection at a basic
level. The user must review preconditions, possible vacuity and
the actual conclusion.

[Publication](vox/command/vox.ml) rechecks the sources, generated files,
tool inputs and captured report after replay. A `vox-module-1`
result identifies the sources, native artifacts, generated modules,
two kernels, trusted library, statements and dependency counts. A
failed attempt never supplies a result file. `vox verify --module`
checks the file inventory, input and object hashes, regenerates
the equations from the saved capture and audits the saved replay.
This checks consistency of local work. Re-prove on a trusted host
to authenticate an externally supplied result. The project checks
are independent of the fixed scheduler and TypeSec statement lock.
The [tests](examples/programs/test.t) check programs from
every part of the language and link the
exact tree object into a parallel client.

This is a trusted translation from a compiler tree to mathematical
equations. It assumes the compiler, extractor, printer, runtime,
finite well-founded input values and sufficient native resources.
Cyclic values, stack exhaustion, exceptions, mutable aliases,
unmodeled library calls and observable effects are outside this
claim. In particular a proof about a worker does not establish
that the surrounding program supplied it the correct data.

### Checked calls between units

[`--using`](vox/build/project.ml) names a library with an
explicit signature. This section is about libraries of pure data,
where a caller can use one. Libraries with arithmetic or
contracts [have interfaces](#machine-calls-across-files). Copy the
caller and provider inputs into a fresh project. Build the provider
first and keep its native outputs under their own, distinct names. The caller
sees the same compiler, working directory and provider interface.
After compiling it, check the retained bytes of every dependency.

[The reader](vox/reader/pure_term.ml) accepts a nonlocal operation only under
the requested persistent path. [Resolve its UID](vox/translate/translate.ml)
against the public value declaration from the typed signature.
Compare the imported CRC and interface bytes to the verified CMI.
Check arity, argument and result types. In the parametric data
protocol imported functions must be monomorphic, with types both units already
understand. Select used operations in signature order. Local variant
declarations stay independent of them.

[Lower the caller](vox/translate/equations.ml) under a parameter for each selected
operation. The native program still uses ordinary direct calls.
[Connect the proofs](vox/translate/links.ml) in separate AnTT modules.

| Module | Contents and visibility |
| --- | --- |
| `Client` | Generated caller definitions under the operation parameters |
| `Proof` | Optional author proof over those parameters and their required laws |
| `Link.Provider.Code` | Generated provider, including any finite checks |
| `Link.Provider` | Provider laws importing the generated definitions |
| `Link` | Generated applications of the caller proof to the actual operations and theorems, or finite cases for the concrete caller |

The provider is private to `Link`. The caller proof cannot name
it. `Link` passes the used operations, followed by marked laws
for those operations in the same order. The kernels check that
these terms have exactly the types the caller requires. A linked
property is currently a monomorphic Boolean function. Vox
generates its universal equality to true. This discharges the
hypotheses for that provider without interpreting the author's
proof text. The automatic path uses the same closed goal. It
charges both sides of the boundary to one case budget.

A `vox-link-1` result covers both native units, both interfaces,
all original and generated files, the abstract and concrete
theorems, and the replay log. The [tests](examples/circuit/test.t)
replace the provider behind a fixed signature, compare the
checked programs, edit both units
and check the reported failure locations. They also exercise two
operations out of a larger signature with no handwritten law.
The native driver that enumerates routes is outside the proof.

### Induction over one input

The [argument matcher](vox/translate/instance.ml) reads the types
of every argument and the result. Require one consistent
assignment to the type variables. Supply those arguments to
the generated polymorphic functions. For example, an anonymous
pair at a generic call now has an expected product type before
the elaborator inspects the pair. The machine fragment retains
its restriction to scalar substitutions.

The [case planner](vox/translate/resolve.ml) knows which argument
a recursive definition matches. Propagate that information
through calls to earlier functions and through local bindings.
Try induction on the first such input with a directly recursive
constructor. A candidate direct child must have the same type
constructor and the same parameter variables in the same order.
Keep the other inputs fixed.

Open each constructor of that family, then open the outer
constructor of each nonrecursive field. Count the alternatives
for each field, multiply within a constructor and sum across
constructors. Charge these cases and the other inputs before
forming their products. Arbitrary payloads and recursive
children remain variables. A list of options takes three cases.
A [page of optional tiles](examples/album/) also takes three.

Use reflexivity for base cases. In a step, offer the same
theorem on each immediate child to AnTT's `simp`. The induction
strategy can miss a proof. Both kernels check the resulting
term and the recursion. They see the same property as before.
A refused proof points back to the requested Boolean property.
The [manual path](examples/data/pack.antt) keeps its exact
generated statement and needs no automatic case budget.
Properties with changing accumulators or a need for
simultaneous induction may need a stronger lemma. The
parametric proof of a linked provider still has its own
interface rules.

### Optional integers and strict defaults

Use the resolved paths of the four `Stdlib.Option` functions.
The [typed reader](vox/reader/pure_term.ml) checks the option type and
the `default` label. In a full application the typed tree
puts the arguments in parameter order. A reordered label
therefore denotes the same argument.

[Pure_expr](vox/reader/pure_expr.ml) expands the helpers once. A
fresh binding keeps the default calculation outside the
case split. Both arguments occur once. This model requires
each expression to be safe. It makes no promise about which
of two bad arguments the native code encounters first.

Each presence test branches on the two constructors.
`Option.get` returns the payload or reaches an impossible
branch. The latter uses the same empty obligation as
`assert false`. It has its own source span and diagnostic.
Even in a worker allowed to report a literal error, a
missing payload has to be proved unreachable. The native
replay checks for `Invalid_argument` if it can be reached.
Only explicit assertions appear in the assertion list.

### Calls to the integer library

Resolve helpers in the typed reader using the compiler paths of
`Stdlib` and `Stdlib.Int`. Restrict polymorphic `min` and `max`
to `int`. Normalize `Int.t` at type capture. Earlier local
definitions keep their own identity. A user function called
`max` still has its own body.

Expand these operations into the checked vocabulary at capture.
Both arguments of a minimum or maximum are strict. Give them
fresh slots outside the source identifier map, keep each computation once and compare
the two bound values. The binding for `abs` lets its negative
branch negate the same integer tested for sign. Successor and
predecessor use checked addition and subtraction by one.
The original spans stay with the generated operations. Proof
search, AnTT emission, counterexamples and offline verification
see the same expansion. None of these rules rewrites the native
source. The correspondence to the compiler's standard library,
like the rules for arithmetic, belongs to the trusted translation.

### One safety proof for several calls

When a worker finishes by returning the result of a local
integer function, its remaining goal can coincide with a
theorem already produced for that function. Keep completed
unconditional integer range theorems in the solver. Check
the identity of the callee, evaluate the arguments as usual
and supply the inequalities for those actual values. Include
any equalities to the captured target's bounds in the exact
order of the theorem's parameters. AnTT checks the resulting
application. If the premises are unavailable, continue into
the function body.

A discarded result, a stronger property of the answer, a
restricted function and a definition from another unit do
not fit this rule. Nor can the solver use a theorem replaced
by an author's proof. The caller still owns its own assertion,
array bounds and arithmetic checks. This optimization changes
the proof term alone.

### Assertions in an expression

An ordinary `assert p; e` is a proof obligation. The reader
captures the typed test and body separately. The machine
translation uses the same `require` as a reached call to a
restricted function. To continue it needs both safe evaluation
of the test with a result equal to true, and the usual proof
about the body. No hypothesis comes from the assertion itself.
A terminal `assert false` has no continuation. It requires a
proof of the empty type. This rule applies even in a worker
whose contract permits an explicit `Invalid_argument`.

Keep the span of each assertion on its declaring function.
Check those spans again during replay and carry a provider's
locations with the dependency. The diagnostic interpreter
evaluates the same paths, recording the first failing primitive
before an enclosing false test. The optional native probe
classifies `Assert_failure` separately. The production object
comes from the ordinary compiler invocation. The proof step
never edits a test out of native code.

### A domain for a parallel call

A worker's precondition encloses the scheduler proposition.
[Contract.given](vox/translate/templates/contract.in) requires safe evaluation
of the test even when it rules out the batch. The inputs
available to the test are exactly the data arguments. The
worker has to establish its result at every live position
under that condition. The proof of an authored worker still
uses the generated scheduler theorem. [Checked.under](vox/translate/templates/checked.in)
transports a conditional worker proof to a conditional
scheduler result using the same evaluation of the test.
A native application outside the model must satisfy the
precondition itself. The attribute inserts no dynamic check.

The [quotient library](vox/translate/templates/quotient.in) enters a proof when
a module or its provider uses integer division. The operation
itself requires a positive divisor, even when the quotient is
discarded. It divides magnitudes and restores the sign of the
dividend. Its range lemma preserves any interval containing
zero and the dividend. A worker can use the tighter interval
from zero to its position to justify another array access.

The same library proves that `q * y + r = x` for the quotient
and the remainder, and that `r` lies strictly between `-y` and
`y` on the side of `x`. The prover adds these facts the first time a
path divides `x` by `y`, and a later division of the same two
numbers finds them. If `y` is a constant, it also
[names the multiples](vox/translate/multiples.ml) of `q` on the way to
`q * y`, by doubling. They go from zero towards `x`, so none
of them can overflow.

A proof about sums can need a fact many times over, such as
3,600 times for the seconds in an hour. [Certificates](vox/translate/certificate.ml)
double instead of counting, and add up constants in binary
after each doubling. The clock's proof is 0.6 MB. Without
that, it was over 200 MB. Every number has one definition
in the generated `Digits`, and a proof only mentions its name.

### Products of two unknowns

The arithmetic search adds inequalities, and never multiplies
them. So the prover names each product `x * y`, and
[Multiples](vox/translate/multiples.ml) says what is known about that name.
[One lemma](vox/translate/templates/times.in) gives most of it: if
`p <= q` and `0 <= w`, then `p * w <= q * w`, and the other way
round for a negative `w`.

- `p` or `q` can be a constant bound of one side. Then the
  other product is a sum of doubled names.
- They can be sides of two products that share `w`. If
  `p + 1 <= q`, then also `p * w + w <= q * w`.
- `q` can be the quotient of some `n` by `w`. This is how the test
  `p <= max_int / w` shows that `p * w` doesn't overflow.
- If the product is a quotient times its divisor, then the remainder
  is what is missing.

If neither side has a known sign, the proof splits on one of them.
Equal sides give equal products without any sign. The
order of the program matters: a product learns from the tests and products
before it, and not from later ones.

A solver for sums can't look for a counterexample either. So
[Example](vox/translate/example.ml) gives one side of each product a value, such
as 1, 2 or a constant of the program, and solves for the rest.
As always, the compiled program has the last word.

[Scope](vox/translate/scope.ml) has the names of a proof. It leaves out
each name and each fact that the finished proof doesn't use.

The native diagnostic handles division by zero separately from
an array failure. It computes a quotient with truncation toward
zero even after an earlier operand overflow. This permits
replaying a bad operand without extending the automatic proof
rule to negative divisors. See [the image exercise](GUIDE.md#which-row-contains-this-pixel).

### A promise at every position

An `ensures_each` clause describes a worker's actual return.
The [reader](vox/translate/conditions.ml) resolves the predicate
against the earlier typed declarations after separating data
from the pool and the two scheduling labels. The predicate
takes those data arguments, the position and one element.

[Goal construction](vox/translate/goal.ml) uses the indexed
predicate already consumed by the scheduler theorem. Its
success branch retains the safety condition and applies the
predicate to the returned value. Its exception branch is
empty. The statement is checked again with all implicit
arguments visible in core syntax. A reserved index binder
keeps a predicate named `i` distinct from the position.

Proof search evaluates the predicate in the worker's branch
and uses the same path facts for both. The independent
counterexample evaluator calls the compiled predicate with
the observed value. On request the native diagnostic runs
the predicate and the original entry point separately.
See [the counter panel](GUIDE.md#what-did-each-worker-return).

### Guarded option workers

[The machine reader](vox/translate/program.ml) separates the arms
by constructor and retains the order inside each group.
Each source pattern has a fresh scope. Its binding resolves
to the single payload passed by the option eliminator, even
when the names in two arms differ. The guard is a choice
in that scope. On failure, continue with the next arm.
Reserve the last unguarded wildcard for either group that
needs a default.

When both groups need it, [the AnTT term](vox/translate/machine_module.ml)
passes the fallback program once to `Choice.share`. The
[proof search](vox/translate/proof.ml) enters that program
with its original bindings and the current path facts.
This keeps the text small. Independent branches still
consume proof budget. The [witness evaluator](vox/translate/example.ml)
walks the original source order independently.

For a failed precondition, [the replay](vox/translate/issue.ml)
uses a positional name for each original input. Keep the
worker's scheduling labels separate. The precondition may
use the same immutable array without taking a pool or any
settings.

### Match guards

[The reader](vox/reader/pure_term.ml) resolves a guard in the pattern
scope before resolving its result. The standard compiler checks
that the plain arms cover every input. For the algebraic model,
[pattern translation](vox/translate/product.ml) binds the subject
once and shares the exhaustive plain result. It constructs
the earlier choices from last to first. A reached plain arm
chooses the plain result. A matching guard chooses its body
or continues at the next arm. Overlapping alternatives pass
their bound slots into the same branch. A failed guard cannot
retry a later alternative from that branch.

AnTT needs a constructor at the head of an elimination.
Destructure irrefutable bindings directly. For refutable
product patterns, introduce a single-constructor type in
the generated model. Leave the native representation alone.
The induction pass splits finite fields inspected by a guard
and charges them to the case budget.

[Call conditions](vox/translate/data_module.ml) follow the same decision.
A reached guard has to be admissible even if it returns false.
If its own obligation fails, the generated call check yields
false immediately. A skipped guard owes nothing. Evaluate a
body's condition only if the guard passes. The restriction is
on a call, independent of the return value. A guarded recursive
function must still expose a decrease in an unguarded outer
pattern. Machine options use a separate lowering.

### Ordered alternatives and aliases

The pure reader gives occurrences of the same compiler
identifier in an or-pattern one slot. Equal source spellings
in different scopes still use different slots.
[Pattern translation](vox/translate/product.ml) visits the left
choice first. For a function equation it generates one clause
per choice. A nested elimination passes the corresponding
slots from each branch to a shared local definition. A case
with no slots shares its value. Expanding a chain of nested
matches should never multiply copies of the remaining code.

An alias denotes the value rebuilt from the constructor and
its bound fields. A wildcard receives a fresh local name.
The same rule handles omitted record fields. The proof
identifies values structurally. A native client can also test
physical sharing, which the theorem does not assert. Mark an
alias as smaller only when the binding is below the outer
pattern on the recursive parameter.

[Case selection](vox/translate/resolve.ml) follows direct calls,
named predicates and function references. It records which
fields of which constructors contain finite pattern tests.
The property and its induction steps can split these fields
without enumerating an arbitrary payload. Keep the bound on
case generation shared with the rest of the module.

### One reader per invocation

A project with several misses calls
[project_reader.prepare](vox/build/project.ml) before it
starts worker threads. It checks the driver fingerprint and
builds one private bytecode reader from those bytes. Each
compilation checks that reader's content and the actual driver
inputs before and after reading the typed trees. The reader
is discarded when the last worker exits, including on error.
A warm project skips this step. A single missing module follows
the same path as a single file. Editor requests retain their
own short-lived cache and never supply a proof reader.

The first caller that needs Aurox compiles its implementation
and interface. A lock protects this single initialization.
The shared result holds a serialized report and immutable
object bytes. Every caller receives a separate report and
writes the link objects to its own directory. Native compilation,
interface checks, generation of verification conditions, both
kernels, the toolchain check before publication and the final
evidence audit remain per entry. Reading an installed tool or
checking a digest still assumes a trusted local machine.

On a fresh proof the driver needs the entire source snapshot
for compilation. An audit needs the names and content digests
of those same files. Both operations use the same enumeration
in [capture](vox/suite/tree.ml). The audit reuses one private
buffer, hashing one file at a time. Even an unchanged project
rereads every driver input for each proof record. Neither
modification times nor earlier audit results replace a read.

For the installed compiler, assign the largest files to
different workers and distribute the rest in the same order.
Each worker reads its group into a private buffer. Only the
buffer is reused. Each file has its own digest and the same
path in the toolchain record. Each fresh proof rechecks the
toolchain before publication.

The number of missing proofs bounds the number of threads
needed for compilation. When every entry is present, a
single worker rechecks all proof records in manifest order.
Parallel reads of these small files cost more CPU in the
workbook experiment. This choice leaves per-entry audits and
the final checks before publication in place.

### Reporting a project

[The report](vox/report/) reads the captured definitions
and proved targets of the audited entry. It checks the native
capture and any companion text against their digests before
using a source span. A summary is a projection of that report.
Both commands pass through the same build or cache audit.

Count the client unit of each target once. Include private
functions. Count the functions with direct claims independently
of the number of claims. Separate generated claims, hand proofs
of generated goals and laws whose statement is also authored.
A lifted theorem is generated even when it uses a hand proof
of a property of one element. The detailed report names that
proof. Scheduler claims and provider instances are absent from
the totals. The summary is for navigation. Only the full report
lists the conditions and exact proof locations.

The [workbook](examples/workbook/) checks the arithmetic,
algebraic and parallel operations from the Guide as one
project. The linked greenhouse caller is outside the proof
boundary. Native comparisons exercise that composition.

### Multiplication by an integer literal

Resolve the predefined path for integer multiplication in
[the native reader](vox/reader/pure_term.ml). Always send this operation
through checked arithmetic. [Scale the operand](vox/translate/program.ml)
by binding it once and using the shared addition, subtraction
and binding rules. The proof model grows with the number of
bits in the literal. The native compiler still sees the
source multiplication.

A zero factor keeps all obligations of the other operand.
For a negative factor, first compute zero minus the operand.
Start with the signed unit. Reading each remaining binary
digit doubles the running value, then adds that unit for a
one. After each digit the result is the signed prefix times
the operand. From the signed unit onward, the intermediate
values lie between zero and the full mathematical product.
Check the range of each arithmetic step. [A separate
equality](vox/translate/templates/product.in) relates the result to AnTT integer
multiplication in the original operand order. `Multiple` carries
the prefix and value. `double` and `add` advance the pair.
[Build the proof](vox/translate/digits.ml) from the literal.
The `expect` step asks for this equality before exposing the
answer. The checked worker uses the same condition. Neither
proof checks that the front end read the right literal or
that native code implements the operation.

[The evaluator](vox/translate/example.ml) independently uses
the original operands in source order. If a bound fails at
an intermediate step, only report a product overflow after
replaying the original multiplication. A separate error in
the operand still has its own span. A variable multiplier
and explicitly wrapping multiplication remain unsupported.

### A buffer of records

Attach the local record layout to the [buffer](vox/translate/goal.ml).
The range hypothesis for a valid cell uses the very predicate
used for a returned record. AnTT numbers the components of the
product in declaration order among integer fields only. With
one integer use the bound directly. A purely Boolean record
needs no arithmetic premise.

A [read](vox/translate/path.ml) keeps its buffer, symbolic index,
proof of validity and individual field terms. The existing
same-cell proof also works on a record. Use congruence to
transport the equality along the projection with the same
label on each side. Never join observations from two different
buffers or two different fields. Revisit earlier observations
as the order relation grows. This includes two paths that
tested opposite Boolean values before comparing the indices.

For a [counterexample](vox/translate/term.ml), solve for all
the observed integer projections and reconstruct each complete
record. Use one zero or false default per field for unobserved
positions. A collision with a different record at the same
position forces another search for distinct indices. Both
the model and an optional native call check the witness.

### Returning a checked record

A [record expression](vox/translate/resolve.ml) supplies a
base for an update and a sequence of new initializers in
declaration order. Capture has already put the labels in
their declared positions. Bind the base once. Each field
either gets its supplied value or projects from that base.
All initializers pass through the same arithmetic checks
as other expressions. They are pure and total in this
fragment. The order of their evaluation is unobservable.

Reify the result as a constructor in the generated AnTT.
Where there are integer fields, use a predicate over its
projections that pairs the bounds of each integer in order.
Return [the same tuple of proofs](vox/translate/proof.ml)
on every successful scalar path and from each successful
position of a batch. A postcondition takes the result as
a record and can inspect any projection.

[Native replay](vox/translate/issue.ml) prints fields in
declaration order and uses the native printer of each scalar
type. This also checks preserved fields when the failed
operation concerns only one of them.

### Arithmetic on fields of a shared record

[Find the types](vox/translate/layouts.ml) that can stand next to
machine integers. They are immutable, have no parameters and
don't contain themselves. Their parts are integers, Booleans,
options, tuples and other such types. Keep their names in the
types of functions. The operation may take and return any
of them, or a batch. Every projection has to agree with the
constructor, type, index and label identity from the
[native capture](vox/translate/fields.ml).

[Generate](vox/translate/groups.ml) a distinct projection for
each position in each selected family. Apply the projection
to the actual argument in the generated equation and in the
[goal](vox/translate/goal.ml). Assume a separate pair of native
bounds for each integer field. The proof search records which
argument each projection came from. The scheduler can close
over the same immutable value when it proves a worker.

To [replay a failure](vox/translate/example.ml), read fields
by label on a reconstructed input. The expression evaluator
uses the original compiler capture. The native probe supplies
a typed record literal and compares the value or exception
with the recorded outcome. No record instrumentation or proof
term survives in the executable.

### Integers carried by data

[Classify the operation](vox/translate/resolved.ml) before attempting
a proof. A scalar integer function retains its machine model.
A record, list or other data function may select a signed
value, including a literal, or compare two values. A reached
or discarded addition, subtraction, negation, array operation
or explicit machine bound still selects the machine model.
The [partition](vox/translate/groups.ml) rejects an unsupported
dependency between groups. No failure can change models.

[Embed](vox/translate/instance.ml) an OxCaml integer in ℤ, weakening
the input assumption to arbitrary integers. No arithmetic
can create a value outside the range. Positive and negative
magnitudes use the constructors `pos n` and `negsuc n`,
with `negsuc n` equal to −(n + 1). Read the order on two
negative values in reverse. The correspondence between
the compiler's comparisons and these three Boolean outcomes
belongs to the trusted translation. The kernels check the
equations and each theorem over them. The tests exercise all
six operators independently.

[Split](vox/translate/resolve.ml) an integer into negative, zero
and strictly positive cases, including in [record fields](vox/translate/splits.ml).
The residual magnitude is a variable. Take this cost from
the same case budget as every other split. A proof by the
author can omit irrelevant splits. Only [native probes](vox/translate/trial.ml)
choose sample magnitudes.

### Settings supplied at the call

[Read the labels](vox/reader/parallel_call.ml) on the signature,
implementation and application. [Follow the variables](vox/translate/settings.ml)
in order after any pool. Each label accepts a positive
constant or its own parameter. Only actual parameters
contribute to the position of the first data argument.
The worker cannot read these settings, even through the
initial value of its private array. A checked request
retains the length and the worker. The receipt records
the literal values, binding positions and argument sites.

[The initializer](vox/reader/worker.ml) checks jobs before
invoking `chunks`. [Check the grain guard](vox/build/runtime.ml)
in its typed definition. The length of the input already
meets the array bounds. [AllSettings](vox/translate/templates/settings.in)
covers signed inputs including simultaneous failures.
For each pair of positive values the result includes the
schedule theorem at those settings. Capacity and the number
of chunks still bound participation.

[The range call](aurox/scheduler.ml) first counts ranges
with the given grain. Only then does it call the initializer
with the requested job count and a scheduling grain of one.
[AllSlices](vox/translate/templates/slice_settings.in) checks that a bad grain
is detected first. For every admitted pair it supplies the
disjoint write theorem. Empty arrays follow the same order.
The assumptions include successful allocation of the
output array, which the caller creates before the call.

[The decoder](examples/settings/) and [temperature mask](examples/heat/)
exercise both paths. A worker can be replayed at small
positive settings because it cannot observe the labels.
[Replay](vox/translate/example.ml) supplies only actual
parameters and preserves literal settings, including the
grain used to find the owning range and its reply budget.

### A parallel client of a data library

The [typed reader](vox/reader/pure_types.ml) recognizes a qualified
family through the persistent path of the selected provider.
[Compare both signatures](vox/translate/translate.ml), including the
arguments of each data family. Check the provider's public
digest, native interface and the UID on each imported call.
Only then [resolve a parallel map](vox/translate/data_link.ml).
The source retains names such as `Badge.badge`. AnTT uses
`Provider.Code.badge` in a private project with a single
chosen provider.

Check the actual implementation, including required laws,
in that namespace. Publish an element theorem to the caller
with the precise generated goal. The library can derive the
proof by induction or supply the term in its own companion.
The caller applies the same [map proof](vox/translate/templates/mapping.in) as
for a local definition. The provider's companion and the
client's companion remain separate. A receipt includes
both compiler captures and records the public identity
and the implementation identity of each operation.

[The roster](examples/teams/) imports [the badge library](examples/records/)
unchanged. The current client form consists of direct
parallel maps. The existing parametric client rule and the
concrete machine library rule remain available for their
own supported signatures.

### Parallel functions on data

The [partitioner](vox/translate/groups.ml) recognizes one typed
dependency across groups. A worker may apply a total local
operation to its own input cell. [Resolve the call](vox/translate/data_map.ml)
against the earlier data definitions. Check the input's slot,
length, position binder, types and public identity. Specialize
all parameters from the same instance. A restricted operation
needs a total wrapper whose own calls are checked. Other edges
still keep their endpoints together.

The [proof](vox/translate/templates/mapping.in) uses a checked read. The result at
each live position must equal the specified function of the
input at that position. `Machine.sameCell` identifies reads
made with different bounds witnesses. Transport equality
through the actual data function. For a marked Boolean map,
require a pointwise proof of truth on the data function.
The [auditor](vox/translate/goal.ml) checks the final predicate
including its module, type arguments and buffer.

A generated induction precedes the worker in `Code`. A hand
proof comes later in `Lib`. Generate a helper from the element
goal to the batch goal and apply that helper after the author's
proof. Demand the precise type of both declarations. The
[example](examples/duals/) exercises both paths with unchanged
native objects. This connection changes neither scheduling
assumptions nor process or network behavior.

### Caller-owned worker pools

[Capture the optional argument](vox/reader/parallel_call.ml) after
the compiler resolves `Aurox.Parallel.init`. Verify the actual
scheduler signature UID and the matching implementation and
native interfaces, even if the application's signature was the
first place that needed Aurox. The [handle check](vox/translate/settings.ml)
accepts a single first parameter, bound directly to `~pool` at
the top-level call. It excludes other occurrences, including
a captured, returned or stored handle. The checked value
equations omit this scheduling capability. Native metadata
retains the original positions, compiler slot and source range.

For a module with such a call, [the scheduler](vox/translate/parallel.ml)
includes the existing mailbox and pool proof fragments as
well as the fresh schedule. Check the extracted dispatcher and
adapter. The reused schedule in [the theorem](vox/translate/templates/parallel.in)
includes receipts for every return and a trace for each live
position. Its observation agrees with sequential execution
by `pooled_init`. Review all 24 scheduler statements against
the locked types with the generated namespace. Fresh-only
modules retain twelve scheduler statements. No pool proof
changes the frozen inputs or the native implementation.

A coordinator still owes the dynamic lifetime of the handle
and exclusive use of the pool on the owning domain. The
scheduler relies on its mutex, condition variable and visibility
assumptions. The [native replay](vox/translate/issue.ml)
creates a live pool for a concrete failing call. The
[example](examples/pools/) checks reused and fresh operations
against the same inputs and reuses two proofs by name.

### Mixed verification in one unit

[Resolve components](vox/translate/groups.ml) after the interface
and predicate names are known. Keep all definitions that refer
to each other in the same model. The undirected edges are
direct calls, function references and contract predicates.
Begin at the typed integer and array operations and visit
each connected function. A recursive traversal that reaches
a machine operation is outside this subset and fails closed.

For eligible independent groups, emit one `Code.antt`. Put
the imports of both models before any definitions. Reserve
the generated names across both. Algebraic checks and machine
proof search share the user's case limit. The [replay](vox/build/project.ml)
dispatches every claim to the appropriate statement audit,
including obligations with an explicit proof, authored
equalities and scheduler statements. A proof of only one group
cannot publish the unit.

The new proof record `vox-mixed-1` includes `groups` with the
functions in each group, the scalar machine target, data
conditions and any parallel calls. The native unit still
has one signature, one implementation and at most one
companion. The [timer example](examples/timers/) operates
on a list of states and an array of integers. Its client
uses both answers. Their composition in that client remains
outside the checked module.

### Preconditions and calls in data functions

[The data pass](vox/translate/data_module.ml) generates a second Boolean
definition for every function that calls an operation with a
precondition. Its inputs are the caller's inputs. Read
`admit₀peek xs` as “all calls reached in this body satisfy
their preconditions”. The expression checks the arguments
before testing a restricted call. It combines strict subterms
by conjunction, retains any needed bindings and reproduces
the lazy arms of `if`, `match`, `&&` and `||`. Discarding an
answer leaves its obligation intact. On a recursive call the
test is the callee's precondition. Its body has its own proof
for all admitted arguments. AnTT checks termination separately.

[The statement](vox/translate/prove.ml) puts both call and result
checks under the caller's own input predicate. The result
check can be absent. For a caller with no precondition, the
obligation is unconditional. Both kernels must check the
chosen proof. Verify the [source locations](vox/translate/translate.ml)
along with the claims, predicates, native outputs and inputs.
For a nested match whose arm also uses the entire scrutinee,
give the eliminator a constant result type explicitly.

The translation assumes the data subset is pure and total.
It does not insert native assertions. Conditions on inputs from
outside the module are obligations on the client. A function
with a precondition cannot currently be passed as a callback.
A separately checked unrestricted wrapper is allowed. The
native diagnostic can run an unconditional direct call with
public arguments and predicate. For other paths a failed
proof can have no native witness. See [Inbox](examples/inbox/).

### Result predicates on data

[Interface reconciliation](vox/translate/translate.ml) precedes
[contract binding](vox/translate/conditions.ml) for both the
arithmetic and the algebraic path. Each predicate refers to
one earlier function by compiler identity. Validate the entire
argument list, with the result as a final argument. Resolve
requests on private definitions too. A public predicate check
requires both the operation and the predicate in the signature.

For a total algebraic function, the [same application](vox/translate/prove.ml)
feeds the theorem and the optional native probe. The check of
`f` under `ensures p` has the form `p x (f x) ≡ true` with the
same type substitution in both calls. Data with no arithmetic
requires no machine model. Integer and buffer operations
still use the machine path.

The [proof audit](vox/command/vox.ml) checks that a generated
contract concludes an equality to true with the expected
predicate and compiled operation. An authored replacement has
to use the exact emitted type. A postcondition may be too weak
for the application. [The columns example](examples/columns/)
adds an independent equality that constrains the reconstructed
values. A condition on a private operation remains part of
proof replay, but cannot be used as an external native probe.

### Pure callbacks

The [typed reader](vox/reader/pure_types.ml) admits a unary positional
arrow at the outer level of an argument. Its domain and codomain
are data. The compiler represents its argument with an empty
quantifier list. Reject local quantification, nested arrows and
function-valued fields and results. The [expression reader](vox/reader/pure_term.ml)
distinguishes a local slot, a named unary function and a direct
call by resolved identity. A named function in callback position
must come from an earlier definition. A recursive call still
needs a direct, strictly smaller argument.

[Translation](vox/translate/equations.ml) checks both sides of the arrow under
one substitution. A lambda can refer to existing slots. Each
case gets a fresh scope and a fresh internal name for its subject.
Products use typed let bindings. A general callback remains an
arbitrary AnTT function, including in a recursive use of an
induction hypothesis. [Native probes](vox/translate/trial.ml) can
try identity, Boolean negation and constant functions. They never
restrict the proof to those choices.

External arguments must satisfy the same mathematical interpretation.
[Public metadata](vox/translate/translate.ml) identifies one-based positions
and preserves the requirements through proof replay, cached builds
and projects. A hidden helper receives only callbacks from within
the translated module. The type checker does not certify arbitrary
external functions as total or effect free. This extension is
limited to a single algebraic module. The scheduler's restricted
worker language retains its own evaluation rules.

### Immutable records

The [data reader](vox/reader/pure_types.ml) records the nominal type,
parameter order and label UIDs for an immutable record. Resolve
each label in the declaring family using the compiler's identity
and position. Labels may share a spelling with labels of another
record. The interface can have fresh identities. Match its
declaration against the implementation by ordered names and
field types.

In the [data model](vox/translate/splits.ml), each record type has
one constructor. The [translation](vox/translate/equations.ml) uses the
declaration order even when the literal in the source uses a
different order. Omitted fields in a pattern become wildcards.
A projection eliminates the constructor and returns one field.
An update eliminates the source once and puts the supplied
values and unchanged fields in a new constructor application.
Type parameters may change when all the corresponding fields
change. The native compiler checks that substitution.

Count the combinations of direct Boolean and enumeration
fields before forming any product. Leave all other fields
arbitrary. Authors can [override a split](examples/records/)
with a proof of the exact goal. For native counterexamples
print the record type and qualified labels so a call can use
the proper type even if a second declaration has the same
labels. Mutation and arbitrary record equality are outside
this fragment.

### Claims by function

`vox check FILE.ml` and `vox build FILE.ml` use the same
[local proof store](vox/build/store.ml). Both return only
after the proof and its inputs pass the same audit. The
[file report](vox/report/) groups the actual checked
targets by unit and function. It uses the captured definitions
for source order and visibility and the saved companion for
the lines of authored proofs. It checks their identities
against the evidence before displaying them. An unknown target
or a changed capture fails the command.

The short report separates safety from the requested behavior.
It prints a reminder when every direct claim is about safety.
A small counterexample can be copied as an OxCaml array literal.
Larger arrays retain their length, default and exceptions as a
sparse description. The display limit affects neither proof
search nor native replay. The command suggests a quoted
`vox diagnose --module … --run` only for a matching file.
An incomplete proof is distinct from a concrete counterexample.
Only an explicit request runs the failing native function.

`vox check DIR` consumes the entries of the same
[project build](vox/build/builds.ml) that publishes the link
directory. Report each target in manifest order. Include a
shared provider in each proof context. A matching native object
can be linked once even when separate proofs depend on it. No
report of success escapes a failed project build.

Private definitions and functions without their own claims
remain visible. A helper can contribute to a proof about
another function. A public law needs to mention its designated
implementation in the checked conclusion, but its author can
still choose a weak specification. Separate the scheduler
statements from the application claims. Only the invocation
without a path selects the repository or package suite.

### Signed arithmetic and immutable reads

The [typed traversal](vox/reader/pure_term.ml) resolves the standard operator,
`min_int`, `max_int` and `Iarray` paths while compiler identities
are available. A local called max_int still denotes its own slot.
An explicit [wrap attribute](vox/reader/markers.ml) has to occur exactly
once on a supported arithmetic operation. The native compiler and
reader must agree on integer width. The typed report supplies
the array limit. Unsupported targets and operations fail closed.

[Normalize](vox/translate/program.ml) local bindings, short-circuit
operators, signed comparisons, arithmetic and reads into one
small expression language. Use [the same terms](vox/translate/machine_module.ml)
for a model and a proof. Even a dead binding becomes a strict
`bind`. Both operands of a comparison must be safe. Their order
in the model is immaterial under total, effect-free evaluation.
Neither order nor the first failure of an unsafe expression is
specified by a successful theorem.

[Machine](vox/translate/templates/machine.in) defines a computation returning A as
a function from a desired result property to a precondition.
Each checked operation adds a conjunct about its own result.
Comparisons require the continuation on both branches, each
under the corresponding order hypothesis. A conditional evaluates
the selected continuation. A wrapping unit shift at the limit
returns the opposite endpoint. A buffer has a length and a
function on **valid** indices. Empty buffers therefore work even
for uninhabited element types. A read requires a proof of both
index bounds and establishes the continuation for every choice
of that proof.

Signed order is witnessed by a natural distance. Reason about
arbitrary bounds satisfying the target constraints to avoid
expanding machine constants into unary integers. The native
representation, compiler, typed traversal, translation and these
semantics remain trusted. A checked model gives no independent
proof of the compiler or of those definitions.

The [goal](vox/translate/goal.ml) quantifies over each mathematical
input and assumes its representation invariant. For an integer
array require the invariant at **all valid cells**. The checked
predicate demands a representable scalar result. A Boolean
`[@@vox.check]` asks for truth in addition to the obligations
inside the computation. A companion law can supply a different
postcondition. The auditor checks that its conclusion applies
the named function, and checks the generated conclusions against
the expected binders and result predicates.

[Proof search](vox/translate/proof.ml) symbolically follows those
terms. At a comparison it adds order hypotheses separately for
each continuation. A negative cycle in the [difference constraints](vox/translate/order.ml)
yields a term for the impossibility of that branch. Otherwise,
a shortest path supplies a chain of inequalities. Each edge is
transported to the required offset. Each cancellation, such as
`pred (succ x)`, has an explicit justification in the term.
No graph search or arithmetic decision is an oracle for AnTT.

If neither gives a proof, the solver looks for a sum of the facts
that does. Most questions have the answer no. Then the solver
has found values that satisfy every fact, and the branch
[keeps them](vox/translate/witness.ml). While they satisfy each
new fact too, the facts can't contradict each other, and an
inequality that is false for them doesn't follow. So most
questions are answered without solving anything. The values are
only used to say no. They never become part of a proof.

A case budget bounds the number of paths. Rebuild those proofs
from the captured inputs on offline verification. A
`vox-machine-1` verdict includes the generated modules, the
actual capture, wrapping sites, statements and checksums as well
as the handwritten input, if any.

The [branch](vox/translate/path.ml) remembers immutable reads.
Prove index equality by antisymmetry and transport the read across
that equality. In AnTT the proof of validity is part of the argument
to the buffer. `indexProp` proves any two such witnesses equal.
Revisit reads when a later comparison establishes equality, including
when one read is itself an index. Distinct buffers stay independent.
A discrepancy between two Boolean observations of the same slot
closes a branch only with the two conflicting proofs.

When a general statement would be too strong, [derive a sufficient
relation](vox/translate/limits.ml) among zero, the two signed limits
and the maximum array length. Independently evaluate it on the
captured target, then make it an explicit premise of the theorem.
For example, `Iarray.length a + 1` needs `suc_ℤ cap₀ ≤ hi₀`.
Never add a premise about a particular program argument to make
an open safety obligation disappear.

The [counter](examples/bounds/counter.ml) demonstrates why
these two kinds of checks are different. An unchanged value
fits and can never go backwards. Demanding a step whenever
there is room catches that implementation. The [native timing
driver](benchmarks/programs/positions.ml) checks the actual
steps, including the endpoints, against a wider reference.
It can publish each answer separately or conjoin each group
before publication.

### Optional machine values

Give an argument of type `int option` a single premise,
[Choice.valid](vox/translate/templates/choice.in). It reduces to a pair of signed
bounds for a present integer and to unit for absence. Require
the same condition on results. For an array place this premise
on each **valid** cell. A missing cell at a valid index is
distinct from an out-of-range read.

The [machine reader](vox/translate/program.ml) resolves one case for
each constructor. A `function` clause becomes the same match on
a fresh final argument. Validate each local call with one
consistent scalar substitution across parameters and result,
including variables that occur only in the result. Spell out
implicit arguments in the generated AnTT. This prevents a bare
`None` from leaving the choice of element type open. Construction
is strict. The proof for `Some (x + 1)` has to justify the
addition even if the continuation ignores the answer.

[Proof search](vox/translate/proof.ml) splits on optional inputs
and observes a read with its **equation**. An absent branch
assumes that this cell equals `none`. A present branch assumes
it equals `some y` for an arbitrary `y`. The two directions
`Choice.get` and `Choice.put` show that proving the continuation
on both branches is equivalent to proving it on that cell.
They provide the worker's actual deterministic value as well.
No unwrapping operation invents a value for an absent input.

[Branch facts](vox/translate/path.ml) retain the array, index,
proof of bounds, tag equation and optional payload. When the
indices are provably equal, `Machine.sameCell` identifies the
observations. `Choice.different` rules out mixed tags.
`Choice.agree` transports an equality to the two present values.
This works even if the indices become equal after both reads.
[Cell](examples/optional/cell.ml) exercises the latter order.
Sparse [witnesses](vox/translate/term.ml) preserve the tag and
use an ordinary native match in the opt-in probe.

The same compiler can also produce programs over lists and
user-defined variants for [constructor proofs](examples/data/).
The arithmetic fragment accepts scalars, one layer of option
and immutable arrays of either. [Later versions](#functions-that-call-themselves)
also accept aggregates and recursion on integers.

### Named preconditions and postconditions

[Two attributes](vox/reader/markers.ml) name single local functions.
The compiler retains the syntax but does not typecheck their
payloads as calls. Reject any other payload. Reconcile the
implementation and the [typed signature](vox/translate/translate.ml)
before [binding the predicates](vox/translate/conditions.ml) to the
unique earlier definitions. Store their compiler UIDs, source
paths and attribute spans. A predicate on an exported operation
must also be exported. An implementation cannot hide a condition
or attach a different name to a public signature.

Each predicate must be unconditional and return a Boolean.
Compare the full ordered input types and type variables, adding
the result as the final parameter for `ensures`. Check every
definition, including private ones. No recursive dependence among
the predicates and their users is possible in this fragment.

[Contract](vox/translate/templates/contract.in) makes the distinction between the
definition and a reached call explicit in AnTT.

- `given` requires safe computation of the predicate and, under
  a true result, the ordinary obligation on the function.
- `returns` retains the generated result condition and adds the
  Boolean test on that same value and the original arguments.
- `require` checks that the precondition evaluates to true at a
  call. Strict binding means the caller still has this obligation
  if it throws away the answer. A guarded body or an unreachable
  call needs the obligation only on paths that reach the call.

The [worker version](vox/translate/templates/checked.in) carries the same test.
A successful call supplies the proof of truth and the ordinary
deterministic result. The predicate transformers and calls to
the condition in AnTT have no representation in the native
program. Explicit calls to a predicate in the OxCaml source
execute normally.

[The obligation](vox/translate/goal.ml) and the independent
statement audit include both predicates. A handwritten proof
can replace the derivation of `Code.contract_f` only at the
exact type `Code.Goal_f`. Automated calls unfold the checked
body. A postcondition is a theorem about that body, never an
assumption about a missing implementation. This rule covers
local calls and scalar helpers in a parallel computation.
The scheduler still supplies the worker contract. Calls from
an unverified client remain a responsibility of that client.

[Counterexamples](vox/translate/example.ml) suppress inputs
outside the current definition's domain. When a reached call
fails, preserve the actual arguments even for an ignored result.
Explicit [native replay](vox/translate/issue.ml) can separately
invoke an exported predicate. Keep the original buffers, so
the call cannot require an additional array allocation. The
probe compares the compiled answer with the model and requires
the predicate to return false. For a hidden predicate only
the public result can be replayed.

[The witness search](vox/translate/term.ml) first minimizes
array lengths. A candidate can then assign different contents
to the same cell. If that happens, try each strict ordering
of the two indices. Keep the first feasible constraint and
solve again. Each retry rules out that collision permanently.
This greedy choice may miss a witness. No result from the
search can discharge an obligation.

### Machine calls across files

A module can use [several libraries](vox/translate/links.ml), and
each of those can use others. Compile them in dependency order
and check their interfaces as for the data protocol. Require
equal native integer widths and array limits throughout. Check a
uniform scalar substitution for every type parameter in each
actual call, including its result. Keep a parallel entry point
in the caller.

Each module has its own proof. A caller never imports the
implementation of a library. It reads `Interface.Of_U`, which
[Vox writes](vox/translate/promise.ml) for each library `U`.

| In the interface | For |
| --- | --- |
| The transparent definition | Predicates, and functions with no result rule |
| `Shape₀f` | The type of a function with `[@@vox.ensures]` |
| `Rule₀f` | What such a function promises, for any function of that type |

A caller of `f` is a theorem about any function that keeps the
rule. It takes the function and the rule as arguments, named
`given₀U₀f` and `kept₀U₀f`. The library proves `keeps_f`, that its
own compiled function keeps the same rule. [Promise](vox/translate/templates/promise.in)
gets this from the contract proof once, for generated and
handwritten proofs alike. Two calls with equal arguments share
their answer.

The interface is generated from the library alone. Its text is
the same in the library's folder and in the folder of every
caller. A private edit leaves it unchanged, and so leaves the
caller's AnTT unchanged. Editing a predicate or a visible
function changes it. A library with no machine arithmetic has
no rules to assume, so its interface only shows definitions.

The audit reads the statements printed by the kernels. A theorem
of a caller must start with exactly the expected promises, in
order, and mention no other rule later. `keeps_f` must state the
rule applied to the compiled `f` and nothing else. The
[tests](vox/translate/test/) refuse a missing, different,
reordered or extra premise.

A `vox-machine-graph-1` result has these fields.

| Field | Contents |
| --- | --- |
| `offers` | Digest of the interface this module proved |
| `relies` | Digest of each interface with rules that it read |
| `assumes` | The rules assumed by each function |
| `proved` | Libraries that need evidence of their own |
| `libraries` | The operations it calls, with their signature UIDs |

Accept a set of modules only when every digest in `relies` is in
the `offers` of that library's own proof. Together with the
shared driver, policy, tools and native target, this connects
the theorems. The final step from the linked theorems to one
closed theorem about the whole program is by construction. We
do not ask the kernels to check it as a single term.

On a failed import, the counterexample interpreter evaluates
the arguments in the client and the guard and body in the
library. A counterexample is therefore about the real program,
even though the proof only knows the rule. Native replay links
the exact libraries before the client. The editor performs no
native replay.

A library of pure data keeps the older protocols. Its caller
proves [a parametric theorem](#checked-calls-between-units) or maps
[its operations in parallel](vox/translate/data_link.ml) in the same run.
Those accept one library with no dependencies.

### Taking over an induction

The [lowering](vox/translate/equations.ml) uses one clause generator for
the automatic theorem and the optional companion draft.
Automatic claims bind the type parameters implicitly.
An authored `proof_f` has type `Code.Goal_f`, with explicit
parameters in every clause and recursive call. Generate
the imports from the patterns and suggested terms. Leave
each right side open. Charge only the target's cases to the
draft budget. No draft changes the result of a check unless
the author puts a proof in the companion.

### Shared integer literals

A binary [radix](vox/translate/templates/radix.in) keeps large literals small.
Its doubling block is opaque, so every definition in one proof
must share it. The interfaces a module reads and its own code
use one `Digits` module, with [the literals of all of
them](vox/translate/digits.ml). The [test](examples/dispatch/test.t)
uses five both in the library's limit and the caller's
postcondition.

### Arithmetic on two operands

[Window.get](examples/arithmetic/window.ml) needs both
`len ≤ n - start` and `i < len` to justify a read at `start + i`.
Keep these equations in the model, including the subtraction in
the guard. Each executed intermediate result needs its own proof.
Unary negation becomes subtraction from zero. A signed addition
or subtraction of two representable operands needs at most one
correction by `hi - lo + 1` when marked `[@vox.wrap]`. Branch on
both endpoints and check the result in the selected branch.
The [parallel interpretation](vox/translate/templates/checked.in) supplies uniqueness
for the same operations inside a callback.

For a goal `a ≤ b` add `b + 1 ≤ a` and look for a contradiction.
The [dual simplex search](vox/solver/) uses exact
rationals, Bland's pivot rule and one slack per inequality. An
impossible row gives nonnegative integer multipliers after
clearing denominators. Try symbolic bounds first, then the
captured constants. In the latter case name each limit the
certificate uses and expose its equality to the actual value.

[Construct](vox/translate/certificate.ml) a tree of additions of
nonpositive differences. [Linear.Fold](vox/translate/templates/linear.in) justifies
distributing each negation and cancelling opposite occurrences
in this tree. A large multiplier would otherwise repeat an
entire difference for each copy. Start with the leading
two bits. Before reading another bit, normalize the partial
sum and retain its checked bound with `Linear.reduce`. Double
that bound and include the inequalities selected by the next
bit. The final sum must be strictly positive.
[Digits.Parts](vox/translate/templates/digits.in) represents a difference of natural
numbers. [Generate](vox/translate/digits.ml) an addition proof with
one carry per binary column. `Linear.finish` closes the impossible
case. A wrong multiplier, carry or cancellation has to survive
both kernels. The search itself contributes no axiom.

At a local binding or call, name an intermediate result once
in the term. Reuse its bounds in the continuation. A proposed
tighter [endpoint](vox/translate/limits.ml) needs its own proof
before `Linear.remember` can make it available. This avoids
copying a tree of sums each time its result is used. The
`--cases` budget bounds execution paths and the multiplicity
of any bound in one certificate. The verifier reconstructs the
term even when the author chose a different budget.

A rational solution can fall between integers. For
[Share.indivisible](examples/arithmetic/share.ml) the false
branch would require `x = 1 - x`. The rational value one half
leaves search open. Report V302 and accept a [case split by
hand](examples/arithmetic/share.antt). Only a concrete integer
assignment that fails on independent evaluation earns V110.

### Completing a generated obligation by hand

The `--goal` template, generated AnTT definition and reported
statement use one [goal builder](vox/translate/goal.ml). For an
exported machine function `f`, a companion declaration named
`proof_f` asks for a definition of `Code.Goal_f` in the generated
module. Its body includes every premise and the exact program and
postcondition. Polymorphic parameters become explicit inside the
type abbreviation. The author's text enters a separate module.
For functions that use the linear arithmetic rules, including
through a helper, the goal supplies equalities to the captured
signed limits and, for arrays, the capacity. These premises
are available even to a proof that does not use them. A function
using only unit steps keeps the earlier general goal. Adding an
unrelated arithmetic function leaves that statement unchanged.

[The auditor](vox/translate/machine_module.ml) requires exactly one discharge per
function and compares the **entire** kernel type of a supplied
proof to the qualified constant. Comparing only a conclusion
would let an author add arbitrary premises. A separate `law_f`
can state additional claims under assumptions the reader must
review. It never discharges a safety or truth obligation.

A pending declaration is advisory in the editor. The editor
continues checking for concrete failures even with a companion.
After the normal proof check rejects an unfinished term, an
[isolated diagnostic run](vox/kernels/log.ml) prints the
local context of each hole at the original file and byte column.
Read the goal from standard output alone. A transport can interleave
progress on standard error between the heading and local bindings.
The diagnostic output has no role in admission or verification.

### A counterexample is a separate result

An unproved order goal gives a candidate branch and the negated
inequality. [Anchor](vox/translate/term.ml) the mathematical
variables at zero, the two actual integer limits and the native
array capacity. Use difference constraints in both directions to
choose feasible small lengths and inputs near zero. For linear
goals try nearby integers and recheck every original inequality.
A sparse list
of exceptions to a default value represents each immutable array.
If the same element would need two values, withhold the candidate.

[Evaluate](vox/translate/example.ml) the typed expressions again,
including discarded values, signed wraparound and short-circuiting.
This pass uses the original operators and operands. Only an actual
failure at the selected expression earns V110. An unsolved goal
without a confirmed input remains V302. Neither path can publish
objects. A successful static diagnosis makes no claim of proof.

[Native replay](vox/translate/issue.ml) runs only on an explicit
`vox diagnose --run`. It checks the object digests, compiles a
separate caller of the public function, and compares the target
width, array limit and result or exception to the interpreter.
For overflowing steps it also computes the individual operation
on the concrete operands. This does not identify which instructions
the optimizer retained. The [tests](examples/bounds/test.t) include
reads that are one element too far.

The [cursor experiment](benchmarks/programs/BOUNDS.md) tests
the compilation boundary separately. It requires byte-identical
interfaces, compiler metadata for native linking and machine code
from a direct build and a checked build. Its client can combine
success bits locally. Changing how many bits get published changes
the cost of the application without changing the cursor's proof.

### Direct visits to an immutable array

[Traversal](vox/reader/traversal.ml) reads the fully applied standard
`Iarray.init`, `map` and `mapi` at the return of a machine
function. Preserve the operation's compiler identity in the
receipt. Use the array parameter for the length and, for
maps, the input at that position. Bind lambda patterns to
these arguments in fresh slots. For a named function, use
the same lowering and precondition checks as an ordinary
call. A second array of the same type and length is still a
distinct input.

Direct visits and parallel calls share a position, length
and checked callback. [Direct](vox/translate/templates/direct.in) supplies a
different observation. It packages the nonnegative length,
safety at every live position and the immutable array of
answers. Each answer satisfies the predicate at that position
and equals the result of running the model with any proof
of safety. `Checked.unique` establishes the latter equality.
The compiler and the standard library's correspondence
between callback arguments and output positions remain
trusted. No scheduler premise belongs to a direct visit.

A direct-only build imports neither `Code.Parallel` nor
the Aurox runtime. A mixed module records `traversals`
and `parallel` separately and uses a single copy of
`Code.Checked`. Replay checks the exact operation, function,
result predicate, length input and support files.

For a [linear counterexample](vox/solver/) keep
the first integer witness. Use a second objective on the
feasible rational tableau to reduce the combined element
count for replay. Check the rounded candidate against every
original inequality. A fractional optimum can fail to give
a shorter integer solution. This search only affects a
diagnostic. It contributes nothing to the proof.

### Agreement with a direct traversal

`[@@vox.same_as f]` names a verified direct plan in the same
module. [Resolve it](vox/translate/conditions.ml) as an earlier
binding and track its compiler identity in the contract.
Require the same data arguments, precondition, result and
length parameter. Keep both names visible when the worker is
public. The pool, job count and grain belong to the worker.

[Reference](vox/translate/templates/reference.in) compares a new direct plan
with the original. The result pairs equality of lengths
with a verified traversal. At each live position ask the
original computation for the very value returned by the
new one. `sameCell` transports that fact to the value in
an independent proof of the original by determinism.
`sameResult` relates the two verified traversals pointwise,
including when the original witness comes from the store
proof of a [private fill](vox/translate/templates/fill.in). Its execution,
writes and publication are still obligations of the first
function. Extra copies happen only in implementations that
explicitly request them.

[The parallel extension](vox/translate/templates/reference_parallel.in) adds
the schedule to this same comparison. It requires success
at every live position. It preserves the scheduler's
treatment of empty arrays and invalid settings. Include it
only for a parallel initializer. A direct comparison needs neither
scheduler proofs nor runtime objects.

Check both callbacks in the same symbolic context. Prove
integer equality by antisymmetry and Boolean equality by
the tested branches, lifting through matching option tags.
[A failed comparison](vox/solver/) can suggest
a branch assignment to the example evaluator. Require it
to produce differing concrete values. In a native replay,
run the complete direct function and worker on the same
immutable arrays. Check the lengths, the first disagreement
and both modeled values. No calls to the reference enter the
worker object through this attribute.

A [serial comparison](vox/translate/templates/reference_fill.in) pairs length
equality with the verified fill. The [range rule](vox/translate/templates/reference_slices.in)
pairs it with disjoint writes and the published result.
Both give `sameResult` the actual witness of the new
traversal. `sameFill` and `sameWrite` relate its cells
to a separate verification of the original. For a
configured range call the checked result retains the
order of rejection before exposing the same guarantee
for admitted settings. The original must be a direct
traversal or a private sequential fill.

[Generate the comparison rules](vox/translate/machine_module.ml) once
per module. Select serial, range and initializer rules
independently. Keep the program, reference, bounds and
literal result predicate in the [audited conclusion](vox/translate/goal.ml).
A handwritten proof has to inhabit the same goal. The
checker supplies the surrounding loop proof.

[Native comparison](vox/translate/issue.ml) counts
every input, requested copy, private array and range
reply before it evaluates either program. The diagnostic
distinguishes the [range](vox/translate/example.ml) in the
counterexample from the one containing the earliest
difference on that input. [The signal test](examples/edges/test.t)
checks the two ranges separately.

### A temporary function selection

`vox functions` runs a small [parser](vox/command/outline.ml) on
the current file or an editor buffer. It reports byte
offsets and makes no claim. `vox check --only name` uses
the typed implementation and signature from a fresh
native compilation. [Follow compiler identities](vox/reader/focus.ml)
back through earlier helpers and the predicates named in
both files. Reject ambiguous top-level names. Excluded
code stays in the native object. The report lists the
omissions, including public exports and initializers.

A temporary request overrides source roots for this
check. The request is part of both the build key and
the audited capture. Replay needs the same `--only`.
Whole-module builds never consume its evidence. Without
a temporary request, a source selection must account for
every top-level Vox annotation. The original source,
typed annotations, objects and proof files remain bound
to the verdict in either mode.

[SSH execution](vox/kernels/check.ml) is opt-in. Only
`ANTT_SSH` in the user environment can select a remote
host. Quote each remote argument separately and leave
standard input for the proof archive. The remote process
runs the same proof script, binary identity checks and
negative controls. The prover host is trusted.

### The first matching position

[Capture the standard search](vox/reader/traversal.ml) by its
compiler identity. The length and the element passed to
the callback come from the same immutable array. Lower
the body to a Boolean direct plan. Keep all data parameters
and the input array position. [The argument checker](vox/translate/conditions.ml)
expects an optional `[@@vox.first p]` to name a Boolean
function of the data inputs and a final integer index.
An exported search exposes the predicate and its name.

[Search](vox/translate/templates/search.in) evaluates a prefix before the next
position. Once the result is present `advance` carries it
forward without running another test. With no earlier hit
the next application can either supply an index or extend
the cleared prefix. Induction proves that a miss rules out
every index. A hit supplies bounds, a true test and a false
test at every smaller index. When a separate predicate is
given, the same statements hold for that predicate.

The [automatic proof](vox/translate/proof.ml) establishes
a sufficient local obligation over every live index.
With no named condition, use determinism to compare the
test with itself. Otherwise prove the criterion's answer
equal to that of the callback. The [generated goal](vox/translate/goal.ml)
retains this condition when a person fills in the local
proof. Standard library iteration order and immutable
access are assumptions.

[Reproduce a failure](vox/translate/example.ml) by evaluating
from the beginning within the case budget. A mismatch
after an earlier common hit is insufficient for a
counterexample. [Native replay](vox/translate/issue.ml)
compares the actual optional answer with an independent
forward scan using the named condition. The replay
budget includes the input arrays. There is no output
array.

### A first matching item

[Found](vox/translate/templates/found.in) keeps the original buffer and
a checked test. Project its length and test to the
index search. Its proof gives a position or excludes
all positions. The value proof binds that **same**
result to a checked read. `Machine.sameCell` identifies
the element even when the two bounds proofs differ.
A miss uses no read. Selection wraps the original
contents in `Some`, including an original `None`.

The postcondition keeps both the witness and the
observation. A single length witnesses the run of
the prefix and the returned value. The result and
the criterion still refer to the original plan.
The library assumption is that `Iarray.find_opt`
visits the input in order and returns the first
matching value or `None`. No additional read is
inserted into the native program.

The typed reader, local proof search and manual cases
share the test with [index searches](vox/translate/templates/search.in).
Only this retrieval operation introduces a second
option around a scalar option. [Native replay](vox/translate/issue.ml)
prints both layers. It compares the returned value
to the item found by a new scan under the criterion.
Different hit positions with equal items alone cannot
justify a claim of different observable results.

### Evidence for a Boolean decision

[Decision](vox/translate/templates/decision.in) reuses [Search](vox/translate/templates/search.in).
A stopping bit selects the first true test for
`Iarray.exists` or the first false one for
`Iarray.for_all`. Map each result to whether it causes
a stop. This transformation is its own inverse, so
the proof can recover the original test outcomes.

The checked program binds the result of a prefix search
to a Boolean. At a stop it returns the stopping bit.
After a miss it returns the opposite bit. The proof
supplies the actual observation, a first stop with
its prefix or a complete traversal with no stop. The
test on the source and the criterion hold with the
same Boolean at each of those positions.

[Each operation](vox/translate/search.ml) names its AnTT
library, marker, result type, stop condition and
assumptions. `[@@vox.test p]` compares a Boolean
criterion at one valid position. A companion proof
can fill in that comparison. A Boolean result alone
does not mean a proposition holds. Reject
`[@@vox.check]` on these searches until the stronger
goal has a proof rule. [Replay](vox/translate/issue.ml)
checks the observed bit using an independent scan.
The search order, immutable input and availability
of resources remain assumptions.

### A universal precondition for a worker

[Resolve the precondition](vox/translate/conditions.ml) on a
direct traversal or parallel initializer. It must be an
earlier unconditional `Iarray.for_all` with the same
argument types and the same array parameter supplying
the length. Resolve by slot, so differently named
variables are fine. The linked declaration identity
and the universal marker travel in the contract.

[Guard.given](vox/translate/templates/guard.in) fixes the stopping bit to
false and names the actual Boolean result. The check
must succeed at evaluating the predicate even when
the result is false. The original worker conclusion
is required when the result is true. The theorem
reuses [Decision](vox/translate/templates/decision.in). Its evidence for
a successful universal search shows that every valid
position passed. At each one, apply a conditional
worker proof to the very same test result. Finally
use the original proof for the traversal, comparison
or scheduler.

The [obligation generator](vox/translate/goal.ml) keeps
the check in the audited type, including a hand proof.
The [automatic proof](vox/translate/proof.ml) uses the
validator's bindings first and the worker's bindings
only on acceptance. The validator must handle all
positions safely. This is stronger than testing a
prefix on rejected inputs.

[Counterexample replay](vox/translate/example.ml) evaluates
the whole precondition before reproducing a bad worker,
within the search budget. With explicit native replay,
the external caller invokes the real validator and
compares its verdict too. Guards are caller obligations.
The native object never gains an implicit scan.

### A caller that discharges a guard

[Resolve both calls](vox/translate/entry.ml) in the typed tree.
The test must be the earlier worker's own universal
precondition, with the same declaration identity.
The two calls must apply the original arguments
in order with matching concrete types. Recognize
the built-in option constructors. On rejection only
`None` is permitted. On success the value of the
direct traversal is passed straight to `Some`.

[Entry](vox/translate/templates/entry.in) pairs the decision plan with the
worker plan. Its conclusion runs the decision on the
input, then selects a single branch. The false branch
needs no worker proof. The true branch returns the
worker's checked buffer, with its length and predicate
on every cell. The [generator](vox/translate/proof.ml)
instantiates the already checked guarded theorem with
the same data. This avoids a second proof of the
validation or the calculation.

The [report](vox/report/) names both calls at
the public function and links to the claim for the
private worker. The native interface can hide both
helpers. The [example](examples/intake/) checks that
no input condition appears at the public call.

### Validating a parallel entry

[Entry.Both](vox/translate/templates/entry.in) lifts a guarded theorem to a
branching call. On a positive result the caller finishes
the proof of the worker and projects the observed value
into `Some`. On a negative result it returns `None`.
The same argument applies to direct and parallel calls.

[Parallel.Admitted](vox/translate/templates/admission.in) specializes the
argument to a parallel initializer with fixed settings.
Each valid reply must satisfy the position's predicate.
The error case implies false. Consequently the proof
can read each value from its reply and build the list
in order. It proves the length by induction, connects
each cell to its callback and uses the scheduler's
observation theorem to identify the published list
for every allowed schedule. The model still assumes
the runtime implements those schedules.

[Read the call](vox/translate/entry.ml) without exposing
the private worker to the client. Keep its settings in
the worker record and its actual position predicate in
the [caller goal](vox/translate/goal.ml). An initializer
with a reachable failure cannot satisfy the claim.
A dead exception branch is allowed with an explicit
promise and a proof that no accepted input reaches it.

### A pool in the accepted branch

[Read the pool argument](vox/translate/settings.ml) after the
ordinary type and signature checks. Check the same slot
at the first formal parameter and the actual call. The
only accepted destination in this branch is the first
argument of the worker. Reject additional references to
the pool. Keep its source location, parameter number,
name and slot for [the report](vox/report/).

[Resolve the worker](vox/translate/entry.ml) with the same
data already checked by the guard. It must accept a pool
exactly when the caller passes one. The guard receives no
pool. The proof terms see only data. The proof still uses
the captured scheduler, with the additional constructor
for a reused batch, its reports and per-slot traces.

The caller owns the pool on one coordinator within
`with_pool`. [Show that requirement](vox/command/vox.ml) on
the public function as well as the helper. Pool lifetime
and exclusive use remain runtime assumptions.

### Data before scheduling settings

[Capture the typed application](vox/reader/pure_term.ml) with its
argument labels in formal parameter order. Accept those
labels only at the checked call. [Resolve each setting](vox/translate/settings.ml)
to its original parameter and reject use in validation,
data or a callback. Require agreement with the worker.
Record the names and source positions at both calls.

[Entry.Dispatch](vox/translate/templates/entry.in) follows the original
Boolean decision. A rejection returns a successful
`None`. [Parallel.Configured](vox/translate/templates/scheduled.in) handles
the other branch. For every pair of settings it uses
the initializer theorem to justify an invalid job count,
an invalid grain or a complete publication. Each error
must match the scheduler's actual decision. The success
witness includes the exact length, ordered values and
a result for every allowed schedule. As for a dynamic
initializer, fixed positive labels simply specialize
a theorem covering all settings.

[The ticket caller](examples/tickets/tickets.ml) passes
two labels and an existing pool. Only data go to the
validator. The pool ownership requirement remains
visible in the report.

### Checking part of a module

[Focus](vox/reader/focus.ml) uses the compiler's identities
for top-level bindings. `[@@@vox.only limit]` starts
a selection. Scan back from those names, adding every
reference in the typed body of an included function.
The language accepted here allows self-recursion and
references to earlier declarations. Require distinct
top-level names. Inner bindings have their own identities.

An attribute argument is outside the typed expression.
Follow the names in proof requests as well. Reject a
marker on an omitted binding and compare the marker
locations against the original file, including nested
expressions. Keep the regular type and expression checks
for the remaining definitions. The default path keeps
the complete module.

[Module evidence](vox/translate/translate.ml) records roots,
included bindings and the name, kind and location of
each omission. [Coverage](vox/report/) counts
unselected functions in its denominator. Initializers
are reported separately. Native compilation still sees
the entire original file, and proof replay checks that
file, the selection and the resulting objects. The
checker never calls the initializer. A linked program
runs it as usual.

### A selection across two typed files

[Compile the interface first](vox/build/builds.ml),
then the implementation. Read their annotations together
so [the selection](vox/reader/focus.ml) can follow the contract
names on a typed `val` as well as those on a binding.
Verify the invocation, source, import digests and native
interface identity on both sides.

[Read the signature](vox/reader/pure_signature.ml) using the
same retained names. Skip an unselected value only
after checking for a proof request on it. Compare all
marker locations with the original interface. Record
the name, location and inclusion of every exported
value in the selection. Keep the full type equality
and contract checks for included exports. Files with
no selection still require the full interface.

[Resolve checked imports](vox/translate/translate.ml) by the
actual interface, the name and the compiler UID.
An unselected export has no proof declaration to
import. The [player](examples/cinema/player.ml)
can call `advance` after establishing its precondition.
The ordinary [application](examples/cinema/main.ml)
can use the same object's unchecked printer.

### Require a public contract at the build boundary

[Expectations](vox/report/) are requests to inspect
a verified report. They supply no fact to either kernel.
The [file report](vox/report/) recovers the effective
clauses after signature resolution from the same capture
whose identity it checked. A public promise includes the
precondition when one applies. Match the exact result kind
and its predicate or the property requested by `vox.check`.

The command verifies or audits each target first. It then
requires a direct result claim for the named public binding
in every occurrence of its compilation unit, including
a repeated provider. A law supplied by an author cannot
stand in for the result. Neither an unchecked export nor
a private helper qualifies. A failed proof keeps its own
diagnostic. A missing contract produces V305 even after
a cache hit. Match before summarizing to retain the
provider contexts.

The cache key stays independent of the requested list.
The check consumes existing judgments and leaves native
objects and the link recipe unchanged. It does not compare
predicate bodies across versions. Review the definitions
and keep checks and linking on a single source revision.

### Compare the definitions in a reviewed contract

[Contract review](vox/report/) starts from the same
[checked files](vox/report/) as a named expectation.
After verifying the result, open the matching native capture
and compare its digest again. Use the public signature and
the implementation together. A definition outside a selection
or a law independent of the requested result has no review.

[The reader](vox/reader/pure_term.ml) resolves local applications and
function values by compiler identity. It retains the defining
UID on each use. The [term description](vox/translate/statement.ml)
follows these references, resolves imported UIDs against the
provider's checked signature and includes the bodies reached
from the predicates. Include the domain, instantiated types,
argument order, result shape, constructor and field order,
integer width and array limit. Identify a recursive reference
by its entry in the table of definitions.

Retain slots and expression order. Omit source locations and
the local names of bound variables. A modular operation keeps
its marker even though the marker's location disappears.
Resolving the compiler identities first lets us use stable,
qualified definition names in the record. Rechecking a file
after a move can produce new UIDs and a new proof while
the record stays the same. A callback application with no
captured body cannot receive a review.

An independent predicate leaves out the implementation that
satisfies it. For `[@@vox.check]` the operation is the rule,
so include its body and the helpers it uses. This is a
structural change detector. It cannot certify the adequacy
of a rule, the equivalence of two different descriptions
or the origin of a digest. Put the reviewed digest under
the same controls as the rest of the build policy.

[The fare exercise](examples/fares/) weakens a private
helper and changes a price. Both kernels still accept the
new result. A build with the reviewed digest rejects it.

### Names in the proof

OxCaml keeps types and functions apart. AnTT has one
namespace. [Type names](vox/translate/type_names.ml) gives a type
that shares its name with a function the suffix `_type` as
soon as a report is read, in the library and its callers
alike. A proof written by hand uses the new name. Replays
and messages about OxCaml keep the original.

### Structural equality

The reader marks `=` on integers, Booleans and variants
without fields with the name of the type. Every other `=`,
and every `<>` except on integers, arrives without one.
[Equality](vox/translate/equality.ml) rewrites it as matches
and fields before anything else looks at the function, so
no later step knows about it. It binds each side once, in a
local variable. A type variable, a function, an array and a
type that contains itself are refused at the comparison.

Generated cases follow what the code examines.
[Splits](vox/translate/splits.ml) opens a field if a pattern, a
guard, a match or an equality reads it, at any depth.
Integers inside records compare symbolically only with the
arithmetic prover. [Groups](vox/translate/groups.ml) sends a
contract or property there if it compares two integers that
can both vary and every connected function has only scalars,
options of scalars and scalar records. The module has to
stand alone. A library's records are plain data for its
callers, so its proofs stay with the simpler prover.

### Types of another module

The reader gives a type from a library its unit as a prefix,
as in `Shape.color`. It reads the constructors and fields
from the compiler's own description. The library's interface
was read before, so its declarations are supported ones, and
its digest has to match the import.

A caller and its library can be proved in two ways. Usually
the caller's proof gets only what the library offers. That
needs types which both already know. [Translate](vox/translate/translate.ml)
picks the other way when a module mentions a library's type,
when a library of machine code has types, or when there
are several libraries of plain data. [Imported](vox/translate/imported.ml)
then copies the types and functions that the caller can
reach, in front of the caller's own declarations. The
rest of the translation sees one module.

A copy keeps its owner in its name. `Shape.color` becomes
`Shape_color`, so two modules can both have a constructor
`Red`. It has the conditions on its callers and no other
rule. The library's claims belong to its own check, which
`proved` in the report requires. A caller's proof depends on
the bodies it copied, so it has to be redone when one of
them changes. Messages and native replays turn the names
back into OxCaml ones, and problems inside a copy are shown
where the caller first needs the library.

A module that others use may have nothing to prove. The
kernels still check its definitions.

### Names for types and constants

A proof about `minutes * hour` needs the value of `hour`, and
one about `seconds` needs to know that it is an `int`. The
reader writes both out before the translator sees the program,
so nothing after it has a case for them.

- [Aliases](vox/reader/aliases.ml) replaces a second name for a type
  by the type, in the compiler's typed program. It follows
  parameters, chains and names from libraries.
- [Constants](vox/reader/constants.ml) writes a constant out where it
  is used, and works out sums such as `60 * 60`. A sum that
  overflows stays as it is, and is reported as V110. A
  library's constants come from its typed program, because an
  interface has only their types.
- [Type groups](vox/reader/type_groups.ml) sorts types that are declared
  together, so that each comes after the ones it uses. Types
  that need each other stay in one group.
- [Nested](vox/translate/nested.ml) gives a list, option or tuple
  that is inside a type's own definition a type of its own.
  [Blocks](vox/translate/blocks.ml) puts everything that needs
  each other into one `mutual` block of AnTT.
- [Induction](vox/translate/induction.ml) writes the proofs. A
  property of a type in such a block needs one for each of the
  others, and [Companions](vox/translate/companions.ml) guesses it.
  A wrong guess can only make the proof fail.
- [Descent](vox/translate/descent.ml) finds the arguments that a
  recursive function takes apart, one or two together. The clauses
  in AnTT then show both.
- [Rewriting](vox/translate/rewriting.ml) lets a property use the
  equations before it. It gives each one a direction in which
  it ends, and leaves out those about other functions. One that
  only swaps things, as `add a b = add b a` does, is tried last.
  It also has the two laws of `@`, with their proofs.
- [Joins](vox/translate/joins.ml) writes what a function that goes
  through a list once does with `a @ b`, and how a test moves out of
  an argument, where a second question about it is settled. If AnTT can't prove such a law, the whole check fails,
  so it only writes one if the function has the right form.
- [Orders](vox/reader/orders.ml) says if a comparison is `compare` on
  the elements, or on the same part of both. Then a sorted list has only
  one form, so [Lists](vox/reader/lists.ml) reads `List.stable_sort` as an
  insertion sort, although the library merges. For anything else the
  answer could depend on how the library sorts, and Vox refuses it.
- [Moves](vox/translate/moves.ml) guesses what such an insertion does:
  `f (insert x l) = f (x :: l)` for a count or a search, and
  `f (insert x l) = f l` for a test of the order. If two insertions
  can change places, a sort doesn't depend on the order of the
  elements: `sort (a @ b) = sort (b @ a)`.
- [Exact](vox/translate/exact.ml) writes two theorems about the function
  behind `=` on a type such as `int list`: it returns true for the same
  value, and only then. So a proof can put one of two equal values in
  place of the other. When no property is left to use, `revisit` in
  [Prove](vox/translate/prove.ml) goes back to the calls so far. Two
  calls with equal arguments have equal results, and if one of two
  equal lists has a known first element, a call with the other can
  follow its definition. This comes last because it costs the most,
  and so nothing that had a proof before takes another way.
- [Collects](vox/translate/collects.ml) does the same for a function
  that collects a list along the way, as in `go (x :: acc) rest`. What
  it starts with ends up behind the rest: `go acc l = go [] l @ acc`, or
  in front as `List.rev acc`, if `go` returns that. As a rule this would
  never end, so it is only for `go (y :: acc) l`. A module without `@`
  gets one for the proof.
- [Flags](vox/translate/flags.ml) is for a truth value that a function
  carries along, as in `go (found || p x) rest`. One of the two values
  never changes again, so `go found l = (found || go false l)`.
  [Carried](vox/translate/carried.ml) finds what a function passes on,
  for both of them.
- [Specialize](vox/translate/specialize.ml) gives a generic function a
  copy for each type that the module uses it with, as `List.map` has
  one for each use. Both provers can say more about the copy.
  Functions that call each other stay generic.
- [Apart](vox/translate/apart.ml) helps a property about plain data
  that has no proof next to integer arithmetic. If a module counts
  `List.rev l` somewhere, the prover for arithmetic gets every
  property about `rev`, although the other one knows more about
  `rev (a @ b)`. So the property gets copies of the functions that it
  needs, which nothing else calls. If that doesn't help, the first
  problem is the answer.
- [Callbacks](vox/translate/callbacks.ml) gives a function a copy for
  each `fun` that the module passes to it, next to integer arithmetic.
  The copy has the body of the `fun` where the test was called, and an
  argument for each variable that the `fun` uses from outside. An
  overflow in it is then a mistake of the caller, who gets the
  counterexample. The author's function keeps its own proof, about any
  test: `Apply` in [Resolved](vox/translate/resolved.ml) is a call of
  such an argument, and two with the same arguments have one result. An
  argument that returns integers is refused.
- [Premises](vox/translate/premises.ml) reads a property with a
  condition as a function from proofs of the conditions to one of
  the conclusion. AnTT's `search` applies it, with a few rules
  about `&&` and `||`. It doesn't use `grind`, which needs AnTT's
  native numbers.
- [Lemmas](vox/translate/lemmas.ml) does the same for arithmetic.
  It takes the arguments of an earlier property from the calls on
  the path, and follows the property's definition. Each way through
  it that returns false is impossible. A proof by induction uses
  the property itself for a smaller argument, also if a function
  between them only passes that argument on. The same help goes to
  every test that needs a proof: a precondition, an assertion, and a
  branch that must be impossible because it raises. The definition of
  a property can have such tests too. Only the properties before it
  help with those, so this ends. If AnTT refuses the
  proof of a property on plain data, this prover gets it once, and
  the saved proof lists such properties as `moved`. A counterexample
  from here replaces the first answer.
- A recursive function that passes on what another one returns, as a merge
  sort does, ends if that is shorter. [Guesses](vox/translate/guesses.ml)
  runs the other function, guesses which of its lists are shorter than its
  arguments, and keeps what has a proof as its rule. The rule compares
  lengths as natural numbers, which can't overflow (`Depth` in
  [Resolved](vox/translate/resolved.ml)). No program can say that itself.
- A property about a function that counts its steps needs the definition
  of the function, but the kernels only see what is left when the steps run
  out. [Grown](vox/translate/grown.ml) writes the body of the function a
  second time, as a proof that one more step doesn't change the result.
  From that, `Code/Steps.antt` shows that the definition is an equation if
  there are enough steps, and that any two numbers of steps that are enough
  agree. A proof can then read the definition for the arguments of the
  property. The property itself is proved for smaller arguments first.
  [Ending](vox/translate/ending.ml) says what gets smaller: the same as in
  the proof that the function ends. These files are only there if a proof
  needs them.
- [Shared](vox/translate/shared.ml) makes one function of those that
  say the same. Each `@` in the source is a function of its own at
  first, and a law about one would not be about the next.
- [Layouts](vox/translate/layouts.ml) keeps types in the same
  blocks for functions with integer arithmetic. A record that
  contains itself becomes a type with one constructor
  ([Record_match](vox/translate/record_match.ml)).
- [Authored](vox/translate/authored.ml) leads back to the types
  that the author wrote. A counterexample runs on that program
  before anybody sees it.

### Functions that are given to functions

A proof on machine integers knows only functions that are called by
name. The [reader](vox/reader/pure_term.ml) writes out the others. It puts
the body of a `fun`, of an inner function or of a partial
call where the function would be called, with a `let` for
each argument, so that every argument is still evaluated once.
[Choices](vox/reader/choices.ml) has the functions of `Option` and
`Result` as the matches that they are in the standard library.
There is a limit on how much code this may write.

The type `result` has no declaration in the program, so
[Standard](vox/translate/standard.ml) adds the compiler's own, and only
if the program uses it. A type with parameters needs to know what
it means that a value fits, for each parameter. In
AnTT it takes that condition as an argument, so one definition
serves `(int, bool) result` and `(bool, int option) result`.

### Patterns and nested values

A type keeps its AnTT type next to machine arithmetic. A
record or a tuple is always known by its parts, because it
has only one constructor. Any other value is unknown until
something looks at it.

A match can test several values at once, at any depth, and
its cases can overlap. [Decide](vox/translate/decide.ml) turns it into
a tree of simple questions, each about the constructor of
one value. A case that several branches reach is written
once and shared. The compiler has shown that the cases cover
every value, so the tree never ends without an answer.

[Eliminators](vox/translate/eliminators.ml) writes what AnTT needs
for each type: a test for each constructor, a split into
cases, a branch that stays lazy, and what it means that all
the integers inside fit in a machine word. Options and
tuples have fixed versions of the same in the library.

The prover looks at a value once. [It splits the
proof](vox/translate/prove.ml) at the first question, with one branch for
each constructor, and then knows the answer to every other
question about that value. In a branch the parts have names,
and each integer among them has its bounds. Two reads of one
array cell have the same constructor, so a branch where they
differ is impossible.

### Reading the program twice

The kernels check proofs about the resolved program. They
can't tell whether Vox resolved it correctly. So
[two interpreters](vox/translate/meaning.ml) run before every proof on
machine integers. One reads what the prover reads. The
other reads the compiler's typed program, before nested types
get names of their own. They run each
function on up to 800 inputs, with the smallest and largest
integers, the constants of the module and arrays of up to
three elements. They have to agree on each result,
and on whether each operation is safe. If they don't, Vox
stops with V501 and issues no proof.

This is a test, and no proof. [Another
test](vox/translate/test/change_meaning.ml) shows what it is worth: it changes
one operation at a time in 700 recorded modules, and at least
three changes in four have to be noticed. Most of the
others don't change any answer.

The model of a recursive function can have a case for each
constructor of an argument, while the proof follows its body.
[Another check](vox/translate/cases.ml) compares the two
expressions. It needs no inputs, so a difference that only
shows for a rare number can't hide from it. The same test
changes these cases too, and has to notice every change.

Both interpreters use exact integers. [A third
test](vox/translate/test/native_meaning.ml) compares each operation with the
instruction that the compiler makes for it, at zero, at the
limits and around their halves and square roots.

### Functions that call themselves

AnTT only accepts a definition that ends, and most recursive
functions on integers don't show that by their shape. So [the
model](vox/translate/model.ml) of `f` is a function `steps₀_f`
with one more argument, the number of steps that are left. Each call to itself
has one step less. Without any left the model is `Checked.stop`,
which has no proof. `f` itself starts with
[`Recursion.plenty`](vox/translate/templates/recursion.in) steps, twice
the number of machine integers. The theorem about `f` has the
same statement as for any other function. It could not be
proved if `f` ran out of steps, so it says that `f` ends.

A list or a tree can be larger than any integer, so its
[depth](vox/translate/eliminators.ml) is added to the steps.

The proof needs a measure: an integer argument, its distance from
`max_int`, the difference or the sum of two arguments, or the
depth of a list or a tree.
[The search](vox/translate/theorem.ml) leaves out each one that
some call passes on unchanged and tries the others in order.
With a measure `m` and a least value `floor`, a
theorem by induction on `n` says that `n` steps are enough when
`m < floor + n`. For a call inside, the prover shows that `m`
got smaller. A choice of measure can only lose a proof. The
kernels check the result.

A caller never looks inside such a function. It gets the result
as a name, with its range and its rule, in the way that it uses
[a promise of a library](vox/translate/prove.ml). The same step
serves the calls inside, where the theorem for one step less
takes the place of the library's proof.

Many functions on a list need no steps. One that first matches on
an argument and passes a part of it to every call [has a
structure](vox/translate/resolved.ml). It is defined by cases on
that argument, and AnTT sees that it ends. Its theorem has the same
cases and calls itself for the parts. The case can name a part of
a part, as `(_, t) :: rest` does. Functions that need each other
can have a structure together, if each passes on a part of its own
argument. Then their programs are one `mutual` block, and so are
their theorems. A function that merges two lists has cases of both:
every call gets a part of the first one, or the same first one and a
part of the second. A property about it has these cases too, limited
to those that fit what its calls get. Such a
definition also helps callers. When a path finds out which
constructor an argument has, the prover follows the
definition for it, and `Recursion.learn` says that the
result is the one that the caller already has. While it follows
one definition it doesn't open others for a smaller part, because
that would not end.

A recursive function inside another one [becomes a
function](vox/reader/pure_term.ml) of its own, next to the one around
it. What it uses from outside comes first among its
parameters. The functions of `List` are [written
out](vox/reader/lists.ml) in the same way, so neither prover has a
rule about them. [A test](vox/reader/test/compare_compiled.ml)
compares 320,295 calls with the compiled program. Some of them are
of [random programs](vox/reader/test/random_programs.ml), with loops,
exceptions and functions inside each other. `List.length`
stops at `max_int`. No list is that long, because each element
takes memory. [The same](vox/translate/counts.ml) goes for an author's
function if each call returns at most the length of its list plus a
constant. Its sums then stop at `max_int` too. A function can also
carry counts along, if every call from another function starts with a
small constant and no other file can call it. This belongs to the
trusted translation.

The same goes for the steps on one path into a tree, as in
`1 + max (depth a) (depth b)`. Each step to a value of the same type
reaches another block in memory, of at least 16 bytes. It isn't done for
all nodes, as in `size a + size b`, because a tree can share its parts.

A tuple or a record can have such counts next to other values, as a
result or as something that a function carries along. Vox first assumes
that every integer in it is a count. It reads the body with that
assumption about the calls inside, drops the parts that turn out to be
something else, and reads the body again until none is dropped.

A sum of up to four counts can't overflow either. A cell of a list takes
24 bytes, so a list has less than 2^60 of them, and `max_int` is
2^62 - 1. Vox lets such a sum stop at `max_int` too.

If a proof about a count fails, Vox
[learns laws](vox/translate/moves.ml) about it: that the count of
`a @ b` is the sum of both counts, and that `List.rev` doesn't change
it. Other functions with an integer result, such as the largest element,
can have a law that the order doesn't matter. If a function carries the
count along, as in `go (n + 1) rest`, a law says that `go n l` is
`n + go 0 l`, and the others are about `go 0`. For the largest or
smallest number, `max` or `min` takes the place of the sum. The law is
then only for an `n` that isn't worse than the start. If two functions always
count the same, one of them is enough. Vox does the same for a count of
what `List.filter` or a function like it returns.

If a property or an `ensures` still has no proof, Vox also tries laws
about tests. `List.for_all f (a @ b)` needs both halves, and
`List.mem x (a @ b)` one of them. What is true of a list with
`List.for_all` stays true of what `List.filter` returns, and what
`List.filter f` returns passes the test `f`.

A function that may raise an exception can need a law about a search:
`List.find_opt f l` finds something exactly if `List.exists f l` is true,
and `List.nth_opt l n` does for each `n` from 0 up to the length. `List.find`
is `List.find_opt` with an exception for `None`, so the same laws help
with it. Like all others, they need a proof before anything uses them.

It looks for one law after another, so that a later one can use those
that have a proof. A property only gets a law if it, or its
rule, calls all the functions in it, and uses it from left to right. These laws come to an
end by themselves, so they come before the author's properties.

A proof that uses earlier properties
[takes them in turn](vox/translate/lemmas.ml): what was possible before
the last use comes first, since every use makes new calls. Of the new
ones, a use that fits more of the calls at hand comes first. One that makes
no new calls can go before all others.

A property with several cases can make several of each path, and then the
search takes too long. So Vox first uses only those that have
[one case left here](vox/translate/outlook.ml), given what the path knows.
Only if that isn't enough does it use the others too. This changes the order
of the search and nothing about what counts as a proof.

A property can be about a function that doesn't call itself, such as
`worth l (maximum a b) = larger (worth l a) (worth l b)`. Then a later proof
first takes `maximum` as closed: it knows that `maximum` returns a value that
fits, and what the properties say. It has one path there, where the
definition has many. Only if that finds no proof does it read the definition.
For AnTT, the program of a function that some proof took as closed is no
abbreviation, so that it stays folded there. All other proofs name it under
`unfolding`. Vox doesn't do this in a module that others use, or with a proof
by the author, because those can look inside too. See `closed` in
[prove.ml](vox/translate/prove.ml) and [theorem.ml](vox/translate/theorem.ml).

If a function with a rule about its result only passes its own list
on, as in `List.filter test items`, then it is itself read as
the recursive function. Its rule is proved by induction in that
way. The invariant of a fold becomes two predicates,
one that the fold requires and one that it ensures. When something
inside goes wrong, [the search for an
example](vox/translate/explain.ml) calls the function around it.

A submodule disappears [before anything else is
read](vox/reader/submodules.ml). Its functions, types and
constructors move to the top level, with a name such as `Heat·set`.
No OCaml name can have this dot, so there can't be two of them. The
compiler has resolved every path, and the reader replaces those that
lead to a submodule. Everything that Vox prints about the program has the
usual dot again. Only AnTT files keep the other one. A program inside
a module gives the same AnTT as outside of it, apart from the names.
A signature gets the same treatment, and so do the paths that lead into
a library. `Oven.Heat.set` is the function `Heat·set` of `Oven`.

If a signature only says `type t`, the proof takes the definition from
the implementation, in the library and in its clients. That is sound,
because the compiled program does the same. But the model can pick a
value that no other file can write. [The reader marks](vox/reader/hidden.ml)
the functions that such a type reaches. Their counterexamples say so,
and Vox doesn't try to run them.

Functions that need each other [come next](vox/reader/together.ml).
One that never calls itself becomes an inner function of the
others, and stays as an ordinary function after them. If all of them
call themselves, [one loop](vox/reader/merged.ml) does the work of all,
with a number that says which one runs. [A copy](vox/reader/copies.ml)
has variables of its own and keeps the rule about its arguments, so
Vox checks this rule at every call in the group.

References and loops [become values](vox/reader/statements.ml)
too. Each assignment gives the reference a new variable. A loop
is a function of the references that it assigns, after the index
of a `for`. When its test fails, it goes on with the rest of the
code, so that part knows how the loop ended. A loop inside another
one can't call it, and returns the values of its references
instead. The invariant is a precondition of this function, next to
what the reader sees by itself about an index or a counter.
The rule of the whole function about its result is also the
rule of a loop in its last step. The upper bound of a `for` may
be `max_int`, so the function stops there before it adds 1.

A function that is taken out of another one is told [what is
known](vox/reader/facts.ml) around it: the simple tests, the range
of an index and definitions such as `let last = n - 1`. It gets the
facts about what it uses, as a precondition that every call
has to prove. A mistake there could make a proof fail, but it
couldn't make a wrong one pass. A fact is only about variables
that keep their values, and never about a reference.

If the arithmetic prover still can't finish, Vox [guesses
rules](vox/translate/guesses.ml) for the functions inside others.
It runs the outer function on up to 300 sample inputs, watches the
arguments and results of the inner ones, and collects what was true
each time: limits near the constants in the code, and the order of
two values or lengths. An integer inside a tuple, a record or an
option counts too. For an option, the limit only says something about
`Some`. Then it tries to prove all of these at
once, drops the ones that fail, and starts again until the rest
hold together. A search ends at the first thing without a proof. If
that isn't a guess, a patient search goes on past it, so that no guess
stays only because nobody came to it. They become ordinary preconditions and rules of
the inner functions, and the whole module is proved again with them. A
wrong guess can't get into a proof, because nothing takes its
word for it. The search has a budget of paths for each outer function,
and starts only when a proof would have been refused. If it doesn't
help, the first error stays. The prover for data doesn't have it.

What follows a `for` loop is read twice, after the last round and
for no round at all. Both ways call the same functions, so a
program with ten loops in a row has ten of them.

A division by a negative constant and `land`, `lsl` and `asr` with
a constant [are written](vox/reader/pure_expr.ml) with the
arithmetic that both provers know. They are exact at the limits,
because integers have two's complement.

An exception outside a parallel callback is like `assert false`.
The proof has to show that nothing gets there, so its
arguments don't matter and nobody has to catch it. In the last step of a
callback, `invalid_arg` is still an outcome.

A module of plain data that compares integers can go to either
prover. The one for arithmetic knows more about their order, and it finds
counterexamples. The one for data can find an induction
about several functions without any rule. So
[Vox tries the first](vox/translate/translate.ml), and gives the
functions of a failed proof to the other. A module with proofs by
hand keeps the goals of the prover for data.

A counterexample with a list is [made
smaller](vox/translate/smaller.ml) while the same thing goes
wrong. An integer becomes 0, 1, -1 or 2 if it can, or else one of
the program's own constants.

If a call leads to another one of the same function with the same
arguments, it never ends, because these functions always do the
same for the same arguments. [Vox looks for one](vox/translate/explain.ml)
among the likely inputs before it asks for a proof that the
function ends. It never runs such a program.

After a match on `l`, a proof can meet both `f l` and `f (x :: rest)`.
[Vox carries the answer](vox/translate/prove.ml) of one call over to the
other, with the equation of the match. Without that, a property about
one of them says nothing about the other.

[The comparison](vox/translate/meaning.ml) of the model with the typed
program follows up to 300 calls, and skips an input that
needs more.

### Characters and strings

In a proof, a character is its code, and a string is an
immutable array of codes. Bounds, loops and searches need
nothing new. `s.[i]` and `String.length` arrive as the reads
of an array, and `Char.code` disappears. `Char.chr` does too, after
[a test of the range](vox/reader/pure_expr.ml) that raises the same
exception. Changing the case is such a test and an addition.

Two limits differ. A character lies between 0 and 255,
[on every machine](vox/translate/templates/characters.in).
Each input, each byte read and each result carries that
range. So a counterexample always has characters that exist.
A string can be longer than the longest array, so its length
is only bounded by `max_int`. An array as long as a string is
refused for the same reason.

Two strings are equal if they have the same length and the same
bytes. [A recursive function](vox/translate/equality.ml) goes
through those. It tests its position against both strings, so it
needs no rule about them. For AnTT, two strings with the same bytes
need not be the same value, because an array there also has values
outside its bounds. So a proof can't put one in place of the other.
If a proof needs them, Vox shows [laws](vox/translate/moves.ml)
instead, by induction on the bytes that are left: a string equals
itself, `a = b` is `b = a`, and `a = b` with `b = c` gives `a = c`.
It shows the same for a type with strings in it. Two more laws are
about the bytes: equal strings agree at each position, and nothing
is left to compare after the end of one. To use the first, the search
takes the positions from the reads of both strings on the branch.

A match on constants becomes [a chain of
tests](vox/reader/constant_match.ml). The compiler has shown
that the cases cover every value, so the last one needs no
test. An interval arrives as all of its members and is put
back together. A constant further inside a pattern gets a
name, and [the guard](vox/reader/pure_term.ml) tests it. If it is in one
of several alternatives, each of them becomes a case. A comparison with a constant string tests the
length first, then each byte. That is why the constant has
at most 64 bytes. The [samples](vox/translate/samples.ml)
include every string that a function compares with, because
no other input would reach the code behind such a test.

A constant that is a value itself is [its length and a list of
codes](vox/translate/characters.ml). The length is written out
and not counted, so a proof about it needs no steps for the
characters. `Digits` proves once for each code that it is a
byte, and the strings mention that proof by name.

An array or a string can be inside a record, an option, a
tuple or a declared type. `Machine.Cells` is its condition
there: the length is at most `max_int`, and each element
fits. The array limit of the machine is left out, because a
caller only has the condition of the whole value. A length that is
read from a record can still be bounded by a test.

What a function promises is about its whole result, except for
the loops that fill an array. Theirs is about each element.
[`Fragment.result`](vox/translate/fragment.ml) is the one place
that decides this, for the proof, the statement and its audit.

### Induction over an immutable input

[Traversal](vox/reader/traversal.ml) retains the identity of
`Iarray.fold_left`, its array parameter and its initial
expression. Bind the accumulator and position separately.
Read the element at the current position even if the
callback discards it. Apply the actual lambda or named
function. Require one accumulator type throughout and a
direct return of the fold. It can be a Boolean, an integer,
an option of either, or a record of integers and Booleans.

[Fold](vox/translate/templates/fold.in) builds a checked program for each
prefix by recursion on a natural number. At length zero
it executes the seed. At a successor it binds the value
of the previous prefix to the operation on the next
element. The state can have any type, and `fits` says what
being in range means for it: both limits for an integer,
the same for each integer inside an option or record, and
nothing for a Boolean. `Verified` asserts the invariant and machine
bounds at every prefix, and supplies a length equal to the
buffer's length with a proof of the result predicate on
that execution. The library implementation and stability
of the immutable input are assumptions.

[The solver](vox/translate/loops.ml) generates a proof of
`Checks` in three parts. Establish the invariant, preserve
it for an arbitrary bounded accumulator at a live index,
then use it at the actual length to prove the postcondition.
The induction uses the same Boolean computation for the
hypothesis and the conditional step. An unmarked fold
uses the constant true predicate in addition to the range
check. A named invariant receives the data parameters,
number visited and accumulator. It can remain private.
A caller precondition still belongs in the signature.

A failed step can involve a state the program never
reaches. Search separately with lengths zero, one and
two starting from the seed. Require concrete replay
through the original typed expressions before reporting
a program error. Otherwise keep the proof obligation.
Only the induction can establish the full claim. The
native diagnostic also calls any public predicate and
compares the returned value or exception.

### A private counter

A verified update loop begins by allocating a fresh
integer reference and ends by reading its contents.
[The reader](vox/reader/counter.ml) recognizes the standard
library operations by compiler identity. It allows uses
of the private binding only as a dereference or the
destination of the last instruction on a branch.
Allowing an alias, another mutation or a call with the
reference could invalidate this substitution.

Read the seed once. Bind the index and the old count in
two distinct slots. In a branch that does nothing the
new value is the old one. A write returns the value of
the right side. Increment and decrement carry the usual
signed arithmetic checks. The resulting expression is a
step of the [same recurrence](vox/translate/templates/fold.in) used by a
left fold. The typed tree retains the allocation, loop,
writes and final read.

[Interval.Valid](vox/translate/templates/interval.in) shows that the inclusive
upper bound fits, even at zero length. It identifies the
visits in both directions with the indices of the input
and shows that the next index fits. [Iteration](vox/translate/templates/iteration.in)
combines that proof with the fold theorem. With a step
predicate the update proves two things about one result,
the next invariant and a relation between old and new.
For each live position the proof instantiates this
relation at the actual prefix and the actual next step.
The implementation can keep the invariant private.
A step predicate is part of the public promise.

The trust boundary includes the OxCaml compiler, the
correspondence of the typed reader to these operations,
ordered execution of a forward loop and the semantics of
a fresh local reference. The rule assumes successful
allocation, no interruption and stable inputs. It gives
no permission to update shared state.

### Filling a scratch array

[Loop](vox/reader/loop.ml) shares the complete range and
terminal branches between local references and arrays.
[Fill](vox/reader/fill.ml) accepts an integer or Boolean array
from `Array.make`, indexed by the length of the very
input visited. The initial value is a literal or scalar
argument. The only binding uses are a terminal write
to the current index on every path and a final
`Iarray.of_array`. Reads, aliases and early publication
fail in the typed reader. Branches, local names and
assertions lower to the checked expression for the
stored value. No partially written array enters a term.

[The theorem](vox/translate/templates/fill.in) uses the interval proof and
the standard direct calculation to obtain actual checked
values at every address. For any initial value, it
constructs a sequence of stores. At each step just the
address for the current index changes to its computed
value. Induction shows that **every** such sequence has
the correct values before the current position and the
filler after it. When the number of writes equals the
length, the contents agree with the immutable result at
every valid index. A handwritten proof can focus on the
property of the computed value at one live index.

The reader and compiler remain trusted. The new
assumptions are fresh storage, a write changing just
the addressed slot and a faithful final copy, as well
as the earlier assumptions about loops and inputs.
Replay charges the scratch array and the result to the
element budget. The proof is silent about sharing an
array under construction and about physical identity.

### Disjoint writes into one batch

[Fill](vox/reader/fill.ml) can also recognize a private array
filled by [Scheduler.map](aurox/scheduler.ml). The loop
bounds have to be the actual callback arguments, ending
one before the exclusive upper bound. The writer uses
only the loop index. A worker may read neighboring inputs,
call checked helpers, test branches and use assertions.
Every successful branch writes one value. The result array
cannot be read, captured by a helper or published early.

[The native build](vox/build/runtime.ml) checks both
scheduler interfaces, the compiled dispatcher and the
direct reference to the implementation in the caller.
Modules using ranges also carry `aurox__Scheduler` and
its source annotations. A unit using only `Parallel.init`
keeps the smaller link set. The range adapter maps one
call to each chunk, with a scheduling grain of one for
those calls. The user-supplied grain counts elements.

[The proof](vox/translate/templates/slices.in) shares the immutable plan and
result predicate with a direct loop. A schedule describes
completion of the range calls. A trace numbers writes in
any interleaving. Each one belongs to an iteration of the
writing range. A completed range must have executed each
of its iterations once. From these facts the proof gets a
unique write for every live position. Its proof of the final
contents follows an arbitrary cell through all the writes,
starting with any filler. An increasing sequence of indices
provides a witness even when the trace is empty.

This relies on faithful compilation of the accepted loop,
the scheduler assumptions, visibility after completion,
noninterference of writes at distinct addresses and a
faithful immutable copy. Replay charges the input, output,
private storage and the array of unit replies. A failing
witness records both the output position and the range
containing it.

A single native object can contain a direct traversal,
a parallel map and a range loop. [Use the full link
order](vox/build/store.ml) regardless of the selected
function. Preserve the native dependencies in `linkRuntime`
when compiling a selection. Check the runtime object
digests again on replay. The `parallel` proof field
describes only calls reached from the selection.
An excluded call can require the Scheduler object
without adding a theorem about its behavior.

### Sharing a polymorphic predicate

[Resolve each promise](vox/translate/conditions.ml) after
checking the interface. For a machine function the
predicate may be more general than the type required at
this use. Apply the [ordinary type matcher](vox/translate/instance.ml)
from the predicate to the entire argument list and the
Boolean result. Keep one meaning for every repeated type
variable. A result, a position, or the old and new values
of a step are arguments too. Signature inclusion still
requires the full declared implementation type.

The marker retains its compiler identity. Record the
substitution when it differs from the ordinary type
parameters. [Goal generation](vox/translate/goal.ml) uses
it both in the human proof template and in the expected
kernel statement. Each reached call also instantiates
its precondition at the actual argument types, which
can differ from the parameters of the guarded function.

Machine code imports the option constructors as
`some₀` and `none₀`. This leaves `some` and `none`
available to a user. In a mixed module, the generated
data equations use the same constructor names. The
pure data renderer distinguishes them before combining
the two groups.

### Parallel callbacks

In the [readings program](examples/parallel/samples.ml) the
operation to prove is the caller of `Aurox.Parallel.init`. The
earlier array theorem takes a deterministic function of an index
as an input. Here the checker has to produce that function from the
compiled callback. It must preserve failure as well as success.

#### Identify the call

When the standalone compiler needs Aurox, [build the library](vox/build/runtime.ml)
from the captured sources in that same private tree. Keep the
wrapper and parallel units, including the exact native annotations
and the typed interface. Use the same reader on all of them. The
compiler diagnostic that asks for the module only triggers the
build. Admission requires a resolved [path and value UID](vox/reader/parallel_call.ml),
the imported interface CRCs, interface bytes, matching compiler and
target limits, the checked worker protocol and the scheduler's
arithmetic trees. The scheduler cursor needs room for the number
of chunks plus retiring workers. Check twice the array limit
against the signed maximum.

An isolated scheduler build keeps binary annotations and disables
debug paths in its private native objects. The latter otherwise
embed the temporary working directory on macOS. The released
Aurox build flags are unchanged. [Publication](vox/command/vox.ml)
binds the nine files for the wrapper and Parallel to the client.
A range call also binds all five Scheduler files. Compare them again
during offline verification. Link `aurox.cmx`, `aurox__Parallel.cmx`,
`aurox__Scheduler.cmx` when used and the caller, in that order. Separate callers can share this
pair when their runtime artifacts agree.

#### Find the result of an arbitrary worker

[Read the worker](vox/translate/program.ml) in the input environment
extended with one position. The length must come directly from
a parameter. Variables have compiler identities, so a local
binder cannot grant a read of a different array with the same
spelling. No operation in the fragment can mutate a capture.
The implementation records parameter positions and failure
literals, including their exact bytes. Sharing an input between
two parameters is allowed. Stable contents and validity of opaque
elements are caller obligations.

The safety model uses a predicate transformer. Safety alone
does not supply a value to put into a result slot. For example,
a transformer that accepted every postcondition would also
accept a false one. [Checked.Program](vox/translate/templates/checked.in) pairs the
transformer with a proof about it. Once one postcondition holds,
there exists a value such that for **every** postcondition the
transformer holds exactly when that postcondition holds of the
value. Choosing equality to one such result as the postcondition
proves uniqueness. The proof composes over sequencing, branches,
signed steps, comparisons and immutable reads. `sameCell` removes
dependence on the particular evidence used for a read.

A worker returns a value or raises `Invalid_argument` at the
current position with a literal message. This is a terminal
outcome. It cannot serve as an escape from an unchecked operation.
A worker with no failure expression must succeed. The stronger
`[@@vox.check]` request on a Boolean array always requires success
and a true answer at every position. A [handwritten law](examples/parallel/samples.antt)
can relate the result to that position and the original input.

#### Publish in index order

The [parallel theorem](vox/translate/templates/parallel.in) constructs a natural
length equal to the signed array length and a function of natural
positions. At every live position, the function meets the worker
postcondition and agrees with the unique computed result.
Placeholder entries outside the range are unobservable.
`Verified` also requires positive jobs and grain. It quantifies
over inline execution and every completed batch with positive
worker count bounded by jobs and chunk count. For the latter,
the existing `init_ok` proof turns the joined snapshot into
`some (sequential f zero n)`. Sequential evaluation stops at
the first failure. The safety proof covers even later workers.

[The generator](vox/translate/parallel.ml) renders the reviewed
scheduler on the captured arithmetic expressions. It exports
four data types referenced in the new contract. [The audit](vox/translate/machine_module.ml)
compares all twelve relocated statements to the existing lock.
A manual term retains the exact generated goal. A separate
`law_f` must conclude `Parallel.Verified` with the compiled
program as the plan argument. A mention in a premise or in the
desired property is insufficient. Architecture and source
identity are checked by the driver. Both kernels check the
mathematical implications under the recorded assumptions.

The `vox-parallel-1` record lists the admitted calls, captured
parameters, exceptions and runtime units. In addition to trusting
the compiler and typed translation, it assumes successful resource
allocation, atomic cursor claims, visibility at join, termination
and projection of execution to the stated traces. The observation
excludes timing and backtraces. For a [caller-owned pool](#caller-owned-worker-pools)
also require the report and lifetime conditions. Asynchronous
cancellation and nested scheduling remain outside the fragment.

For `V110`, [replay one position](vox/translate/example.ml) on
sparse values in the editor. An explicit `--run` also computes
the batch's first failure and compares the public native call
against it, checking literal message bytes. An overflow can be
hidden by a different position. The probe also tests the
arithmetic independently. The replay budget limits allocation
only. It cannot suppress a static witness or discharge a proof.

### Ordinary editor buffers

[The language server](vox/command/language_server.ml) distinguishes known repository
units from ordinary workspace files. Versioned full-text changes
can supply both implementation and signature. Recheck the current
implementation when an open interface changes or closes. Publish
the exact diagnostic on a faulty signature and describe the
dependency from the implementation. Ignore older changes and
unrelated workspace paths. Map UTF-8 byte columns to UTF-16
positions before publication.

Build one [private inspector](vox/translate/issue.ml) for the
session. Check its identity and the compiler file stamp on entry
and exit. Rebuild when the tool, compiler or driver inputs change.
Use the single compiler configuration query for version, integer
width and standard library. A fresh directory still isolates each
typed program, native object and imported interface check. Reuse
applies only to diagnostics. A proof, build or explicit native
replay reads the tool bytes without this editor cache.

### Local module builds

[`vox build`](vox/build/store.ml) selects an immutable result by
content. Its inputs include the caller and provider roles, all
sources and companions, the total automatic case budget, the
driver snapshot, the reviewed policy and the [tool identities](vox/kernels/tools.ml).
Read the compiler configuration, executable and assembler paths,
the reader packages and compiled interfaces, the AnTT frontend
and core executable hashes and the pinned standard library. A
small pool overlaps independent reads. Worker count and timestamps
do not determine which theorem holds.

On a miss, prove in a private sibling directory, compare the inputs
again and check the result offline. Set the directory recorded in
the verdict to its final absolute path before a single directory
rename. A simultaneous winner has to pass the same audit. On
a hit, require the exact build record. Recheck the captured native
compiler identity, generated terms, statements, claimed trust,
current sources and all object digests before returning a path.
A damaged entry is an error. A failed attempt supplies no path.

The audit of a hit searches for the proof again. A new entry doesn't
need that: its files are compared with the proof that both kernels
have just checked, if sources, compiler report and settings are still
the same. This halves the time of a check with a long search.

The store is local to a trusted builder. It offers no authenticity
against replacement by a party that can also rewrite the records.
It assumes a stable machine, operating system, tool installation,
dynamic libraries and search paths for the duration of a command.
A caller must link the returned files before any further edits.
The key covers a file and every library under it. An edit to any
of them compiles the callers again, since the native optimizer
can copy library code into them.

[A second store](vox/build/store.ml) holds kernel runs. Its key
has the generated files, the claims, the driver, the policy and
the tool identities, but no OxCaml source. When all of these are
equal, both kernels would repeat the same work, so the new build
takes the earlier log and audits it as if it were new. The report
names the earlier build in `replaySource`. The editor, single
files and projects share this store. A run enters it only after
its whole build passed the audit.

[Measure the build and the application separately](benchmarks/programs/INTERFACES.md).
The build driver requires agreement on every generated module,
checked statement and native file across fresh proofs and repeats.
The execution driver compares the direct compiler output to the
checked object files before linking them. The route and tree
experiments share one [batch runner](benchmarks/programs/runner.ml).
Include the worker pool in the allocation profile. Time the
warmed loop separately.

### Several checked roots

A [manifest](vox/build/manifest.ml) contains one ordered
`modules` list. An entry selects a file, or a file and the
libraries it calls. Sort them by dependency and share one
project node between all the callers of a library. Report a
cycle with the files that form it. Restrict entries to ordinary filenames in the project
directory. Reject repeated JSON keys, ambiguous case and duplicate
targets. Look up the same
optional interfaces and proofs as for a direct file command.
The project owns no compiler or prover flags.

[Take a snapshot](vox/build/builds.ml) of all selected sources,
including the libraries under each target. A library with claims
is checked once, even if the manifest does not list it. Fingerprint
the current tools once for the lookup. The key for one target is
its single-file key. Give the available jobs to targets
that need new proofs, splitting the Dune and AnTT budgets between
them. Queue work beyond the requested concurrency. Replaying one
changed client can use every requested job. Fresh entries recheck
their tools before publication. A hit still audits the inputs,
generated terms, object bytes and claims. Keep the reporting order
independent of completion order.

[Assemble](vox/build/store.ml) just the linkable objects, the
argument file and the project record. Determine the link order
from the manifest, with a provider or scheduler before the first
client that uses it. Require identical interface, optimizer
metadata and object bytes for each shared unit. Copy the bytes
after checking them against the audited records. Reconstruct the
NUL-terminated arguments from the actual directory and the
verified order. Use absolute names. An ordinary `ocamlopt.opt`
can consume the file with `-args0` even if a directory contains
spaces. The launcher itself is a native test, outside the proof.

The digest of the project record selects an immutable result under
`projects/`. Check the result even if another process won the
rename. Check the manifest and input digests again before replacing
the selection for this project. A failed attempt can leave valid
individual module results for the next build. It cannot select an
incomplete program. The same trusted local store assumptions apply.
Use a fresh store to replay everything.

Offline verification starts from this record and reconstructs
every target from the current source, driver and policy and the
recorded tool identity. Require the same toolchain throughout,
check the original module evidence and reassemble the expected
record. Compare the complete set of files, arguments and object
digests. The [editor](vox/command/language_server.ml) uses the last local selection
only for stale source hints. An in-memory edit to a provider,
signature or companion rechecks its open clients, including the
client's own unsaved buffers. Keep unsupported operations, typing
errors, concrete failures and open goals ahead of a stale warning.
Neither a hint nor the absence of a hint proves anything.

### The rule and the program in one file

An author can keep a rule as an ordinary OxCaml function beside the
code it is about. In [the first example](examples/first/decision.ml), `wanted`
is the rule, `keep` the program and `agrees` a marked property that
compares them for every input. A same-stem AnTT file can add laws
about either. The [test](examples/first/test.t) changes the program and
the law, and expects a refusal that names the right one.

For [the TypeSec client](https://github.com/querygraph/typesec/tree/v1.1.0/oxcaml/vox),
Vermod checks that the supplied Rust and OxCaml files match the
rendered tables. It asks Rattle to prove a closed client that returns
zero only on agreement with all 52 rows, and gave the same
specification to Vox 0.7.2. The two checked programs share a finite
observation. This establishes no equivalence between the two proof
kernels or between arbitrary Rattle and OxCaml programs.

TypeSec constructs a vault with this selector at the trusted store
boundary. It checks authority before querying the store and resolves
each proposed ID against a distinct occurrence in the original
ranking. It checks eligibility, clearance and the result limit
before disclosure. The selector proof covers order and completeness
relative to the supplied array. Storage, audit and conversion to
the frozen rows remain host responsibilities.

[The external vault driver](benchmarks/recall/vault.ml) links the
installed packages and compares replies on two deterministic
rankings. It times the same call again with a store that returns
the already ranked records. The second measurement still includes
authorization, conversion to immutable metadata, selection and
disclosure. Only the separate search measurement reuses a frozen
array. A pool can live across requests. The snapshot belongs to
one visibility context.

### Aurox package and command

`dune-project` declares two packages. `aurox` is the library alone and
needs no prover. `vox` is the command. `make vox-install` installs both.
The command contains the library's sources and the reviewed descriptions
of its [contracts](vox/contracts.json), so `vox explain` works anywhere. A
program that uses Aurox is checked against the sources in the command.

The [Guide test](examples/vox/test.t) compiles each client with only the
installed library. The [Guide checker](vox/dev/guide.ml) compares the
complete source listings with the tested files. It binds links to
the source revision recorded on the imprint and includes the design
directly from `VERIFIED_OXCAML.md`.

### Fresh domains

[Worker](vox/reader/worker.ml) recognizes the control flow of `Parallel.init`
by resolved identity. Every expression on the fresh-domain path must
match, from the jobs guard through the serial branch, private cursor,
tail-recursive claim loop, worker creation, coordinator run and join.
[Slots](vox/reader/slots.ml) checks the allocation, the single store of the
callback outcome and the ordered gather. The structure rules out other
references to the array and the worker closure. [Client](vox/reader/client.ml)
recognizes a single pure caller in the native probe annotation. Its
callback returns its index and it passes no pool. The `Some` branch
is identified but its dispatcher has no proof here.

The AnTT model separates four obligations.

1. [Claims](vox/proofs/Claims.antt) assigns each index to exactly
   one chunk by division. [Init](vox/proofs/Init.antt) connects that
   index to the interval evaluated from the actual expressions.
2. [Schedule](vox/proofs/Schedule.antt) projects a schedule onto one
   index. Its phase is waiting, held by its claimant or written. A live
   claim advances the cursor. Only its owner can write. A terminal miss
   advances the cursor and retires one participant. While this slot is
   held, at least its claimant must remain active. Other participants
   may finish in any order. The induction proves the slot is waiting
   when claimed and written when everyone has retired. The cursor bound
   includes all terminal misses. Replay requires twice the array limit
   to fit in an integer.
3. [Slots](vox/proofs/Slots.antt) gives a single permission to the
   pair of cells at one index. A valid write sets exactly one of
   them. Freeze is a proof obligation without a runtime scan.
   A missing, duplicated or escaped permission anywhere blocks publication,
   even after an earlier exception.
4. [Init](vox/proofs/Init.antt) reconstructs the array from the phases
   at join. The published result agrees with sequential evaluation,
   including the exception at the least failing index. This allows a
   total deterministic callback returning either a value or an exception.

The compiler, recognizer and translation of this fixed control flow
to projected traces are trusted. We assume successful allocation and
fork, linearizable atomic increments, returning workers and join visibility.
The result is a safety theorem conditional on completion. It excludes
observable effects, backtraces and allocation identity. The
[schedule explorer](vox/suite/schedules.ml) separately interleaves individual
claims and stores for small concrete inputs, merging worker permutations.

### Recording a value or an exception

On the parallel path, [Parallel.init](lib/parallel.ml) keeps
a single mutable array private to the batch. A worker acquires
the batch mutex on its first success. The first such worker
creates the array with a real result as the initial value,
so the compiler can use the appropriate array representation,
including a flat array of floats. Every worker caches a
reference and writes only its own indices. No callback runs
under the lock.

The same comparison reduces failures twice. Each worker keeps
the least failing input index with the actual exception raised
there. On exit a worker with a failure reports once under the
mutex. Index `n` means no failure. After join the coordinator
raises the winning exception if present. Otherwise it copies
the finished array with `Iarray.of_array`. At most one lock
acquisition per worker for successes and one for failures are
needed. The inline branch still calls `Iarray.init` directly.

[Worker](vox/reader/worker.ml) and [Slots](vox/reader/slots.ml) check the
complete function with the same typed rules as the dispatcher.
The [proof](vox/proofs/Slots.antt) assigns one logical write
permission per index. It rejects duplicate, missing and
escaped writes. A tree of indexed exceptions describes both
local and shared comparisons. For any tree with exactly the
same failures as the callbacks, the proof recovers the least
index and its exception. The result is independent of the
shape of the tree, reporting order and any seed that could
remain in a failed position.

The [assumptions](vox/suite/contract.ml) include array operations,
disjoint writes, exception handling, mutex visibility and
completion. The typed rules connect the code to the model.
This does not prove the compiler, garbage collector or memory
model. Other schedulers have separate representations.

### Reusable workers

[Mailbox](vox/proofs/Mailbox.antt) projects one dispatch onto a selected
worker. Posting under the mutex assigns it one task. Picking up a task
leaves the counter unchanged. Reporting under the lock, including on
failure, consumes the worker's one outstanding contribution. Reports
from other workers also decrement the counter. It equals the number of
other outstanding tasks plus one until the selected worker reports.
This proves a positive count at decrement and a drained mailbox at zero.
The failure model preserves an error through later reports, gives
the coordinator's error priority and clears the saved error on delivery.

[Protocol](vox/reader/protocol.ml) consumes a closed pattern of typed nodes,
tracking a compiler identifier for each role. A change to a callee, the
mutex, labels, branch structure, handler, argument or tail call is grounds
for rejection. Local spellings are irrelevant. [Pool](vox/reader/pool.ml)
applies those rules to the entire dispatcher and adapter, emitting
source locations and operation names in definition order. These sites
describe the code. They are not a sequential execution of the threads.

[The pool proof](vox/proofs/Pool.antt) checks the generated operation
lists against the supported monitor. The completion count plus the
number of reports equals the number of extra workers. The coordinator
leaves the wait loop only at zero. Every report follows the task's last
write. Unlocking the reporting mutex publishes those writes to the
coordinator acquiring it, including through intervening critical sections.
The history induction covers a worker inside or outside the selected
prefix, both error paths, reuse and shutdown. On normal return from the
standard adapter the report count supplies the number of worker exits to
`init_ok`, with one additional exit from the coordinator. A custom
adapter needs a separate proof before it can use this rule.

The trusted translation includes the mapping from recognized code to
the mailbox transitions. In particular we assume ordinary mutex and
condition semantics, nonnegative feasible worker counts, successful
runtime calls, one synchronous owner and no asynchronous cancellation.
Progress needs fair scheduling and terminating tasks. The safety proof
does not require any particular wakeup order. [The linked probe](vox/probe/pool_probe.ml)
uses an independent lock to observe worker identities and batch numbers.
[Contracts](vox/suite/contract.ml) lists the required claims. After successful
cold replay, changing the wait and release order in the generated input
must cause a type mismatch at the monitor theorem.

### Streaming reader

[Stream](vox/reader/stream.ml) consumes the native definitions of
`Record_stream.block_size`, `append`, `string`, `decode` and `iter`.
The checked entry uses a string and positive `jobs`. A [reader
operation list](vox/proofs/Reader.antt) preserves the order of the
coordinator's effects and the custom dispatcher. This is the only
accepted adapter besides `Parallel.with_pool`.

- [Source](vox/proofs/Source.antt) represents each byte as LF or a
  non-LF byte. The `Cuts` relation requires copied slices to cover the
  input exactly, ending immediately after LF or at EOF. Splitting those
  blocks yields precisely the whole string's lines, including empty
  records and an unterminated final record. Each line consumes a byte,
  so the line count fits whenever the string length fits.
- [Blocks](vox/proofs/Blocks.antt) checks the long-branch search offset
  including its intermediate addition. It applies the initializer
  theorem to a total decoder at each block index. The result is the
  list of decoded blocks in input order. A syntax error is a decoded
  value. A thrown exception inside a worker is a different failure.
- [Banks](vox/proofs/Banks.antt) tracks two distinct output allocations
  and their contents. A position owns one scratch buffer and one output
  sequence. Only the worker that owns that index can mutate them. The
  coordinator may release the previous bank during overlap. It cannot
  refill inputs until reports cover all workers. If the coordinator
  fails before helping, it waits for the workers and exits without
  publishing the current output. Partially drained storage is abandoned.
- [Emission](vox/proofs/Emission.antt) allows arbitrary deterministic
  transitions on consumer state. The observation includes each line
  number and value, the final state on success and the first failing
  line, value and exception on failure. Continuations after failure
  are discarded. This is why a later malformed record cannot mask an
  earlier bad reference, even if decoded first.

The trusted boundary includes the projection onto these transitions,
the runtime assumptions for the pool, faithful string search and copying,
successful allocation, and `Record.next` producing exactly one value per
line without retaining mutable input. The theorem assumes an ordinary
non-reentrant consumer. It does not verify the JSON implementation, a
consumer's internal invariants, channel I/O or asynchronous exceptions.
The replay also runs [the native integration suite](test/reader_test.ml)
against the very same release build.

### Aurox histogram

[Aurox](aurox/) builds independently. It compiles the same scheduler
source under a different unit name. Capture compares both source files,
their resolved arithmetic, worker and pool operations, target and spans.
Only unit-specific UIDs can differ. Aurox has no dependency on the
LeanOx library. [Parallel](aurox/parallel.mli) exports the reviewed
initializer, range arithmetic and an abstract pool. It hides the
dispatch closure and unrelated scheduling primitives.
[Signature checks](vox/reader/signatures.ml) require an abstract pool,
the exact argument labels, result layouts and type identities in both
public interfaces. The concrete handle cannot be forged by supplying
a no-op closure in well-typed client code. Coordinator exclusivity
and dynamic extent are caller obligations.

[The module reader](vox/reader/aurox.ml) checks the public and implementation
forms of `Scheduler.S`, import digests, direct ascriptions, the functor
parameter and both applications. Its one implicit coercion is the
compiler's alias of a scheduler argument to the same resolved path.
The callback allocates inside the call, reads only the shared input
and its own table and hands that table to the caller exactly once.
The coordinator allocates a different result after the map returns.

[MapRanges](vox/proofs/Ranges.antt) states what the caller sees. Some
ordered family of slices flattens to the original input. The result is
the sequential gather of the callback on those slices, including first
exception behavior. [Partition](vox/proofs/Partition.antt) proves this
concatenation for the half-open ranges using take and drop. The
[adapters](vox/proofs/Adapters.antt) prove the same contract for the
direct, fresh and pooled paths using the initializer results.

`Scheduler.map` exposes the same range computation with an optional
caller-owned pool. `Histogram.count_with_pool` applies the original
functor to an anonymous module capturing that pool. The inspector
checks the local application, actual pool identity, unchanged jobs,
grain and callback, plus the call to the resulting module on the
original string. The `count_on_pool` theorem composes the receipts and
slot traces of one batch with the histogram theorem. `inline_ranges`
covers jobs too small to dispatch. Only workers and their mailboxes
persist across calls. Each call owns all its tables.

[Histogram](vox/proofs/Histogram.antt) uses the public contract without
any scheduler-specific premise. [Bins](vox/proofs/Bins.antt) models a
table by its values at 256 finite indices. One update increments the
selected cell, preserves all other cells and fits the machine bound.
The functor checks each incoming range before any unchecked access,
including when used with another scheduler. For nonempty ranges,
`private_access` proves the bound for the string index and byte code.
The table has exactly 256 cells. Its length and element ownership are
checked in the typed loop. The public merge retains array checks.

[Traversal](vox/proofs/Traversal.antt) models two ascending loops.
The first reads four keys at offsets 0 through 3 from `lo + 4 * j`
and increments their bins in order. Equal keys still produce separate
increments. The second handles the remaining zero to three bytes.
`group_bounds` checks the division, every multiply, addition and byte
index, including the start of an empty tail. The upper loop bounds
are exclusive endpoints minus one. Zero gives the signed value −1
and zero iterations. We trust the compiler's ascending loop semantics.

The inspector checks simultaneous key bindings and resolves the uses
of each distinct binding in order. `scan_steps` constructs a group
and tail execution for every interval. `walk_result` proves that
every completed execution agrees with a one-byte scan. The reduction
contract requires this traversal for each returned piece.

[Reduction](vox/proofs/Reduction.antt) checks each intermediate addition
and proves equality to the frequency of each byte in the complete input,
even when every byte has the same value. The grain and requested domain
count must be positive. We require space for 256 bins, input length at
most the array limit, successful allocations, terminating callbacks and
the scheduler assumptions above. Standard string, character and array
operations, the typed translation of loops and ownership, the compiler
and runtime remain trusted. File I/O and the CLI are outside the claim.

### Ordered selection

[`Ordered.filter_map`](aurox/ordered.ml) returns a prefix of the
visible results in input order. Let a range contain `w` rows and
the caller request `k` answers. Anything past the first `k` hits
in this range already has `k` predecessors. Its value cannot enter
the global prefix. Its evaluation can still raise an exception.

With several domains and a grain of one, the initializer publishes
one decision per slot. For wider ranges the scheduler publishes one
buffer of `min k w` cells per range. A worker writes successive hits
to its private buffer. Unused cells stay empty. Every callback runs,
even for zero capacity. A separate cell records the first exception.
The worker raises it after finishing its range, and the initializer
selects the first failed range in rank order. With one available
domain the same visitor prepends the first hits to a list, reversing
it once on success. The single-domain test uses `Parallel.capacity`,
the same runtime limit the scheduler uses. Invalid grains and job
counts still reach the scheduler's checks.

The collector treats a flat result as one immutable part. On the
other path the buffers are mutable only during their private scan.
The [typed inspector](vox/reader/selection.ml) checks the two permitted
length and read primitives, their arguments and every transition
including the failure handler. It also checks the resolved scheduler
and pool, capacity, bounds, cursors, budget and final reversal.

| Obligation | AnTT argument |
| --- | --- |
| Preserve duplicates and the tail after a sparse range | [Packing](vox/proofs/Packing.antt) proves that every prefix up to the limit is unchanged, even when a part has fewer than the requested number of hits. |
| Keep the write cursor inside its array | [Writes](vox/proofs/Writes.antt) derives the size and each legal transition from the original input slice. |
| Supply a present hit to every list insertion | [ListScan](vox/proofs/ListScan.antt) reuses the write trace and proves the list visitor agrees with the original collector even after an exception. |
| Read only published cells in rank order | [Collection](vox/proofs/Collection.antt) relates the two cursors to [the flat specification](vox/proofs/Selection.antt) and bounds the total number of cells by the input length. |
| Report the least error even with a full buffer | [Outcomes](vox/proofs/Outcomes.antt) composes first failures across concatenated ranges. [Compact](vox/proofs/Compact.antt) proves the eager scan has the sequential observation. |
| Run with or without worker reuse | [RangeOrder](vox/proofs/RangeOrder.antt) specializes [the scheduler proofs](vox/proofs/Adapters.antt) to the bounded scan. `selection_result` covers that case, direct slots and the list. |

These results assume a terminating deterministic callback, immutable
inputs, no observable side effects, positive grain and job count, a
nonnegative limit and the scheduler's resource assumptions. The typed
translation, standard option and array operations and `List.rev` remain
trusted. Completion times, backtraces and memory exhaustion are outside
the observation.

### First matches with a total callback

[`First.select`](aurox/first.ml) traverses a stable list on the
caller. The list itself is the remaining work. A tail call drops one
occurrence. Only a hit spends one unit of a positive budget. A private
accumulator holds hits in reverse order. Both exits reverse it once.
This needs space proportional to the answer and no index arithmetic.

The [compiler reader](vox/reader/first.ml) checks local identities, both
constructor matches, the call on the current row, tail arguments and
the resolved standard operations. Five operand positions admit two
choices each. The [decoder](vox/suite/run.ml) requires the complete event
sequence and maps each choice to a closed AnTT expression. Only these
terms can enter the walk. The editor and the kernel see the same
choices. Ten structurally different programs fail in the inspector.
Renaming a local preserves the equations. A stale annotation fails
the source check.

[Prefix](vox/proofs/Prefix.antt) is the common mathematical
observation of eager and early selection. In
[First](vox/proofs/First.antt) a single walk produces an answer and
a logical decision count. `direct_collect` equates the answer to the
common collector for every starting accumulator. `direct_visits`
equates the count to a specification over optional values. No machine
counter is assumed. The proof relies on the typed traversal, standard
list semantics, a total pure decision, successful allocation and a
stable input. It makes no bound on time spent inside the decision.

### Keeping an acquired view

[`Snapshot`](aurox/snapshot.mli) hides the representations of a store
and a view. Each store holds one atomic pointer to a fresh cell. The
cell is itself an atomic initialized exactly once. Its identity
distinguishes equal values. The [typed reader](vox/reader/snapshot.ml)
checks the private aliases, constructor, two loads and one conditional
publication. The signature check rules out an exported write to a
view. The caller still owes immutability of the reachable data.

The outer load fixes the read. The compare-and-set fixes either
outcome of a publication. In [AnTT](vox/proofs/Snapshot.antt) a
store's successful installations have distinct natural numbers and
a foreign view has a separate case. The logical table of old values
lets `snapshot_history` quantify over every retained view and every
finite sequence of attempts. `snapshot_no_aba` excludes a second
success from the same token even after restoring the old value.
`snapshot_select` connects a held view to the first matches of its
original list. The runtime stores no sequence number and retains old
cells only while referenced. This model assumes linearizable atomic
operations with publication visibility, fresh identities and normal
garbage collector reachability. It proves neither scheduler fairness
nor progress of any particular writer.

### Independent searches on one view

The typed [First reader](vox/reader/first.ml) binds the exported `select`
inside `batch`. It requires a single `Snapshot.read` outside
`Parallel.init`, the full request length, exact pool and scheduling
arguments, a lookup in the input array and selection on the shared
rows. The request index and limit are operands in
[Batch](vox/proofs/Batch.antt). Two accepted changes give V108 and
fail different equations. Eight other edits change the supported
shape. Both native units' interface CRCs and file digests must
agree with the client's imports.

`batch_answer` instantiates the held-view result at each request.
`batch_order` is an induction over a contiguous range of requests.
Its reference uses the original ranking, full filtering and each
request's own limit. Inline execution uses this law directly.
`batch_fresh` and `batch_pooled` compose it with the joined-worker
and mailbox results. These claims require valid array bounds, a
live coordinator and total decisions with no observable effects.

### TypeSec recall

The [recall client](examples/typesec/recall.ml) instantiates the
decision function. The full Vox check builds its test executable
with the [pinned TypeSec module](examples/typesec/policy.json) and
the same `Aurox.Ordered` interface. The [capture](vox/suite/policy.ml)
checks both imported interface digests against the producing units.
It records the native annotations, objects and executable. The
standalone Aurox package stops at the generic collector.

[Finite](vox/reader/finite.ml) recognizes three closed variants and three
exhaustive matches. For each input tuple it checks the typed pattern,
in declaration order, and reads the actual constructors on the right.
There are 16 label pairs, 32 combinations of five flags and four
disclosure modes. [The decoder](vox/suite/policy.ml) accepts one answer per
input and emits equations from a closed vocabulary. Only the arguments
determine the corresponding reflexivity proof. [Policy](vox/proofs/Policy.antt)
defines the meaning independently by level rank, priority of failures
and a reporting flag. A changed answer must fail at its own theorem.
The same three changes are retyped against the native interfaces
and produce editor counterexamples. The editor has its own reference
function and supplies no proof terms.

[The client inspector](vox/reader/recall_client.ml) resolves field UIDs and
lexical bindings. It recognizes the calls, branch bodies, ID projection
and arguments of `filter_map`. It retains five Boolean projections, the
two label arguments, reporting literal and constructor groups with
their source spans. [The decoder](vox/suite/policy.ml) accepts only a
closed alphabet and an exhaustive partition of each datatype. The
terms in [Operands](vox/proofs/Operands.antt) interpret the projections
and preserve both the reason and disclosure. Swapping two tests can
preserve the final ID list and change a reason.

[Patterns](vox/proofs/Patterns.antt) interprets clauses in source order.
It checks every verdict and disclosure constructor, including Redact
when the normal search policy suppresses it. The outer option represents
a successful match. The inner option carries an ID or a refusal.
[SourceRecall](vox/proofs/SourceRecall.antt) relates this interpreter to
[Recall](vox/proofs/Recall.antt) for every input. It derives the total,
ordered, prefix and hidden-insertion results for `Selected`, which covers
all three collector paths. Repeated IDs preserve their occurrences.
The consumer takes a prefix **after** suppression.

The [editor](vox/translate/product.ml) checks the argument lists and branch
assignments independently. A witness names the first conflicting field
or pattern and gives concrete call inputs. Seven well-typed mutations
exercise these witnesses. Four also enter the proof checks. After a
clean replay, Vox prints and rechecks the elaborated core module, then
changes one named definition at a time. Each kernel must reject the
corresponding proof with a type mismatch. The original proof term and
statement stay fixed. Surface elaboration failures are tested separately.

[RecallPrefix](vox/proofs/RecallPrefix.antt) relates the indexed
callback to an independent specification over the original ranking.
The inline case uses sequential evaluation. Fresh workers supply a
joined trace. The pooled case uses the mailbox reports and per-index
traces to obtain the same observation. `InsertDenied` keeps every
old row in order and permits insertion only when the independent
predicate is false. `insertion_ok` turns that relation into
`InsertHidden`, so `recall_hidden` gives equality of every returned
prefix including duplicates. [RecallRanges](vox/proofs/RecallRanges.antt)
connects that same fact to the bounded collector. `range_recall`
returns the specified prefix. `range_hidden` permits different
partitions and different execution paths before and after inserting
denied rows.

The trusted translation relates the checked shapes to the model.
The ranked snapshot, truth of the facts and authority of the caller's
clearance are inputs. The result concerns the list of IDs. It does
not certify an index, a ranking algorithm, a vault, logs or timing.

### Early access to a ranked result

The [ranked client](examples/typesec/ranked.ml) accepts arbitrary
physical rows. Projection yields no candidate on a query miss and
the existing immutable Recall.row on a match. Only a successful
`Recall.decide` can enter the branch calling `reveal`. The typed
reader checks every argument and the binding passed to First.select.
It records each payload action. The checked imports of Recall and
First must agree on the interface CRC and file digest.

The [AnTT model](vox/proofs/Ranked.antt) distinguishes a missing
decision, a refusal and a permitted projection. `ranked_action` rules
out the missing decision and proves when the program requests the
payload. `ranked_prefix` and `ranked_visits` replace the compiled
decision in both components of firstWalk with the independent
predicate. `ranked_eager` relates the ID specialization to any
accepted eager execution on the same matches. This last statement
requires the bounded array preconditions of the eager contract.

The [vault adapter](examples/typesec/vault/vault_adapter.ml) uses
TypeSec's unmodified 1.1.0 interface. The vault authorizes and the
store filters before invoking the selector. The selector visits
records as needed and returns IDs. Only the vault releases content,
after rechecking each visible occurrence against that same list.
The adapter is a tested boundary. Correct facts, clearance and time,
the ordering supplied by the store, and audit remain assumptions.
The proof makes no claim about a query's own access to record content.

[Ranked_store](examples/typesec/vault/ranked_store.ml) offers a
second persistence implementation using the same public Store.t. A
read captures the ID map and time index in one load. An edit rebuilds
only the changed paths and retries from the current view on conflict.
The store shares TypeSec's matching predicate. Independent tests
compare its order and updates to Store.in_memory, including the
sequential default batch and a write during a vault read.

[Batch_vault](examples/typesec/vault/batch_vault.ml) groups
independent reads of the same content query. Each read enters the
normal TypeSec policy engine. A native effect pauses its selector.
The coordinator keeps the continuations, store records and authority.
It prepares per-reader facts only where retention answers differ.
An all-expired deadline bounds earlier deadlines. An all-live
deadline bounds later ones. These inclusive comparisons use the
TypeSec 1.1.0 rule that a deadline expires at equality. Both bounds
are discarded at the end of this call. Workers
return only IDs from metadata. The coordinator resumes the original
vault reads in order, or discontinues pending reads on an exception.
This adapter requires a fixed query, validity, target and purpose.
It shares one store result, including an error. The selector wiring
and time projection are separately tested at this boundary.

The worker takes the [Queries](examples/typesec/queries.ml)
representation. `Shared` contains a single immutable Recall.row.
`Timed` contains one per authorized request. The [reader](vox/reader/queries.ml)
recognizes the two constructors, type arguments, typed match,
`Iarray.mapi`, the reference to Recall.decide and the call to
First.batch. It extracts the index used in the timed lookup and
the clearance passed to the policy. Both operands can be deliberately
changed for V109.

[Queries](vox/proofs/Queries.antt) lifts `source_decision` to these
observations. A missing match cannot count as a refusal. For each
entry the answer equals the independent permitted ID, followed by
the prefix law for this reader. `queries_order` rewrites every
request in an arbitrary range. Inline, fresh and pooled results
all agree with this specification. The proof assumes a complete
array of correctly projected facts for every Timed row and agreement
across readers for every Shared row. The native tests use alternating
expiry even when successive readers have the same clearance.
[Whole-vault measurements](benchmarks/first/) compare independent
and grouped reads with shorter serial prefixes. They isolate the
cost to writers with paced updates and sustained blocks.

## Parallelism

1. Native lexing identifies commands. Parsing uses a bounded set of domains. A syntactic dependency walk assigns each command a rank above every earlier declaration it references. Shadowed names can impose unnecessary ordering. Each layer elaborates against an immutable environment, then the coordinator publishes the new declarations. Each command has a disjoint sequence of term ids. The checker still enforces source visibility.
2. [Record_stream](lib/record_stream.mli) reads exports from channels
   and strings. The coordinator fills up to 64 reusable buffers, each
   targeting 16 KiB and finishing the last record even on a short
   read. Workers treat the bytes as read-only until the batch joins.
   [Record](lib/record.ml) parses canonical applications and binders
   in place. The grammar cannot consume a newline. Each closing brace
   must end the record or the worker finds the entire line and passes
   it to JSON. Only decoded values leave the worker.
   [Reader](lib/reader.ml) resolves the previous batch in file order
   while workers decode the current one. Two sets of growable arrays
   alternate roles. Each worker fills an exclusive slot. The coordinator
   clears each array after delivering its records, retaining its capacity.
   The sets swap only when both passes finish. A single worker still
   flushes the previous set before the swap. Only this coordinator writes
   the term arena and [id tables](lib/export_ids.ml). For integer
   links the table records how many consecutive ids map to their
   successor. It verifies each mapping on insertion. After the first
   exception, explicit pages hold the rest of the dense range. The
   same pages hold all dense ids for other value types. Sparse ids
   use hash tables and metadata wrappers share the underlying
   expression. The first error is reported in source order. Dune uses
   the same reader for the bundled prelude and primitive reference.
   `check -` reads the same channel format from standard input.
   With `--oracle`, both readers open one temporary copy of the
   stream. `Frontend.temp` removes it even if either reader rejects it.
3. Kernel jobs read a frozen name map and immutable array. An atomic fetch-and-add assigns chunks dynamically. The caller also participates. The coordinator joins workers and gathers results in original order. Work is bounded by the requested domain count and the runtime recommendation. Single chunks stay on the calling domain.
4. The writer batches 64 declaration groups at a time. Mutual groups remain intact. Each batch has independent interning tables and a disjoint arithmetic progression of ids. The coordinator flushes results in order, retaining at most twice the requested domain count of completed batches at once. This trades some sharing across batches for deterministic parallel encoding.
5. The library uses `Domain.spawn` at one boundary because callbacks use libraries without OxCaml portability annotations. Callbacks must not mutate shared data. The kernel’s reduction caches and scratch arenas are local to a single job. This convention still requires code review.

[Parallel.init](lib/parallel.ml) shares a private result array on the parallel path. For a nonempty input of length `n` and grain `g > 0`, workers claim chunk numbers below `1 + (n - 1) / g`. Chunk `k` starts at `g * k` and writes `min g (n - g * k)` consecutive slots. Claiming a number before multiplying by the grain keeps the arithmetic within range even for very large grains. After every worker finishes the batch, the caller raises the exception from the smallest failing index or copies the result in bulk. This avoids per-chunk result lists and per-item result wrappers.

`Parallel.with_pool` reuses workers across batches of one operation. Source discovery uses its pool for parallel parsing when only one file is ready. When several files are ready, each worker parses one file sequentially. Binary discovery, decoding export lines, elaborating dependent layers, finding executable dependencies and writing export batches each have their own scope. A single coordinator grows the pool on demand and assigns a callback to each participating worker under a mutex. Workers sleep on individual conditions between batches. The coordinator waits for all participating workers before reading the result slots. On return or exception it signals shutdown and joins every worker. Generated executables use the same code for successive batches of JSON calls. They release idle workers before processing a short final batch that can use its spare domains for array operations.

[Scheduler.lean](proofs/Scheduler.lean) proves that the assigned intervals cover every live slot, contain no out-of-range slot and cannot overlap for distinct chunk numbers. The model uses natural numbers and assumes unique atomic claims and completed workers. The proof covers the range arithmetic. The runtime's atomic operations, joins and the correspondence between Lean and machine operations remain trusted. The [compiled test](test/compiled_test.ml) checks the same input ranges in both implementations, including the largest array length without allocating such an array.

## The evaluation kernel

`leanox check` verifies definitions, theorems, opaque constants and axioms with [Nbe](lib/nbe.ml), a checker that evaluates instead of substituting. The design follows slean's evaluation kernel. The typing and conversion rules are those of Lean's `type_checker.cpp`. Inductive types, constructors and recursors go through it as well. The substitution checker in `type_checker.ml` handles quotient
signatures and reconstructs recursor shapes when evaluation could erase
syntax. The elaborator also uses this checker. For exports,
`LEANOX_KERNEL=subst` selects it throughout.

**Two views of an export.** The child link in `Term.shape` and the
expression in `Env.declaration` are type parameters. The reader resolves
references and validates all records once in source order. Elaboration
needs `Term.t` links and the binder annotations. A normal NDJSON check
uses [Export_store](lib/export_store.ml) with dense integer links.
Applications and binders occupy unboxed entries in fixed-size pages.
Other nodes retain their original payloads. The graph freezes when
reading ends and remains available to every domain.

Both inputs use the same export checker. Definitions, theorems, axioms
and opaque declarations go through evaluation. Inductive blocks,
quotients and comparisons with pinned primitives need the original
syntax. Each worker reconstructs that syntax on demand with a private
memo. Unresolved names survive for diagnostics. The alternate
`LEANOX_STORE=1` check keeps its own inductive and recursor algorithms.
The [equivalence test](test/export_store_test.ml) compares the frozen
words, side tables, reconstructed declarations and diagnostics.

**Frozen terms.** [Store_pack](lib/store_pack.ml) visits the terms
reachable from declarations, children first. It writes them directly
into the store's reserved arrays. A temporary array maps each positive
arena id through the environment's high-water mark to its packed id
plus one. Zero means unseen. Scratch and outlying ids go in a separate
table. Neither the traversal order nor sharing depends on source ids
being consecutive.

The [store](lib/store.ml) uses five 32-bit words per term off the heap.
They hold a head (kind, universe flag and loose variable range), three
operands and a support mask for loose variables. [Store_node](lib/store_node.ml)
computes these fields from the children for exports and `.olean` files.
It returns an unboxed record so each destination can write the words
directly. In-memory terms reuse their existing loose range and universe
flag. Both formats share the rule for computing the last declaration
line a term depends on. Both loaders validate projection indices and
bound variable ranges before conversion to signed 32-bit words.
The range takes the bits above the six flags and kind bits. Its
maximum occurs at a bound variable, so checking just those leaves
suffices. Visibility is one integer comparison. Every
domain reads the frozen terms without synchronization and the collector
never scans them.

**Proofs stay in their files.** Proofs account for 78% of terms on Init
and 57% on Lean. A theorem points to a module and a root object.
[Olean_expr.Make](lib/olean_expr.ml) reads the object layout once for
three targets. [Olean_segment](lib/olean_segment.ml) builds frozen terms,
[Olean_walk](lib/olean_walk.ml) collects proof dependencies and
[Olean_proofs](lib/olean_proofs.ml) decodes private terms on demand.

The walk memoizes each object's set of references to declarations of its
own module. Imports precede their users. The kernel checks visibility
again on every declaration, so a missing edge can only cause rejection.
The walk records resolved names and stops at terms the segment already
owns. The loader chooses how to share the rest according to the
lifetime of the result.

- `On_demand` keeps proof-only objects in their files. Within one
  worker session the object memo shares them across proofs. Direct
  checking never has to prepare independently relocatable blocks.
- `Independent_blocks` records the first proof in the segment's object
  table. A second distinct proof promotes the subtree to the frozen
  store, following Gruszka's pack. Every remaining expression belongs
  to exactly one proof. Cache construction freezes 2.28 million terms
  on Init and 8.37 million on Lean, compared with 1.60 and 7.20 million
  during direct checking.

Modules with proofs stay mapped. The loader drops their resident pages
after the walk and the last reader drops them again after decoding.
`Compact.drop` uses `MADV_DONTNEED` on Linux and remaps the file at the
same addresses on macOS.

**The worker's arena.** Frozen terms occupy the start of a reserved
array with space for 2^31 − 1 term ids. Workers claim chunks of 2^16
ids above them from a free list or an atomic counter. Each arena
numbers levels, lists, literals and universe names after the store's.
For a file-backed proof it allocates pages of the object memo on
demand, seeding each page with the loader's resolved names and terms.

`Nbe.reset` returns the chunks and forgets the session's tables.
The last session returns its chunks at the end of the check. A table
that survives a reset must never retain an arena id. For example,
`arena_wides` lives for one session and `masks` stores only argument
masks.

**Values.** A term is never rebuilt. `eval` takes a term, an environment of values and a universe substitution to a weak-head value. A binder becomes a closure (term, environment, substitution), so beta reduction is one environment push and universe instantiation rides on the closure. Values, environments, levels and level lists are hash-consed in arrays owned by one worker: equal computations are one value and structural equality is an integer comparison. An application is its head and a run of arguments in a shared spine pool, hashed as a whole. The weak-head reduct, the full reduct and the type of a value are stored in three words beside it, so a lookup is an array read.

**What makes it fast.**
1. Workers reuse facts across declarations even when scheduling takes
   them backwards in the order. The kernel checks the visibility of
   whole terms before consulting inference caches. A worker drops its
   session after 2^17 values, or 2^16 with more than two store workers.
2. Free variables are reused. Going under a binder of the same type again yields the same variable unless that one is still in scope, so what was learnt about the body the first time still applies.
3. An argument that the function's codomain does not mention is never evaluated. The support mask of the codomain decides. Most arguments of a proof are proofs, which no type mentions, so most of a proof term is checked without being evaluated.
4. A closure keeps only the environment its term reads: `trim` cuts the environment to the term's loose range and puts a placeholder in slots outside the support mask. Closures that agree on what they read are then one value. The store's mask covers 30 variables; for a term whose range is wider, `wide_support` walks it once for an exact 60-variable mask, kept for every session, so closures deep in a large proof context are still shared. Without it, `Std.Iter.toList_intermediateZip_of_finite` made four times slean's comparisons, each over closures that differed only in variables they never read. `LEANOX_TRACE=1` prints the heads of every comparison that misses the cache, for diffing against slean.
5. An application spine is evaluated, checked and typed in one pass over the Pi chain of its head's type: one environment push per argument and one evaluation of the final codomain, with no closure per argument.
6. The type of a lambda is a `vpit` value: its codomain at an argument is the type of the body there. Checking a lambda never builds a codomain term.
7. Applying a function to several arguments pushes them through a run of lambdas without creating the closures in between, from a per-worker argument stack. The hot path does not allocate on the OCaml heap.
8. Every environment keeps all of its values side by side in the slot pool, outermost first, so finding a variable is one comparison and one read. A push whose environment ends at the top of the pool writes only the new value there (on Init 42% of new pushes); one on an environment pushed on before copies it first (Gruszka's layout). Pushes are interned: on Init 35 M pushes make 7.5 M environments, and without interning evaluations rise 20%. Hash-consed cons lists (a lookup walks) were measured 4% slower on Init.
9. Applying an application to more arguments hashes and compares the joined spine where its two parts already are, and copies it only for a new value.
10. `eval`, `infer` and `trim` results go through small direct-mapped caches ([Memo_cache](lib/memo_cache.ml)) that forget on collision. Conversion results are kept exactly ([Int_table](lib/int_table.ml)).

An open term may reuse an inferred type across environments when
every variable the term reads has the same value. The worker stores
the last environment and type in one `Memo_cache.Pair` entry keyed by
term and inference scope (safety mode and applicable universe scope).
The two results share one lifetime and come back as an unboxed pair.
The exact inference cache and this cache have distinct slot types.

**Trust.** Native arithmetic on literals is used only after `Primitive.check` has compared the definitions with the pinned ones, as before. Universe parameters are validated when a term is checked, and a cached check of a term that mentions universes is reused only by declarations with the same parameter list. Evaluation is only applied to terms that have been checked, and every beta step, unfolding and conversion draws from the declaration's step budget.

[Kernel_nat](lib/kernel_nat.ml) applies Lean's `LEAN_NAT_MAX_SIZE`
to kernel literals and arithmetic. The size is in bytes, rounded
up to a whole 64-bit limb, with at least one limb per numeral.
Power and left shift check the exponent or shift count and estimate
the size before allocating. The default selects the existing
arithmetic operations for ordinary literals, successors, sums,
differences and products when their own allocation bound suffices.
Both kernel evaluators share the primitive registry. The runtime
and generated code use [Natural](lib/natural.ml) directly and keep
their existing allocation bound.

**Loading.** [Olean_store.load](lib/olean_store.ml) numbers constant
names, gives each module to one domain and lays the resulting segments
end to end in parallel. The loader never builds a heap graph of terms.
[Olean_order](lib/olean_order.ml) resolves duplicates by Lean's
`subsumesInfo` rule, groups blocks and puts dependencies first. Where
two realized theorems subsume each other, the first wins so that its
proof's dependencies are relative to the right module. Members of an
inductive or mutual block share one line in this order.

The substitution checker checks quotient signatures through
[Store_bridge](lib/store_bridge.ml), which materializes only declarations
looked up via `Env.fallback`. Explicit roots, `--oracle` and
`LEANOX_KERNEL=subst` use the original loader.

**The store cache.** [Store_cache.load](lib/store_cache.ml) opens a
cache per root and search path. A hit needs only read access. On a miss,
[Cache_io](lib/cache_io.ml) tries to create the temporary file first.
If that fails, workers decode proofs on demand and skip the work of
making them independently relocatable. Otherwise the loader builds
the proof blocks, closes the file and renames it into place. It releases
the original mappings once it has reopened and validated the new file.
A failed write leaves the original store usable. Set
`LEANOX_CACHE=off` to disable caching or name a directory to override
`$XDG_CACHE_HOME/leanox`, `~/Library/Caches/leanox` on macOS or
`~/.cache/leanox` elsewhere.

The term and visibility arrays start on 64 KiB boundaries. Each maps
privately at the start of its address reservation, leaving the space
above it for workers. Marshal stores metadata and the proof index.
The reader derives `ops`, `cases`, `matchers` and `known` anew.

[Proof_block](lib/proof_block.ml) writes the terms of a fresh arena
in allocation order. References point to frozen terms or to earlier
entries in the block. Each term carries its head, operands, support
and `latest`. Workers read a block with `pread` into a reusable buffer.
They reserve its ids in one batch, filling the current chunk before
claiming more. A block needs only the starts of its chunks to relocate
references in one pass. `Store.map_operands` is the common description
of which fields to translate during assembly, writing and reading.

`tools/cache_compare.exe FILE.olean [session]` compares the result to
direct decoding, including ids, every term word, visibility, levels,
lists, names and literals. Sessions of one, 64 and all proofs exercise
different patterns of arena reuse.

*Validity.* The prologue holds a magic, the format version and the identity of the writer (a digest of the format and the LeanOx executable's path, device, inode, size, modification and change times): another build ignores the file. The header holds the root, the search path, every module the closure imported with the file it resolved to, and for every part of every module (`.olean`, `.server`, `.private`) its device, inode, size, modification and change time, taken as soon as the files are open. A run checks that every part is unchanged and that every import still resolves to the same file through the same search path (`Olean.locate_module`, so a module newly shadowing another in an earlier directory is noticed). A write to a file changes its change time, which only root can set back. Then the file itself: its length, the section bounds and alignment, a 63-bit hash of the header and one of the whole body (four lanes of the xxHash64 round, read with `pread` in parallel 16 MiB pieces: 15 ms for the original 570 MB Lean cache), and only then are its bytes unmarshalled; block indices, theorems' blocks and section lengths are checked against each other, and relocation checks every reference of a block against what precedes it. Any failure, a missing, truncated or corrupt file included, rebuilds it (`test/olean.sh`). A write goes to a temporary file in the same directory, renamed over the old one, so concurrent writers each leave a whole file and readers see an old or a new one, never a mix.

*Trust.* The cache is trusted as the `.olean` files are: its hashes detect damage, not forgery, and whoever can write it can make LeanOx accept anything, since the terms and proofs it holds are what the kernel checks. It lives in the user's own cache directory, as writable by the same people as the user's toolchain; point `LEANOX_CACHE` elsewhere, or turn it off, where that does not hold.

**Work the kernel skips.** Before unfolding a definition or reducing
a recursor, two applications of the same constant at equal universe
levels and the same arity can agree by congruence. The kernel tries
their arguments within a step budget (`attempt`, `probe_args`). This
lets separately allocated copies of a recursive computation agree
without evaluating it. If the probe fails or runs out of steps, the
kernel remembers the attempt and continues ordinary conversion.
Different branches can give the same result on the selected input.
[The recursor test](test/recursor_test.ml) covers both outcomes.

During lazy delta reduction, each side can remember applications it
unfolded, including abbreviations. If the opposite side reaches that
exact interned value, the two reductions meet. If only the heads
match, the kernel still compares the arguments. The short history is
local to one comparison. Forgetting an entry only loses an opportunity
to stop early. The [delta test](test/delta_test.ml) exercises both
directions and a mismatch with the same head.

For closed terms the kernel recognizes a fully applied Nat
primitive from its head and arity before evaluating its operands.
If only one side has such a head, unfold the other side first when
possible. This can expose the same arithmetic expression on both
sides. Matching applications get the existing bounded argument
comparison. Failure falls through to ordinary arithmetic and delta
reduction. The operation table and numeral limits are unchanged.
[Wrapped.lean](test/data/Wrapped.lean) exercises both directions
and a control proof that requires actual computation.

`relevant` skips arguments unused by a definition and proofs whose
propositions are already compared. A value that is certainly data
needs no type lookup for proof irrelevance (`surely_data`). The kernel
checks a lambda against the required function type, binder by binder,
without building or comparing its own type (`check_lam`). Each value
remembers the unfolding of its head.

**Scheduling.** [Kernel_schedule](lib/kernel_schedule.ml) ranks only
the 512 largest bodies in a bounded priority queue. Earlier positions
win ties. A permutation puts those jobs first and keeps all other jobs
in module order. Its inverse marks selected jobs and restores the
original order for reporting.

[Parallel.init_near_indexed](lib/parallel.ml) gives every domain a
worker index for the duration of this check. Domains take the large
jobs one at a time, then claim up to 64 neighbours at a time from their
own share. When a share runs low, claims shrink. An idle domain helps
with another share using its own evaluator. After the join, the caller
returns the last proof chunks and aggregates optional counters.
Evaluators and bridges are now collectible even in a long-running
process. The scheduler retains no store or worker registry.

**Counters.** `LEANOX_STATS=1` prints loader phases, collector counts and each worker's operation counts summed, in the terms slean's `nbe-stats` feature uses, so the two can be compared count for count. `LEANOX_SLOWEST=N` prints per-declaration times.

[nbe_profile](tools/nbe_profile.ml) takes a module file and selected
theorem, definition or opaque declaration names. Each replay starts a
fresh evaluator session on a worker. It scans the completed session
before that worker resets, grouping applications by head and arity and
projections by structure and field. Results print in name order. It
reports the ten most common groups, total values and fuel consumed.
Normal checking contains no hooks for this scan. Use `leanox check`
for validation of the complete environment.

**Environments and values.** An environment is a run of values in the slot pool, made by a push (keyed by the value and the environment below) or whole by `trim` (keyed by its values). A push that extends the run at the top of the pool copies nothing, so a variable is one index away at any binder depth and a chain of pushes costs one record each. Most evaluation makes no environment at all: beta (a definition's body, a recursor rule, a matcher's minor premise, a lambda applied in a term) and the Pi chain of an application being checked evaluate their body by `eval_at`, reading the arguments from the worker's stack, with a closure's frame built straight from those slots; only a `let`, a binder over more than thirty variables, and the binders that open a free variable (inference, `check_lam`, comparing binders) push. A push binds only what the body reads: an unread variable gets the placeholder, and a body that reads nothing below starts from the empty environment (`bind`, `bind1`). A value and what is known about it (reducts, type, unfolding) are one eight-word record. Two lambdas or two function types are compared by walking both binder chains as terms and environments. A worker on more than two domains keeps smaller tables (session 2^16 values, evaluation cache 2^14, inference cache 2^13): the cores share a cache, and that is about 8% faster on eight domains for a few percent more operations.

**Stores without barriers.** On ARM, OCaml 5 puts a memory barrier (`dmb ishld`) before every store to a heap word or a mutable record field, and before a store to a word-sized Bigarray cell. A store to a 32-bit cell has none. So what a worker writes at every step (stack pointer, fuel, budget, pool sizes, operation counts, the argument stack) lives in `Ints.t` cells, and the loader decodes into `Ints.t` buffers with one length update per node. `objdump -d _build/default/bin/main.exe | grep -c dmb` by function shows what is left.

**Safety.** A declaration can refer only to declarations at its own
safety level or below, in the order safe, partial, unsafe. The inference
cache key includes that level. Unsafe inductives skip positivity.
For an unsafe or partial definition the kernel checks the type before
making the block visible to the body. Lean's `DefinitionVal.all` is
compiler metadata. A definition participates only if the list includes
it and the other definitions agree on the list, safety and universe
parameters. This lets a partial definition inherit a recursor's list
without including the inductive types in its block.

**Order.** A depth-first walk orders declaration blocks and rejects
cycles between them. The loader computes `latest`, the last line named
by each term, in a forward pass per module. Workers compute the same
information for private proof terms. A literal counts the constants it
stands for. `Nbe.closed` checks each root before inference, including
when a worker has already seen it under a later declaration.

[Block_visibility](lib/block_visibility.ml) gives both checkers the
same rule inside an inductive block. Family headers see earlier lines
only. Constructor signatures may also refer to the families. Recursor
signatures may also refer to constructors. Only the computation rules
may call the block's recursors. For signatures that may name some of
the block, [Store_walk](lib/store_walk.ml) visits just the subtrees
whose `latest` is this line, once per shared term.

**Closures compared as terms.** The same type written at two binder depths evaluates to two closures over different terms and differently laid out environments, which are equal but not identical. Before comparing them binder by binder, `alike` walks the two terms side by side, looking up each free variable in its own environment, with a bound of 256 nodes; it evaluates nothing. On `goCache_Inv_of_Inv._mutual`, the largest declaration in Lean, this took comparisons from 586k to 204k. Type reuse across environments that agree on what a term reads also covers terms reading more than thirty variables now.

**Recursors.** The first recursor of a block checks the shape of the
whole family. Lean determines recursion and the number of auxiliary
families from constructor syntax. A beta step can erase an occurrence
or make two nested parameters equal. [Store_recursor](lib/store_recursor.ml)
walks the input constructor types once per block. When it finds a beta
redex, let or projection it asks [Recursor](lib/recursor.ml) to reconstruct
the expected recursors from the original terms via the worker's
`Store_bridge`. The decision precedes validation and ignores the claimed
recursion flag and nested count.

For other blocks, `Store_recursor.check` walks each declared recursor
binder by binder, comparing the motives, minor premises, induction
hypotheses, indices and major premise to the family. It applies each
rule to variables and compares the resulting expression by definitional
equality. Both paths check universes, large elimination and K.
In either case `Nbe.check_recursor` still checks every signature and
the type of each computation rule applied to its inputs. Constructor
positivity is checked independently.

**Inductive types and constructors.** `Nbe.check_inductive` checks an inductive type's telescope and constructor list, and a constructor's parameters against its type's, its fields' positivity (`strictly_positive`, over values: a block member may not occur in a binder's domain or in an argument of a member) and its result. `LEANOX_STORE=1` checks an `.ndjson` export through the flat store as an `.olean` is checked: `make arena-store` runs the Arena suites through this path (223 exports, 0 failures).

**Measurements** on an Apple M1 Max in desktop use, Lean 4.36.0 `.olean` files, wall time of `leanox check` in total, one run each, beside `slean-kcheck check --olean` built from `_ref/slean` on the same machine. The first column is the tree before this work.

| Input | Domains | Substitution kernel, old loader | Evaluation kernel, direct loader | slean-kcheck |
| --- | --: | --: | --: | --: |
| Init (66,150 declarations) | 1 | 62.4s | 5.58s* | 3.62s |
| Init | 8 | 12.9s (10 domains) | 1.09s | 1.16s |
| Std (111,901) | 1 | | 7.64s | 5.77s |
| Std | 8 | | 1.62s | 1.85s |
| Lean (212,552) | 1 | 117.7s | 10.06s | 7.92s |
| Lean | 8 | 23.2s (10 domains) | 2.35s | 2.72s |

\* Desktop noise during that run; direct reruns of the same build take 4.7–4.9s.

The thread count is the checking domains; both load the .olean files on every core. Median of three interleaved runs, from `tools/bench_compare.py` (results and chart in `bench/`). Both check the same set: every constant of every module, unsafe, partial and internal ones included (slean reports 64,714, 109,203 and 204,450 because it counts an inductive block once). The first column checked the 59,979 and 175,539 safe constants reachable from exported ones.

On eight domains LeanOx is ahead of slean on all three; on one it is 1.25–1.4 times slower. Retired instructions on one domain: Lean 99.6G against slean's 76.5G, at about the same instructions per cycle; [FASTER.md](FASTER.md) explains why the remaining gap is memory latency rather than instruction count. Every declaration is accepted and the declaration, axiom and inductive counts agree with the old path. `make arena`: 223 exports, 103 accepted, 90 rejected and 30 where either is allowed, with no failures. Morrobay (x86, 16 domains): Init 1.7s, Std 2.9s, Lean 3.8s, all accepted, release tests pass.

Operation counts for Lean on one domain, ours and slean's: evaluation misses 29M and 28.4M, values 17M and 12.9M, inference misses 8.1M and 7.4M (an open application's type is reused where the environment agrees on the variables it reads, as slean does), comparison misses 4.2M and 2.9M, unfoldings 3.0M and 2.0M. Instructions per second are the same for both. The decisive measurement: slean built with its derived rules off has the same counts as ours within 10 to 15% on Init (unfoldings 1.83M and 1.95M, application evaluations missed 13.3M and 14.6M, values 7.5M and 8.8M, environments 10.2M and 11.5M) and retires 34.5G instructions where we retire about 50G. So the remaining 1.7x on one domain is cost per operation in the generated code, not something a rule would remove; derived rules themselves are worth 4% to slean. Eight independent single-domain processes each slow down 1.39x on this machine, the same as slean's summed time, so that part is hardware.

Tried and not kept: derived rules for hot definitions (slean with them disabled is 2 to 4% slower, for 675 lines), trimming the environment for the inference cache key (38% fewer application misses, more instructions), environments as frames of 32 copied on push (fewer lookups, more copying), larger lossy caches (no change), a larger minor heap or space overhead (no change), one store with equal terms shared across modules (22% fewer terms, 8% fewer kernel operations, 1.5s of sequential work at load; worth redoing in parallel).

## Binary import

[Compact](lib/compact.ml) reads v4 regions from the pinned Lean 4.37.0 build. Each part is the file mapped read-only (`Unix.map_file`), read only through Compact's bounds-checked readers (`u8`, `u16`, `i32`, `i64`, `word`, `sub`), which the IR runtime uses too; virtual addresses index those mappings. The kernel loader ([Olean_store](lib/olean_store.ml)) unmaps a module's parts (`Compact.release`) as soon as the module is decoded when it has no theorem, and otherwise gives back their resident pages (`Compact.drop`), so touched pages do not accumulate; workers read the proofs from them later. The reader checks the version and commit, region bounds, child order, object sizes and field layouts for accessed data. It reads scalar and arbitrary-precision natural literals. For Lean's module system the public, server and private regions form one image. Later regions can reference earlier ones. The private root supplies full definitions for a non-module client. The kernel reader skips extension payloads, compiler IR and executable closures. Use trusted files. Layout checks do not validate the entire image or bound resource consumption.

The object decoder memoizes names, levels and expressions by address
within each image. `Term.Ids` selects buckets by low bits, and all
addresses are word aligned. Folding the word address into the byte
address with XOR distributes the keys. This is reversible from the
high bits down. Keeping every bit matters because an expression lookup
precedes object validation. A tagged scalar must never alias a cached
expression.

For a standalone full import without metadata, each [Olean](lib/olean.ml)
worker releases its module's mappings after decoding every safe slot.
Subsequent ordering and duplicate checks use the decoded values.
Other slots fail the safety check before any field read. A rooted
traversal can still need undecoded declarations. Metadata callbacks
can still read the whole image, and callers supplying their own graphs
retain ownership. All three keep their mappings.

Lean's `Expr.letE` stores a `nondep` flag for `have` binders. The elaborator's term arena keeps this bit in its interning key and preserves it across substitutions and serialization. Structural comparison for kernel checks ignores it, just as it ignores binder names. The packed proof checker discards the flag and cannot reconstruct it. Module emission uses elaborated terms.

[Olean_decode](lib/olean_decode.ml) reconstructs names, levels, terms and the eight constant kinds. Internal-name filtering inspects original components before rendering escaped identifiers. The decoder erases expression metadata and stores the leading lambda names of `._default` definitions separately from the nameless kernel terms. These names identify the fields a default depends on. For ordinary declarations, the decoder keeps the names and binder kinds from the leading forall expressions. Native applications use them for argument placement. `leanexport` can share alpha-equivalent types with different binder annotations. [Binders.lean](bridge/Binders.lean) reads this information directly from Lean's environment for differential testing and for the bundled prelude.

[Olean](lib/olean.ml) discovers imports from a shared queue: a module's imports start reading as soon as it is parsed, so no domain waits for the slowest file of a level. It then orders modules by deterministic depth-first traversal from the roots. For a full import, each worker decodes a module with private pointer caches and a disjoint sequence of term ids. The coordinator merges the name index and orders declarations by dependencies. With explicit roots, the parallel stage indexes all modules and the coordinator decodes only the terms needed for duplicate resolution and the selected closure. This saves work on small requests while limiting their parallelism. [Closure.lean](proofs/Closure.lean) proves least closure and distribution over unions of roots for a fixed dependency relation. This assumes a correct graph and leaves decoding, edge extraction and traversal order to be verified separately.

Default kernel roots exclude internal and unsafe names. Native imports also select public field defaults, inherited defaults and the flattened constructors of structures with parents. These declarations go through the same kernel checks as other imported roots. Reaching an unsafe or partial declaration fails. Dependencies include literal support, the quotient package and equality, mutual inductives, constructors and nested recursors. The loader groups inductive declarations at one environment position and retains separate positions for the quotient primitives. The ordinary kernel rechecks the resulting environment. The native frontend can use a binary module as a replacement prelude or import it alongside local sources.

[Olean_extensions](lib/olean_extensions.ml) reads eight persistent extensions. It decodes exported name aliases, protected declarations, pattern tags, class names with output argument and universe positions, ordered structure fields and parents, global instance declarations with priorities and synthesis order, compiler inline attributes and simplifier entries. Alias targets must be present in the current view. Unqualified lookups skip protected names. The incremental engine tracks both kinds of lookup, including misses. Each module is decoded on one worker. The reader checks the name of each global instance against its stored constant expression. It skips scoped entries. The reader registers the synthesis order with each candidate. The solver reads parameter annotations from the class type. Each parent records its type name, projection and subobject flag. Field lookup follows these projections recursively. Instance search still lacks the full Lean discrimination tree, default instances and source declarations with `extends`. No Lean callbacks run in this path.

`Lean.Meta.simpExtension` carries global theorems and unfolding directives. Constant proofs can name a generated theorem different from the original user declaration. The decoder preserves the discrimination path, the origin for erasure, the priority, the pre- or post-order phase, the permutation flag and the original direction. The proof already encodes the direction. The reader skips nonconstant proofs, scoped registrations and lists of generated unfolding equations. An equality with a constant head can enter the index even when it came from Lean preprocessing a different proposition.

[Imports](lib/imports.ml) discovers all binary roots together. It assigns shared terms and declarations a single identity and position across the project. The coordinator records the declarations and metadata belonging to each module and merges them into immutable views, suppressing repeated modules in diamonds. Registration follows import order, including boundaries between compiled and local modules. The coordinator caches the first binary import's environment for reuse by clients. For a restricted prelude, a separate view limits visibility to the requested declaration closure. Parallel workers decode ordinary imports in full. Terms in modules reached only through the restricted prelude are decoded on demand for the selected roots and duplicate checks.

### Visibility in source and binary imports

[Module_header](lib/module_header.ml) represents each direct import with its re-export, import-all and meta flags. [Parser.header](lib/parser.ml) consumes just the header and preserves lookahead for the declaration parser. [The header check](tools/check_headers.ml) distributes independent comparisons with the installed public binary roots across domains.

[Visibility](lib/visibility.ml) computes separate implementation and export environments for a module. It follows imports in a deterministic order and resolves repeated paths before inserting declarations. A full path can upgrade an earlier signature-only view. A signature-only path follows re-exports and never gains access to private declarations. Each view uses its own instance and structure metadata. The private name prefix is available through an alias on an import-all path. These restrictions also apply to reused elaboration results. Kernel checking and dependency analysis use the complete definitions.

[Auto_bound](lib/auto_bound.ml) looks for free names in signatures, infers simple constraints from the explicit parameter types of known constants and passes the resulting binders through section generalization. For omitted dependent binders, it can recover a constructor’s type parameters from the declared type of a later argument. For example, the tail in `AssocList.cons k v l` supplies both the domain of `k` and the family applied to `k` for the type of `v`. The frontend can open a temporary telescope to infer the domain of a free variable in an equality. In `xs.min? = some x` the left side determines the result type of `some`. The domain inferred for `x` must be independent of the temporary locals because the implicit binder will precede them. It also collects undeclared universe parameters from signatures. Free names in the proof or term body cannot create new parameters.

## Binary module output

In Lean's GMP format a compacted integer has a 24-byte header and
64-bit limbs. The header's size field holds the low 16 bits of the
total byte count. [Compact](lib/compact.ml) bounds the full capacity
against the mapped region, checks the signed count of used limbs and
verifies the pointer before reading any limbs. [Compact_write](lib/compact_write.ml)
uses the same size calculation. The ordinary constructor size check
is unchanged. The [region test](test/data/ir/Probe/Region.lean)
exchanges wide signed values with stock Lean in both directions.
The type of the field determines whether the sign is legal.
`Compact.nat_field` reads all 63 bits of a scalar or checks the sign
of a heap integer. The full store, named imports and persistent
extensions all use it for natural numbers.

[Olean_write](lib/olean_write.ml) collects local declarations in source order, including generated eliminators, projections and flat constructors. Module names are relative to the source root. Each file retains its direct imports. Each declaration carries the leading binder names available during elaboration, including generalized section parameters and remaining parameters of partial applications. The writer uses the same metadata as callers in other source files. Renaming a binder invalidates cached callers even if the nameless kernel term is unchanged.

A work queue spans all local modules, with a fixed grain of 32 declarations. Each worker encodes objects in child-first order with private caches for names, levels, terms and constructor records. [Olean_encode](lib/olean_encode.ml) reconstructs Lean's cached hashes, depths, universe flags and loose variable ranges. [Compact_write](lib/compact_write.ml) records the locations of pointer fields separately from tagged scalar and raw payload words. A prefix sum assigns each chunk an origin after the 96-byte header and 8-byte root pointer. Workers add that origin to pointer fields in disjoint buffers. The final per-file task writes the chunks in order followed by the name and constant arrays, imports and persistent extensions. This process targets little-endian v4 regions with GMP naturals. Both closure relocation tables are empty. [Const_trie](lib/const_trie.ml) writes Lean 4.37’s indexes over declarations and extra constant names. The next region starts after the trailer and alignment padding.

[Recursor](lib/recursor.ml) also constructs `recOn` and `casesOn` as regular definitions for native inductives where supported. Usually `recOn` reorders the arguments of the primitive recursor. Their telescopes retain instance parameters, as do generated constructors and projections. `casesOn` supplies methods that discard induction hypotheses. For a mutual block the other motives can use a unit type. For a nonrecursive proposition with one constructor, no indices and large elimination, every field is a proof. Here `casesOn` applies the minor premise to projections of the major premise, so an opaque proof need not reduce to a constructor. Proof irrelevance identifies the reconstructed proof with the original. In this case `recOn` is an alias for `casesOn`. The kernel checks these definitions. Auxiliary recursor registrations and reducibility metadata allow downstream Lean pattern matching.

[Auxiliary construction](lib/no_confusion.ml) uses the exported environment for public inductives in a module. Private inductives use the file’s full environment. Each incremental cache entry for an inductive records which helpers were available. This catches changes to import visibility even when the declarations visible inside the file stay the same.

With `genCtorIdx` disabled, the parser and scheduler leave the index and related eliminator names available for user definitions. `injection` and `contradiction` can read a user-defined index in a later layer than the family. The scheduler accounts for that implicit dependency using the same suffix lookup as field notation. The compiler still reserves the maximum number of source positions before resolving scopes so term identifiers remain deterministic.

[Constructor eliminators](lib/ctor_elim.ml) reuse each worker’s open recursor telescope. For multiple constructors a balanced `Nat.ble` lookup selects the minor premise type in logarithmic depth. `PULift` puts these types in one universe. Transport along a tag equality selects the appropriate method. The writer registers the auxiliary recursors, sparse cases and `elab_as_elim` tags for downstream Lean clients.

[NoConfusion](lib/no_confusion.ml) compares constructor fields before specializing parameters. It skips proofs, uses `HEq` for fields whose types differ and transports the reflexive case with `Eq.ndrec`. Each transport abstracts only the remaining dependent arguments and equalities. An enum can use `noConfusionEnum` directly. For more than two constructors, the specialized eliminators avoid generating a quadratic matrix of cases when the requisite prelude definitions are available. The writer exports `Lean.noConfusionExt` entries for both the family and per-constructor definitions. Native `injection` builds ordinary applications of those lemmas. The kernel checks every generated definition and proof.

Long applications in [Type_checker](lib/type_checker.ml) instantiate each pending domain from the arguments checked so far. They instantiate the remaining result once at the end, or when the checker must unfold a type to expose another binder. A job-local table retains the last universe specialization of each body, keyed by term identity and checked against both the binder names and actual universes.

A `module` source produces two declaration sets. The public root omits private names and uses axiom-shaped entries for hidden bodies. The server part shares public arrays, and the private part contains full declarations. [Axioms](lib/axioms.ml) propagates actual axiom dependencies over the reverse declaration graph, including cycles. The writer records these dependencies and the original constant kinds so downstream Lean clients can distinguish hidden bodies from genuine assumptions. The interpreter reads code in the `.ir` companion. The `.ir.sig` file is an empty placeholder. Publication uses separate renames for these parts and the public root.

The parser evaluates built-in priority names and arithmetic for instance declarations and simp attributes. Addition and saturating subtraction associate to the left. Intermediate values use arbitrary precision. Only the final value must fit the compact reader. The command carries the priority into both local instance registration and module emission. Readback verifies it alongside synthesis order. The stock test option `--names-instances` compares private and public instance entries as well as name registrations.

The extension writer sorts lookup tables by Lean's `Name.quickLt`. The instance index encodes the class and rigid inductive type heads, using wildcard keys for other arguments. The writer stores the computed order of prerequisites and uses the default priority for source instances. It also records the positions of output parameters and output-only universes, and marks abbreviations reducible. The [client tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/module_writer.py) ask Lean for the axiom dependencies of three theorems and the generated `LawfulBEq` tree instance. They also exercise namespace opening, record literals, projections, recursive instance search, overriding an imported instance, named arguments, arbitrary-precision naturals and mixed binary builds.

For simplification the writer stores a path with the head and arity, nested rigid data applications and literals. Implicit parameters, proofs and unknown heads use wildcards. Lean checks the retrieved candidate against the full theorem. The writer leaves the reflexivity optimization flags unset and emits `toUnfold` for definitions without generating equation lists. [Cross-import tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/simp.py) check all four combinations of producer and consumer for priority ties, ordered commutativity, a private rule, a locally erased rule and nested keys with both small and large numerals. They also compare the complete output directories on one and eight domains.

[Modules](bin/modules.ml) stages files on the destination filesystem. The binary reader checks the imports and selected registrations per file. Workers independently decode declaration chunks and compare types, bodies, binders and recursor rules with the checked environment. The optional [Lean bridge](bridge/Replay.lean) reconstructs expression and universe caches with Lean constructors, replays the staged declarations against each module's own imports and imports the entry module. The ordinary Lean frontend also checks the source separately. These checks leave equivalence of source elaboration and the full binary format unproved.

Lean resolves a package from a single search root. When rebuilding a module inside an installed package, the oracle links individual binary dependencies into the temporary staging directory. The verifier loads from the pinned toolchain before selecting that directory. It keeps import regions mapped until exit because Lean 4.36 can cache names pointing into those regions. This increases peak memory use for large projects. The writer publishes only the generated files.

## Lean interpreter code

With `build --ir NAME`, [Lean_ir](lib/lean_ir.ml) starts with the selected local definitions. It lowers each dependency frontier in parallel and follows only the local references surviving erasure. Once arities are known, independent jobs generate functions and private helpers. Helper names use counters scoped to the enclosing definition. Each declaration chunk includes the corresponding IR, and the writer collects the helper names in `extraConstNames`.

The backend passes tagged objects, with erased arguments occupying their original positions. Lambdas capture the local variables they use. Partial applications of constructors and borrowing functions use owned wrappers. Natural folds and course-of-values recursion use tail calls. Direct eliminators project the fields requested by the checked rules and skip unused induction hypotheses. More complex rules can use the ordinary lowering pass, which preserves delayed recursive calls under lambdas. This matters for the function field in [InfShape](examples/Equations.lean).

The interpreter constructs `Lean.Name` with Lean’s runtime overrides so that each nonempty name has its cached hash. Case analysis reads the prefix and final component from the object fields. Character operations and comparisons use boxed entry points. Packed character fields in custom records remain unsupported.

The interpreter represents `Array` as a dedicated object, even though the logical constructor stores one list. The layout pass excludes it from single-field unwrapping. Construction calls Init's `Array.mk`. Projection and elimination by `Array.rec` both convert the owned object with `Array.toList` before exposing the list. The [interpreter tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/ir.py) run the same client against both producers' modules, including records holding arrays, array patterns and a custom `GetElem` instance.

[Lean_abi](lib/lean_abi.ml) scans imported IR declarations in parallel for compatible parameter and result types and borrowed argument positions. For the bundled prelude the backend uses pinned signatures for supported operations. Some imported projections have no IR after optimization. Leanox recognizes simple projections from the checked lambda body. [Lean_layout](lib/lean_layout.ml) reconstructs a subset of Lean's monomorphic types and field layouts. It handles unwrapped one-field records, small enumerations, object fields and natural indices. For a type constructor parameter between non-propositional sorts, the parameter is erased and its applications become `lcAny`. Natural number parameters retain their `Nat` type in the monomorphic constructor signature without adding a stored field. For a parameter such as `[Key β]`, the backend can use the type of the single field of a local class applied to type variables. The interpreter tests compare constructor type hashes for `DependentOutputs.ReadKey`, `Methods.Transform` and `Anonymous.Offset` against Lean and check the field representations of the first two. It omits unsupported layouts and rejects local entry signatures that require them. [Lean_ir_encode](lib/lean_ir_encode.ml) writes `Lean.IR.declMapExt`, impure signatures and constructor metadata in the pinned 4.36.0 representation.

A backward pass computes live variables and adds reference operations. It retains a value before a consuming use if another argument borrows it in the same call. A projection result must take a reference before its parent can be released. A cached global also requires a fresh reference on each read. Each branch releases any incoming values it does not need. A separate forward check tracks the reference count for each variable and requires all paths to return with no references outstanding. [Ownership.lean](proofs/Ownership.lean) models linear sequences of borrows and transfers for one variable. Correctness of calling conventions, branch generation, memory management and erasure remains an assumption.

Staging includes reading the function signatures back. With `--oracle`, the bridge also runs Lean's `IR.checkDecls` against each file's imports. [Client tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/ir.py) compare standard Lean execution with the same clients using Leanox-built dependencies, exercise both producers of a binary library, check serial and parallel bytes, and check that failed builds preserve the previous output.

## Native project builds

[Project](lib/project.ml) discovers source imports in breadth-first batches, using the domain budget across files or across commands in a single file. A depth-first traversal in import order assigns each module a stable index and detects cycles. Before elaboration, the coordinator reserves positions for all commands, projections and flat constructors. The global command index determines the offset for each arena's term ids.

[Native](lib/native.ml) tracks outstanding imports per module. As soon as the dependencies are complete, a module can reuse the immutable name, record and instance maps of its first import when their implicit preludes agree. It merges only previously unseen modules reachable through its remaining imports in depth-first order. Every ready module contributes one declaration layer to the next parallel batch. Consecutive families with the same ordered list of deriving clauses share a layer if all their dependencies are ready at its start. Each following layer derives one class across the group. The instances have distinct inductive targets. The dependency scan distinguishes dots written by the user from namespace prefixes added during resolution. A bare `Tree` in namespace `B` can refer to `B.Tree` or `Tree`. It does not cause a dependency on a method called `A.Tree`. Dotted calls still track matching methods. A reference to an earlier family in the group starts a new group, and ordinary instance declarations still act as barriers. A module with no declarations can immediately release its dependents. Generated terms undergo a dependency check against the source environment before publication. This also checks constants inserted by syntax such as equality. The final export places binaries first and follows source order within each local module. Long dependency chains and uneven layer sizes can leave workers idle. There is no persistent build cache.

The source scheduler tracks layers for both readers and writers of the simp index. Independent registrations can share a layer. Ordinary `simp` sees all earlier registrations, and subsequent registrations wait for earlier readers. `simp only` has ordinary dependencies on its named rules. It does not need the default index. The coordinator publishes each batch in source order, preserving priority ties.

[Scope](lib/scope.ml) shares name candidates between dependency analysis and elaboration. [Section](lib/section.ml) builds immutable lists of typed locals. Each variable command depends on its predecessor in that scope. Workers extend the enclosing local numbering independently. An inferred universe can occur only in a section variable's type. Workers collect these levels in binder order before adding signature levels and drop unused parameters when closing the declaration. Turning off `autoImplicit` leaves those variables usable without introducing new level names. Definitions collect free locals from both value and type, following dependencies through binder types. Theorems restrict the proof context to the statement's dependencies, explicitly included variables and applicable local instances. Only closed declarations enter the kernel. The oracle suite compares selected section types, binder metadata and universe parameters with standard Lean.

### Inline documentation

With `doc.verso` enabled, [Verso](lib/verso.ml) parses inline Lean
terms for dependency discovery and checks them after the declaration
has been added, including on an incremental cache hit. Each example
gets a fresh checker. It opens the declaration's checked type in
parameter order, instantiating each dependent domain with the preceding
locals. The labels on the signature supply the names. Instance and
function binders keep their elaboration metadata. A local can then
serve as a receiver in ordinary dot notation. A name introduced only
in the body of an explicitly typed definition stays out of scope.

### Name resolution

[Parser.scoped](lib/parser.ml) processes namespace directives in source order before scheduling. Plain opens carry their exclusions. Explicit selections and renames record a source name and its canonical target, so `open Engine renaming Choice → Pick` also resolves `Pick.first`. A renamed name can refer to a protected declaration. An atomic lookup through a plain open skips it. A closer namespace takes priority over the root and its overloads. Nested `in` directives restore the preceding lexical scope after the target command.

Local exports live in a persistent map attached to each command. [Scope.rank](lib/scope.ml) follows the same target names as the elaborator. A use of an exported name waits for its definition. Independent exports introduce no extra scheduling barrier. An earlier declaration cannot pick up a future alias when jobs run out of order. The completed module publishes aliases to importers and serializes them in `Lean.aliasExtension`. The public view includes only targets present in the exported environment. The writer also records protected names in `Lean.protectedExt`, including generated `recOn` definitions.

## Incremental builds

[Incremental](lib/incremental.ml) implements a resident session following the keyed reads design in [slean's incremental plan](https://github.com/vjeux/slean/blob/b88a41db64449c185dfcbd6ad9344b8466340dfc/INCREMENTAL.md). It retains exact source bytes, parsed syntax, elaboration outputs and successful kernel checks. The session fixes the entry point, root, axiom policy and fuel. Changing the bytes of a replacement prelude invalidates the whole snapshot. For binary inputs this includes the ordered roots, search results and bytes of all transitive module parts. On every request the server resolves previous imports and compares the full bytes in parallel. It can skip decoding when they agree. [The cache regression](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/olean_cache.py) edits only the private part of an indirect import and checks that evaluation changes. Every request rediscovers the import graph, checking canonical paths and contents in parallel. An unchanged graph and unchanged bytes permit a full hit. A changed file is lexed and parsed again. Scope resolution, scheduling, duplicate detection, instance publication and axiom checks run again on a changed build.

A command is keyed by source path and declared name, with a command index for `variable`. Reuse requires equal syntax including lexical scope, the same local context and matching environment reads. The syntax comparison ignores the absolute source line. The coordinator relocates the resulting declarations and projections by a common offset. New arenas use disjoint progressions starting above the previous high-water mark for term ids, even after an insertion or deletion changes the stride. The coordinator publishes a new snapshot only after all checks and optional reference validation succeed.

[Reads](lib/reads.ml) records constant lookups and per-head simplifier trees including misses, ordered instance candidates, class membership, record fields and parent metadata. Workers have private tables, and record the external environment at the start of the command. Relative visibility must be unchanged for every recorded binding. The kernel checks a separate read set for each declaration, including dependencies reached by reduction. It also compares membership in the required primitive set. The declaration being checked must retain its exact type and body. Consumers of a theorem can reuse its type when only the proof changes. Ordinary definitions can stop invalidation after re-elaboration when their local expression graphs agree bijectively and all externally shared nodes retain identity.

Each source command interns terms in its own table while allocating positive ids in its assigned stride. A variable group can reuse local numbers on retry, so it allocates directly. When only a theorem proof or its `simp` attribute changes, the worker seeds its table with the previous statement’s own terms. The cache retains their original allocation range across successive edits. This preserves sharing between the statement and proof without interning imported terms. The worker elaborates the statement again. An ordinary `simp` that consulted the changed tree must run again. An explicit `simp only` using that theorem can reuse its proof when the statement is unchanged.

The implementation depends on every environment read inside a cached computation going through the tracked accessors in `lib/env.ml`. Add new kinds of reads there before using them in cached jobs. The [proof](proofs/Incremental.lean) concerns a model with complete read tracking. It cannot prove that every read by the implementation is tracked. [Edit tests](test/incremental_test.ml) compare exports byte for byte with clean builds, check failures against fresh checks and exercise changes to implicit dependencies, namespace misses, inductive metadata, sections, source order, proofs and preludes. Certificates are private to the process. The CLI never reads serialized certificates from users.

## Computational shortcuts

Input terms have positive ids. A declaration's temporary terms have negative ids and are interned by immediate children. Cached loose-variable bounds, maximum local ids and universe flags allow substitution to skip subgraphs. Beta reduction consumes several arguments in one pass. Definitional equality tries to align heads using reducibility hints and projections before reducing both sides. Speculation has a separate limit so that an ignored argument cannot consume the entire budget of a normal check. A memo table records comparisons that finished.

[Pair_memo](lib/pair_memo.ml) stores two integer coordinates directly
in each bucket. Substitution keys by term id and binder depth, since
the same subterm may need different replacements under a lambda.
Conversion keys by the ordered pair of term ids. Each rewrite owns its
table, including a nested rewrite from an open substitution. Equality
results live only for the owning checker. The unboxed key and nullable
result avoid allocating a pair or wrapping a hit. Resizing preserves
every entry, so sharing in the input DAG also bounds the traversal.

## Primitive validation

For a symbolic natural number plus a positive literal, the substitution
checker exposes a single successor and leaves the smaller addition in
its argument. Addition by zero returns the base in weak head normal
form. These are the computation rules of the pinned Nat.add definition.
They avoid forcing an entire chain of successors to inspect the head.

During conversion, the checker can unfold ordinary definitions on
either side to expose a common head. It keeps the binary operations in
`Primitive` intact at this step. In particular, `Nat.Internal.Linear.Expr.denote`
can unfold to `Nat.add` so congruence can compare shared operands before
weak head reduction forces a large symbolic subtraction.

The kernel can unfold a definition on symbolic arguments and run a native operation on literals. A type signature alone cannot establish that those two paths agree. In [altered-add.ndjson](test/data/altered-add.ndjson), `Nat.add` has the usual type but returns the first argument. The literal rule gives `Nat.add 0 1 = 1`. Unfolding on a variable gives `∀ x, Nat.add 0 x = 0`. Substitution then gives `0 = 1`. Both Lean 4.36.0 export replay executables accepted this synthetic stream in local testing. Leanox reports a body mismatch at `Nat.add`. This test concerns a replacement prelude supplied by an export. It does not show that a source file importing standard `Init` can redefine addition.

[Primitive](lib/primitive.ml) identifies reserved operations and runtime data representations present in the input. It follows dependencies of the corresponding **reference** declarations, visiting each shared subterm once. Parallel declaration jobs compare signatures, definition and opaque bodies, and inductive shapes without calling conversion. They ignore binder names, declaration hints and universe parameter spelling. Theorems still require proofs checked against their types. An axiom of
the reference type is accepted under any reference kind: Lean's
elaborator adds a definition or theorem as such an axiom before the
real one (`addAsAxioms`), and the reference declaration is a model of
it, so native arithmetic on the name stays consistent. Recursor reconstruction separately checks the computation rules. This policy is intentionally tied to a particular version of `Init` and can reject equivalent implementations. An auxiliary-definition test replaces `Nat.add._f` with a well-typed constant function while keeping `Nat.add` unchanged.

The reference is generated by `sh tools/primitives.sh > lib/primitives.ndjson`. Its 941 declarations include `propext` in the bitwise dependency closure. They are comparison data only. They never enter the environment under check or provide missing declarations. The bundled source prelude still has zero axioms. The oracle tests regenerate the reference and check the bytes against the pinned toolchain.

The build compiles the reader and term store into `leanox_core`. [freeze.ml](tools/freeze.ml) reads the two repository snapshots and packs their immutable graphs with OCaml sharing preserved. Only build-generated, embedded bytes ever go to `Marshal.from_string`, and the store cache's own tables (`Marshal.from_bytes`, after its hashes and its writer's identity check out). External inputs use the NDJSON or compacted region reader. Native kernel checking still runs on the full input including its prelude.

The arithmetic registry controls both kernel dispatch and generated direct calls. [Natural](lib/natural.ml) is also embedded in the generated program. Its resource budget is 8,000,000 bits. Powers use a conservative size estimate and require the exponent to fit an unsigned 32-bit integer. Right shifts and left shifts of zero avoid narrowing huge counts. Budget exhaustion is inconclusive. The native arithmetic implementation and correspondence to the pinned definitions remain trusted.

## Inductive types

For a single family with no result annotation, the native elaborator initially uses `Type` and checks the field types with their dependencies intact. A single constructor with a nonempty list of proof fields and no recursive occurrences can give a proposition. Otherwise the result is at least `Type` and covers the maximum field universe. When that level changes, the elaborator rebuilds both the family and its constructors before recursor generation. [Universes.lean](examples/Universes.lean) checks inferred types against explicit universe bounds. Mutual families with polymorphic results still require annotations.

The reader checks the sets of family names and recursors before publishing the block. Type and constructor checks have separate visibility rules. The primary recursor job opens the constructors, checking field universe bounds and uniform parameters. It tracks higher-order recursive arguments and discovers extra nested families in order, specializing their parameters directly. It builds motives, minor premises, induction hypotheses and computation rules, closing each telescope in a single pass. It compares the resulting signatures, flags and rule terms structurally. Each recursor job also type-checks its rules. This catches a forged rule that type-checks but calls itself on the unchanged major argument.

The native elaborator calls the same generator for `inductive` and `mutual` blocks. Tests compare the types and rule bodies of nine generated eliminators with a Lean 4.36.0 fixture. Lean's own checker independently replays the native exports.

For single-constructor families, projection inference consumes parameters separately from indices. It skips an earlier field if the remainder of the constructor type is independent of that field. A projection from a proposition can return only a proof, and all preceding projections needed to compute its type must also be valid. The tutorial suite checks both the permitted and forbidden cases.

[Derive](lib/derive.ml) generates an auxiliary default value and a dictionary for `deriving Inhabited`. It first looks for a constructor that works without extra assumptions. A second pass offers local dictionaries for type parameters, drops unused dictionaries and binds each remaining one after its parameter in the instance signature. Structure fields with explicit defaults use the same resolver as literals.

The scheduler runs `deriving DecidableEq` after the family it consumes.
For enumerations, [Enum_eq](lib/enum_eq.ml) builds a balanced inverse of
`ctorIdx` using the same [lookup table](lib/nat_table.ml) as constructor
elimination. The final leaf also handles larger indices. Each branch of
`ofNat_ctorIdx` proves the round trip by reflexivity. Equal indices imply
equal values by applying the inverse, and unequal indices rule out equal
values by congruence. The emitted decision compares two natural numbers.
There is one proof branch per constructor and no matrix of constructor
pairs.

For dense enum matches in instance fields, [Enum_match](lib/enum_match.ml)
abstracts the checked split over its motive and one delayed branch per
constructor. The matcher takes a universe parameter and forces each
branch with `Unit.unit` inside `casesOn`. During elaboration a local
placeholder has the specialized type at the use site. Resolution replaces
it with the matcher constant before kernel checking. The parser reserves
names in source order, so retries during inference reuse the same name.

The general decision procedure uses primitive recursion on the left operand and `casesOn` on the right. A constructor tag mismatch yields a contradiction by transporting `True` to `False`. Equal tags require field comparisons, with induction hypotheses supplying recursive decisions. A failed comparison projects a proposed equality to the field that differs. Successful comparisons give a chain of congruence proofs. The writer indexes the instance under `Decidable (Eq T _ _)` after expansion of `DecidableEq T`. During IR generation, the checked `Decidable.isTrue` and `Decidable.isFalse` wrappers become Boolean constants after proof erasure.

[Derive_beq](lib/derive_beq.ml) builds the auxiliary comparison function and its `BEq` dictionary. It recurses over the left operand and inspects the constructor of the right. Different tags return false. The matching branch uses a right-associated `Bool.and` of field comparisons, skips proof fields and uses induction hypotheses for direct recursive fields. For enumerations with at least two constructors, a shared tag function and `Nat.beq` keep the comparison linear in the number of constructors. The soundness proof still considers pairs of constructors.

The next two derivation layers build theorems for the selected dictionary. `ReflBEq` combines field proofs by congruence and transitivity. `LawfulBEq` splits a successful conjunction with `Bool.rec`, rules out mismatched constructors with `Bool.false_ne_true` and rebuilds an equality of constructors from the field equalities. The generated proof uses no propositional extensionality. [BooleanEquality](proofs/BooleanEquality.lean) exercises this construction with two independent universes.

[Derive_unary](lib/derive_unary.ml) builds a recursor with result `Nat → Std.Format` for `Repr` or `UInt64` for `Hashable`. The method binds the family parameters and indices implicitly, followed by the required instances. Each directly recursive field contributes its own induction hypothesis at its own indices. The generated functions and dictionaries pass ordinary type checking. The export keeps the dictionary body visible and hides the auxiliary function body in the public part of a modular file.

The parser retains the binder kinds of constructor fields. The printer includes explicit arguments at application precedence 1024 and prints a placeholder for a proof or explicit type. Records use field labels and calculate indentation in Unicode scalar values. Hashing starts at the constructor index and folds `mixHash` over all fields, including implicit indices. The examples in [Representation.lean](proofs/Representation.lean) prove constructor equations by reduction without evaluating the opaque hash operation.

## Local recursive definitions

[Parser](lib/parser.ml) translates a trailing `where` block to the same syntax as `let rec`, inside the enclosing parameter binders. It collects the nested names before scheduling so that a later command using `f.go` waits for `f`. Each command reserves disjoint declaration positions for its helpers and parent. Helpers from different commands use different term arenas. Edits invalidate the enclosing command and any cached readers of the changed declarations.

[Local_rec](lib/local_rec.ml) orders siblings by their references, accounting for shadowing by parameters, local bindings and patterns. A recursive self-reference must decrease as in the top-level matcher. A direct call in a known result context can supply missing equation parameter types. For an empty list, the type may come from a branch passing its variable to a local function, including through a method that preserves the receiver type. The kernel checks the resulting applications and all branches.

After elaborating a helper, Leanox follows free variables in its value and type, including dependencies in the types of captures. It closes these variables in introduction order, retaining implicit and instance binders. Until elaboration finishes, callers use a fresh local head applied to the captured arguments. Ordinary abstraction therefore also binds occurrences hidden inside sibling calls. Leanox then replaces the temporary heads by constants with the selected universe parameters, checks that no locals escape, and publishes the helpers ahead of their parent. The kernel checks each generated declaration against its own prefix.

A non-exposed public definition in a Lean module has private helpers. The private module part carries the implementations. A normal importer sees only the parent's signature. A helper of an exposed public definition remains visible. [Visibility tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/visibility.py) exercise ordinary imports and `import all` with both producers.

For an exposed public data definition or instance, the parser reserves names for nested `by` proofs before elaboration runs in parallel. The elaborator abstracts captured variables and checks the resulting auxiliary theorem. The public interface includes its type. The proof term and any private lemmas it uses stay in the implementation. An `import all` can select safe private declarations without selecting unrelated partial compiler workers. Selecting a partial worker explicitly or needing it as a dependency still fails.

[Wrap_instance](lib/wrap_instance.ml) handles `inferInstanceAs` for
`Decidable` when source and target propositions are definitionally equal.
It opens the selected definition once. If that exposes `Decidable.intro`,
it keeps the Boolean computation, substitutes the target proposition and
uses the nested proof mechanism for the reflection proof in an exposed
instance field. Otherwise it keeps the selected dictionary. The kernel
checks the reconstructed term and each auxiliary theorem. This does
not yet implement general class wrapping, parent reuse or the full
instance transparency policy.

## Equations and tactics

[Tactic_syntax](lib/tactic_syntax.ml) selects the supported tactic forms
before the parser distributes commands across domains. Lean's `exists`
and Mathlib's `use` share witness and subgoal construction through the
native elaborator's existing `refine` path. Each supplies its own
default discharger. For `use`, an explicit discharger can close the
remaining proposition with an existing tactic. The `skip` discharger
leaves that goal for the surrounding script. When the lexer encounters a registered extension keyword,
[Project](lib/project.ml) resolves the defining module through source and
binary import headers. A forwarding import exposes syntax along public
edges. The resulting catalogue participates in the incremental body's
cache key, so an edit to an upstream import can trigger reparsing.


The lexer preserves escaped components in quoted names until elaboration. Raw quotations use the given components directly. Resolved quotations search for globals, recording each lookup for incremental invalidation. Imported unsafe names available for quotation have a separate index. This allows a quotation such as ``` ``lcCast ``` without accepting the unchecked constant as a term. Short all-string names use `Lean.Name.mkStr1` through `mkStr8`. Longer names and numeric components use the ordinary constructors.

Quoted patterns expand into name constructors. String and character patterns split the rows by decidable equality with each distinct literal. Specialization keeps the original order of matching rows, including variable rows. The default case contains only variable rows and must cover the remaining inputs.

A match on a family with several recursor motives uses its checked `casesOn` definition. Leanox applies the major premise before the branch functions, takes their expected types from that partial application and checks each branch. Induction with several motives is still explicit. The [inductive examples](examples/Inductive.lean) cover a pair of mutually defined step types and a nested container.

[Match_pattern](lib/match_pattern.ml) opens the tagged definition’s telescope and infers implicit arguments and universes from the scrutinee type. It reduces the application on fresh locals, then replaces each local by its original pattern exactly once. The ordinary matrix compiler processes the resulting constructor and literal tree. The scheduler includes pattern heads in the dependency graph. Incremental readers record both tag hits and misses. Leanox preserves the `Lean.matchPatternAttr` extension separately for private and public module views.

[ReplayExport](bridge/ReplayExport.lean) is a separate diagnostic for a scheduling issue in Lean 4.36’s export checker. Lean’s `getUsedConstantsAsSet` sees explicit constants in proof terms. The kernel also uses `Char.ofNat` and `String.ofList` when reducing string literals. The diagnostic partitions the supplied declaration map into the transitive closure of those two names and the remaining entries. It replays both groups in a fresh Lean kernel environment and checks the quotient declarations. The [regression test](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/replay_export.py) also requires the kernel to reject a substituted proof.

The match compiler specializes rows of patterns in source order. An all-variable column binds names without splitting. A constructor column creates a branch for each constructor and prepends field patterns to the remaining columns. The return motive abstracts the scrutinee and variable indices. When generalization is enabled, the matcher walks the local telescope in creation order, adding any variable whose type depends on a target or on an earlier addition. This includes fields in later columns of the pattern matrix. Branches receive those variables again with specialized types. Let bindings and instance parameters stay fixed. For structural recursion it also quantifies independent parameters so an accumulator can change. A recursive reference becomes an application of an induction hypothesis. Nested natural patterns can use the `Nat.below` history supplied by `Nat.brecOn`. The compiled declaration has no reference to its own name. Missing and unused alternatives are errors.

[Structural_helpers](lib/structural_helpers.ml) reuses the recursor and its minor premises for a direct fold over a non-indexed inductive family. It opens the constructor fields and induction hypotheses from the recursor telescope. For a function-valued motive, the minor premise ends at the motive application. Inferring the premise from the branch would mistake trailing function parameters for induction hypotheses. The generator strips trailing applications only when each argument is the corresponding lambda variable and is absent from the function. The `_f` step gets each recursive result from the first projection of its entry in the right-associated `below` product. The `_sunfold` step substitutes a call of the original function on the corresponding field. Both go through the kernel. The original definition still computes by its primitive recursor.

[Ctor_runtime](lib/ctor_runtime.ml) derives the unsafe implementation of
a constructor tag from its checked signature. Opening the telescope
preserves the family parameters and indices in the type passed to
`getObjTagNat`. Single-constructor types can be unboxed and runtime
builtins have special layouts, so neither gets this helper. The module
writer records `ctorIdx._impl` as protected and always inline in both
views when the tag is exported. The helper exists only in the serialized
image. It is excluded from logical axiom traversal and from compilation
roots. The safe tag still reduces through `casesOn` or a constant zero.
This implements declaration export only. Runtime dispatch through
Lean's `implemented_by` attribute remains separate.

The module writer makes a runtime counterpart of `_sunfold` by redirecting recursive calls to `_unsafe_rec`. Only the serialized module contains this function. Its full definition has partial safety and the signature of a hidden body has unsafe safety. Readback verifies those tags. A native test checks that the logical environment excludes the runtime name and that evaluating the original, its unfolding and a `Nat.brecOn` application of the generated step gives the same result.

A pattern such as `[x]` before `x :: xs` splits the tail a second time. In later rows the matcher associates the recursive hypothesis with the reconstructed constructor. A dependent result may require generalizing the hypothesis across the split. For a constant result type the original hypothesis works directly. Passing an unused recursive result as an argument would force the compiled program to traverse the entire input, even for a test like `isSmall` on `2^64`.

`induction` exposes the induction hypotheses in the branch telescope. `cases` exposes the constructor fields. `rw` matches an equality against a subterm and builds a transport using `Eq.rec`. All generated terms pass through ordinary kernel checking. For a bare polymorphic rewrite lemma, the matcher infers universes and telescope arguments from a candidate occurrence and verifies the specialized equality before using it.

Named record patterns keep field names in the syntax tree until the matcher
knows the scrutinee type. The matcher reads constructor field order from
the structure metadata and passes positional columns to the existing
match compiler. This also covers record patterns nested inside a do
binding with a failure branch.

The `rcases` tactic uses the same match compiler for single-constructor values. It treats names as bindings and groups surplus names into a pattern for the last field. Each `rfl` pattern must identify an equality with an independent variable on one side. The substitution tactic abstracts dependent hypotheses in creation order, binds the equality proof in the motive of `Eq.rec` and reintroduces the hypotheses at their specialized types.

[Equation](lib/equation.ml) exposes the constructor equations of a compiled definition with beta and recursor reduction. The simplifier follows compiled `match_N` and `casesOn` wrappers when a visible constructor selects a branch. It preserves surrounding function heads for later rewrite matching. Before transporting a rewrite it checks whether abstracting the selected subterm would invalidate a dependent argument. When the replacement is definitionally equal, conversion can avoid that transport. Inside a lambda or universal quantifier, the simplifier introduces a fresh local. It lifts rewrites through nondependent contexts with `congrArg`, then closes the proof with `funext` or `forall_congr`. The kernel checks the lifted equality before transport. [Tactic](lib/tactic.ml) uses this operation for a subset of `rw` and `simp`. Rewriting a hypothesis transports its proof forward. Rewriting the target transports the proof of the simplified goal back to the original target. Both paths construct ordinary proof terms. [Kernel.lean](proofs/Kernel.lean) also exercises grouping induction branches, generalizing dependent hypotheses and eliminating nested disjunctions.

The parser records either a positional list of scripts or one script for each new goal. `<;>` and `all_goals` reuse the latter in the context of each proof hole or case. For `cases` and `induction` the matcher supplies specialized hypotheses and constructor fields before the script runs. [Branches.lean](proofs/Branches.lean) checks nested splits, empty inductives and induction with the local induction hypothesis.

`simpa using` transports the supplied proof forward and the goal backward through simplification. `simp_all` repeats simplification of nondependent hypotheses. An explicit reverse rewrite disables its indexed forward rule for that call. Imported simplification attributes can refer to internal theorems. The importer includes these proofs in the checked dependency graph. Rewriting with an equivalence requires `propext` in scope.

[Simp_index](lib/simp_index.ml) stores an immutable discrimination tree for each head. A wildcard consumes one whole argument. Exact edges distinguish nested heads, arities, literals, projections and arrows. Search considers registered arities up to the number of supplied arguments. For a prefix match, the trailing arguments stay in the motive of the equality transport. Search can follow abbreviations while retaining the original term in the proof. Candidates from different paths in a bucket are ordered by priority and registration order. The simplifier tries explicit and built-in rules, then visits indexed pre-rules, arguments, projections on visible constructors and indexed post-rules. It can reject a candidate by its head, arity or literal arguments before trying conversion. A syntactic order orients permutative rules, so commutativity need not oscillate. Search continues past a match that would increase the term. A limit of 256 rewrites bounds a call in addition to the declaration fuel budget.

Partial rewrite applications retain the positions of supplied arguments, including named implicit arguments. A higher-order pattern such as `p x` can determine a predicate by abstracting distinct bound variables in dependency order. The solution must contain no other local from the opened binders. For literal natural number comparisons, the simplifier applies the selected decision procedure and proves the Boolean result by reflexivity before rewriting the proposition.

A stored simplification path can have a different head from the theorem’s left side. For instance, Lean indexes `ne_eq` under `Not` after reducing `Ne`. The importer registers an additional path under the written head. Both paths require the original checked proof. When a parameter is still missing, the matcher can look through abbreviations on either side, such as `List.toArray` and `Array.mk`.

For a conditional equality, the matcher can infer a missing variable from a premise such as `f x = some y` when `f x` reduces to a constructor application. Each premise needs a reflexivity proof or a matching hypothesis. The final theorem application is type-checked. Rewriting uses `Eq.rec` and reversing a rule uses `Eq.symm`. The [simplification proofs](proofs/Simplification.lean) can be replayed without a simplifier.

The parser groups bullet scripts by indentation. `refine` elaborates a skeleton against the target and checks each `?_` with the corresponding script under its local context. `apply` opens the head's telescope, collects constraints from the conclusion and supplied arguments, and turns undetermined explicit arguments into goals. `constructor`, `left` and `right` select a constructor and use the same machinery. `by_cases` uses the current decision procedure. `split` finds a conditional with no loose bound variables and transports each branch using the appropriate `ite` or `dite` equality. `unfold` expands a single definition one layer at a time. Unresolved goals and extra scripts fail. These operations construct ordinary terms without adding trusted kernel rules. The matcher is first-order and does not implement general Lean metavariables or the full tactic language.

## Applications, structures and classes

Unconstrained numerals default to `Nat`. With an expected type, elaboration searches for the corresponding `OfNat` instance. The compiler replaces a closed natural numeral with its raw value only after checking conversion with the selected instance. Prefix negation uses `Neg.neg` and bit-vector literals such as `1#_` use `BitVec.ofNat` with a width inferred from the expected type. Namespace lookup for a dot application can try an intermediate type alias before reducing to its underlying type.

Implicit binders in a section's `variable` command can take their types
from later binders in that command. The same domain reconstruction
handles omitted callback types under arrows. For example, the type
of a pair can fix both inputs of the function applied to its members.
When reconstructing a domain, an index below the current arrow depth
refers to a callback parameter. Such a dependency cannot be represented
by an anonymous arrow and must not be captured by an outer binder.
In a focused proof, `show` uses the same conversion check as `change`.

Application inference and instance lookup share a test for distinct
inductive heads. While inferring an implicit argument from its type,
the solver can rule out a vector where an array is required. It leaves
the argument open for another occurrence, which may supply the vector's
array projection. Reducible aliases and unknown heads remain candidates.
The completed application still goes through ordinary type checking.

Record methods can delegate to a proof about the contents of a wrapper. The elaborator opens implicit method arguments, infers a supplied named callback before matching the goal, and unfolds the wrapper to the callback’s head. This lets the projected operand determine the missing argument. For nondependent implications, `simp` can transport the premise to a proof of the conclusion after rewriting.

A rewrite rule can require a class dictionary that appears only on the right side. [Tactic](lib/tactic.ml) recovers missing carrier types from matched operands and resolves an implicit dictionary when a later instance needs it. The specialized equation must still type-check and match the candidate before transport.

Class recognition follows the result head of an abbreviation through its parameters. Ordinary definitions keep their own status. Explicit type arguments and type ascriptions share a retry path when the surrounding expression supplies a missing index. The elaborator exposes the matching type constructor and uses its hidden arguments to check the original syntax.

An equality proof can require information from both ends of a chain. When synthesis fails, [Application](lib/application.ml) retries with the partially known equality. The receiver constrains the concrete endpoint before the goal supplies the other. The hint does not trigger coercions. No unresolved slot may occur in the proof, and the kernel checks the completed application. A method whose implementation is hidden by a dictionary projection can expose a matching function head without reducing the function itself.

The installed-source driver can request `--all` in [Stock.lean](test/Stock.lean). Stock Lean supplies the public declaration names from its own binary. The driver rejects missing or extra exports, checks all binder kinds and signatures, and can also compare bodies. Conversion uses only the shared imports so a declaration from one side cannot silently stand in for the other.

For theorem exports, [Section](lib/section.ml) orders inferred universes by first use in the open signature before closing over section variables. Explicit universe parameters retain their declared order. Stock signature comparison checks the positions independently of kernel replay.

For a method call on a local variable with a known type constructor, the omitted-binder scan uses the method’s signature. It inserts the receiver at its declared position so callbacks before or after it constrain their input and output universes.

A named argument inside a partially applied callback can determine an omitted binder. When a declaration needs a section variable of inferred sort `Sort u` at `Type v`, [Constraints](lib/constraints.ml) requests a retry with `u = succ v`. [Section](lib/section.ml) reuses the parameter name for the predecessor and rebuilds dependent locals in the declaration’s own arena. Other declarations keep the original sort. Explicit universe parameters stay rigid.

[Auto_bound](lib/auto_bound.ml) shares universe constraints between omitted binder types when the corresponding type constructor arguments share a level. For example, the first argument of `ToStream` can constrain the universe of the iterator in the second. The input and output levels of a parameter such as `m : Type u → Type v` can be constrained separately. An ascription on a definition body can relate existing variables, as in `IterM m α`, where the input universe of `m` is the universe of `α`. It cannot introduce new implicit parameters. An explicit universe list can supply a prefix, as in `ULift.{v} α`. The elaborator also recognizes a maximum of successor levels as a successor. For class projections it follows dependencies through later parameters and the result when inferring which parameters are implicit.

[Quantifier](lib/quantifier.ml) infers an omitted binder domain from uses in applications, type ascriptions and equalities. A trial application asks the regular elaborator for the expected argument type, including the output of a membership instance. The trial shares the declaration’s step budget. It cannot assign later locals to an earlier domain. The normal elaboration pass checks all uses against that domain. Restricted universals introduce an implication and restricted existentials introduce a conjunction.

When the signature scan cannot determine an omitted callback type, it leaves the binder for this same elaboration step. A callback used by `ForIn.forIn` can depend on the element type selected by a local instance. Postpone checking the callback until after instance search so the inferred domain contains no temporary argument slots. An earlier binder such as `init : γ` connects the universe of `γ` to that of the corresponding method parameter.

[Field_lookup](lib/field_lookup.ml) resolves the method and parent projections for both ordinary applications and these trial applications. For a computed receiver such as `(Iter.empty β).fold`, the signature scan also links the producer's result universes to those of the method's receiver when their type constructors agree. The kernel checks the specialized application. In a statement such as `step_empty` the source term `rfl` retains its constant, distinct from the tactic's constructed `Eq.refl` proof.

[Decl_name_gen](lib/decl_name_gen.ml) computes anonymous instance names after elaborating the signature. It walks the result first, then adds `Of` fragments for prerequisites. It considers explicit arguments and implicit type formers, skips proofs and suppresses repeated shapes and enclosing namespaces. A shared index identifies the package that defined each constant. A name can include the current project as a suffix when its constants come from other packages. Capitalization is ASCII only. The algorithm covers a subset of Lean's treatment of projections and syntax.

The scheduler waits for earlier declarations before choosing an anonymous name. It tests each candidate in public and private scopes and records misses for incremental validation. The chosen name is published before later commands can use it. [Anonymous](examples/Anonymous.lean) checks collision handling, method equations, custom numerals and composition.

[Env](lib/env.ml) stores binder kinds for each function argument and its own arguments recursively. An empty list omits an all-explicit suffix. The NDJSON and module readers build this information from children when decoding a Pi, sharing the metadata of repeated subterms. Both writers use the nested information when serializing domains. The elaborator associates it with fresh locals, since two functions can share a kernel type and have different implicit parameters.

A method implementation takes its binder information from the projection after the structure parameters and receiver. For example, in `MonadControl.liftWith`, the first explicit argument is itself a function accepting a polymorphic callback. When the method applies this local function to `fun x => x ctx`, the callback type supplies an implicit type parameter before `x`. For an untyped lambda without an expected domain, the quantifier scan can also recover the domain from a method call such as `x.run r`.

The parser preserves all argument positions on the declaration telescope. Instance binders supply dictionaries while elaborating the declaration type and the value. The native application solver opens the telescope with fresh locals. It places a method receiver at a parameter whose type has the method namespace as its head. For a parameter declared through abbreviations, it unfolds one at a time until that namespace appears. The exposed type determines the order of the parameters for inference. The final application still checks the declared type. It collects universe and implicit-argument constraints from the expected result and argument types, delaying untyped lambdas until other arguments provide input types. A value can determine missing implicit arguments in an ascribed type. For higher-kinded arguments such as `Id`, the solver retries with the input universe learned from later arguments. It can also use a unique local dictionary of the requested class to infer otherwise undetermined arguments. Final application uses the specialized domains. The kernel checks the resulting closed terms.

A type parameter can itself be a dependent family. The solver collects constraints under lambdas and can expose a wrapper when its unfolded head matches the pattern. For an anonymous constructor it can learn hidden parameters from independently inferable fields, then check the fields against the specialized domains. When a concrete type is expected, the solver can insert a single `CoeOut` or `Coe` projection. It only replaces a known projection by the dictionary field after a conversion check. Function telescopes used to infer pending universes are excluded from this coercion step.

When an argument cannot synthesize its own type, a known family in the domain can provide partial context. For example, in `inst.monadLift (pure a)`, the receiver determines the source monad before the element type is known. [Application](lib/application.ml) retries the inner call with that family only after checking it contains no unresolved telescope variables. The inner call infers the element type from `a`. The final application checks both.

The parser separates named values before consuming positional arguments. Auto-bound parameter discovery, normal calls and recursive calls share the name lookup rule. A name in an argument label contributes no dependency, but references in its value participate in scheduling. An explicitly supplied implicit argument takes precedence over inference. An ordinary parameter skipped before a later named argument becomes a fresh local. The solver closes the skipped locals into a lambda after specialization. Parameters with ordinary defaults use Lean's `optParam` in the declaration type and the underlying type in the lambda. Instantiation of each preceding binder specializes later defaults, including references to other defaulted parameters. No kernel rule is needed.

[Structure_literal](lib/structure_literal.ml) elaborates literals and updates. Imported parent metadata distinguishes stored subobjects from projections reconstructed from shared fields. Walk only stored parents for source projections. Use the child's flattened constructor telescope to resolve field types and dependencies. [Structure_fields](lib/structure_fields.ml) resolves each field once, preferring explicit values, then original projections on updates, then declared defaults and finally inherited defaults. Applying the flattened constructor body reconstructs the nested record without a second copy of a diamond ancestor. Use the ordinary constructor when its fields can be supplied directly. This preserves instance binders for parents that Lean synthesizes as a whole.

[Field_tactic](lib/field_tactic.ml) reads a subset of the closed Lean.Syntax quotations attached to autoParam fields. It interprets sequences, extract_lets, infer_instance, exact and first. Exact terms use the native term parser and elaborator. Unsupported syntax fails, and no imported tactic code runs. The resulting term goes through the field type check. A function-valued default supplies dependencies only up to the outer id wrapper. Its result binders are not fields.

When `extract_lets` introduces class values, they participate in local instance search for the following tactics. In an application with further arguments, a law's synthesized dictionary can refine the preceding implicit operation. The replacement must be definitionally equal to the inferred operation. Both arguments are checked at their specialized domains.

For exposed data, proof-valued field defaults can refer to private imports. [Local_rec](lib/local_rec.ml) abstracts their captures into checked theorem helpers just as it does for source proof blocks. Each record site and field share a name across elaboration retries. The parser counts literal sites during the helper traversal. The scheduler reserves sparse source positions using the maximum imported constructor width, including flattened constructors. The public interface is checked independently.

For private data instances, finish resolving the fields before extracting nested proofs in constructor order. Infer each proof’s type and reduce lets and applied lambdas under binders. This gives stable theorem names and signatures even when inherited defaults were resolved out of order. The stock comparison uses Lean names directly so numeric components of private names survive.

A structure or class becomes an inductive block with one constructor. Each projection is a separate definition using the kernel projection primitive. Its type is inferred from the constructor, including substitutions of preceding projections for dependent fields. The scheduler reserves the required source positions before elaborating a layer. A class projection marks its receiver as an instance parameter and turns the class’s own instance parameters into ordinary implicit arguments. Classes skip automatic SizeOf and injectivity generation. The scheduler and generator use the same eligibility test. The two telescopes of noConfusion erase parameter annotations. Constructor-specific noConfusion and ctorIdx retain the original annotations, including outParam. [Auto_bound](lib/auto_bound.ml) recognizes a free type variable passed to a local type constructor such as `m : Type u → Type v` and introduces an implicit parameter inside the field. The projection keeps the binder kinds and names. When an implementation gives bare explicit parameters, the record elaborator inserts omitted implicit binders from the projection.

[Structure_fields](lib/structure_fields.ml) abstracts field defaults over the structure parameters and the fields needed by the value and its type. A default cannot refer to its own field, a later field whose type has yet to be inferred, or a field whose type depends on one of these. An `id` wrapper separates these arguments from the body of a function-valued field. The module writer preserves and checks the argument names. The resolver fills fields on demand, marking active fields to catch cycles. An explicit value takes precedence over a projection from an update source, which takes precedence over the field default. For `{}`, the frontend also tries `EmptyCollection` and reports ambiguity if both interpretations succeed.

[Constructor_helpers](lib/constructor_helpers.ml) opens the shared parameters of a nonrecursive, nonindexed inductive type once and opens each constructor under those parameters. Records also use these fields to prove injectivity. For independent fields, projection congruence turns constructor equality into a conjunction of field equalities. The converse replaces one field at a time. Proof irrelevance handles proof fields. The resulting `inj` and `injEq` are checked theorems. Dependent fields still need heterogeneous equality.

Each constructor contributes one branch of the size recursor. The branch starts at one and adds the sizes of its data fields. The same sum appears on the right of its constructor theorem. A type parameter gets a local `SizeOf` dictionary. A family such as `β : α → Type v` gets a dictionary for every index. Ordinary instance search uses these locals to size composite fields. The module publishes the generated instance both to subsequent commands and through the binary instance extension. The kernel checks every constructor specification by reflexivity. The scheduler reserves positions for the function, the instance and all constructor theorems before assigning the next command a position. Otherwise instance search can reject a new dictionary as a forward reference and select the default zero size.

[Simple_equation](lib/simple_equation.ml) implements the single-equation case of Lean's `mkSimpleEqThm`. When `rw` or `simp` unfolds a definition in a public module theorem, the command records the requested definitions by name. A worker resolves each name against the current interface after incremental cache lookup. It opens the definition's lambda binders, forms the equality with its body and closes a reflexivity proof over the same locals. Parallel requests can coincide. Publication keeps the first copy in the same deterministic order as other declarations.

Exposed definitions get `f.eq_1`. A hidden body gets a module-private equation name. Stock Lean retains these proofs in the public region, even when a private equation refers to a private helper. LeanOx checks every proof and statement against the full environment. It also checks the visible signatures against the public environment before retaining equation proofs. The incremental tests vary body exposure and compare the results of concurrent requests with a clean sequential build.

[Class_info](lib/class_info.ml) computes the output positions and the universe parameters that occur only in outputs. For each source instance it starts with the variables determined by the input positions of the result. It schedules a prerequisite once its input variables are known, then adds the variables determined by that prerequisite. The incremental engine compares this order when validating a cached registration.

[Application](lib/application.ml) indexes an instance returning a class abbreviation under both the abbreviation and its underlying class. Expansion can supply or reorder arguments, so the underlying index computes specificity and dispatch from the expanded result. The solver unfolds the result to match the requested class.

[Synth_instance](lib/synth_instance.ml) opens a candidate with fresh locals. After matching the result, an unresolved ordinary argument must occur in a pending instance domain. Only matching a child dictionary against its domain can still determine that argument. Rejecting impossible candidates here prevents irrelevant membership instances from triggering recursive order decisions during Boolean equality search. It substitutes universe levels before inserting arguments, since the caller may use the same universe names. Missing outputs can be left open in a child query. Every candidate answer gives the remaining prerequisites their own substitution. If those prerequisites fail, search can resume at the next answer. The solver caches only successful fully specified queries within an application. Concurrent declarations share the immutable index and keep separate search state. A single search follows candidate order sequentially.

For `f x`, [Application](lib/application.ml) first checks whether the type of `f` reduces to a function type. If it does not, a `CoeFun` query fixes the input type and leaves the result family and its universe open. Leanox applies the checked projection to the receiver and follows any further coercions with cycle and depth checks. A bad argument to an ordinary function never triggers that fallback.

The parser uses the binding powers from `Init.Notation` and `Init.Control.Basic`. It passes the right operand of `<|>`, `>>`, `<*>`, `<*` and `*>` as a function from `Unit`. The standalone kernel export omits the `macro_inline` attributes on `andM` and `orM`, so the importer restores them for short-circuit evaluation. The compiler projects known functor and sequencing methods before collecting their runtime dependencies.

Instance search tries local dictionaries first. A local instance can be a dependent family `[∀ i, C (F i)]`. The solver opens its telescope with fresh variables, matches the result against the query and checks the resulting application. For a goal that itself requests a family, search can reuse a matching local directly or solve its body under fresh arguments and close the answer as a lambda. Both scheduling and search use the output positions computed by [Class_info](lib/class_info.ml). In `ReadKey α β`, the output `β` and its dependent `Key β` dictionary can be inferred together. Both are checked against the final application. For global candidates, it matches result types, recursively constructs the instance arguments and checks the resulting dictionary against the goal. Cycles are cut off, with an additional depth limit of 32. Candidate lists use descending priority. Within a priority, registration expands reducible type aliases and records a string of concrete and wildcard positions in traversal order. The first difference favors a concrete position. Equal strings favor the newest registration. This approximates Lean's discrimination tree for first-order type patterns. When the first class argument has an inductive head, [Application](lib/application.ml) merges candidates for that head with generic candidates, using the same ordering. Other goals use the full list. Incremental validation tracks the full ordered list in both cases. A source instance introduces a dependency for every subsequent command. This conservative scheduling preserves which instances can be used at each source position. The [instance model](proofs/Instances.lean) proves preservation of a leading sequence of higher-priority candidates, tie order and sequential composition. The [compiled tests](test/compiled_test.ml) compare this model with the actual registration function and a stable sort on every sequence of zero through seven registrations at priorities 100, 1,000 and 2,000. The theorem `firstSelected` preserves the first successful candidate under the assumption that every discarded candidate fails. Tests compare the merged lists with a filter over the compiled model on all 9,331 sequences of up to five registrations, with two priorities and three head classifications. The theorem `retry` covers a failed prefix followed by another block of candidates. Tests exercise the solver itself on all 255 sequences of up to seven choices between two outputs and all four combinations of available score instances in [Outputs](examples/Outputs.lean). These tests check the selected output or exhaustion against the compiled model. They leave the correspondence between unification and the model's success predicate unproved. The [class example](examples/Classes.lean) tests a mid-file change to addition, including deterministic exports and compiled behavior.

The NDJSON kernel export omits the attribute environment. [Instances.lean](bridge/Instances.lean) generates an index of `Init` classes, record fields and instance priorities. Only names present in the loaded prelude participate. To regenerate the embedded prelude and its metadata with the pinned toolchain, run

```sh
python3 tools/refresh_prelude.py
```

The build checks the trusted prelude and primitive exports against each other and the toolchain pin. Their version and commit generate Lean_release for binary I/O, the CLI and exports.

The two optional iterator fragments extend that same export. [tools/loops.sh](tools/loops.sh) produces the full list and array snapshot. With `--ranges` it adds the range iterator. Run the same binder extraction on each snapshot. Save only the extra bytes after the preceding snapshot in `lib/loops.{ndjson,binders}` and `lib/ranges.{ndjson,binders}` respectively. [The oracle test](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/loops.py) compares both concatenations with fresh exports. Dune freezes the three environments separately. The parser records which fragment the commands require and the incremental import key includes this choice. Only one snapshot needs decoding per project. Explicit preludes and binary imports retain their own selection rules.

## Pattern syntax and conversions

[Parser](lib/parser.ml) follows `slean-elab/src/binders.rs` for pattern arguments and `builtin_notation.rs` for anonymous functions. A parenthesized expression keeps a counter for its own `·` placeholders. Their order is fixed during parsing, before elaboration can reverse operands or duplicate branches. A nested pair of parentheses gets a fresh counter. A pattern lambda collects ordinary arguments first and matches them in source order. Alternatives with a common right-hand side keep separate rows and lexical bindings. [Matcher](lib/matcher.ml) uses the constructor telescope to expand a final `..` and insert wildcards for implicit fields. A named pattern binds its whole argument before specialization so later substitutions update the alias too.

When the imported environment supplies `CoeT`, [Application](lib/application.ml) asks for a dictionary at the source type, actual value and target type. The ordinary instance solver follows the graph from `Init.Coe`. Projections are expanded only after checking definitional equality. This preserves coercions that target a type with `NatCast` and also supports a small standalone prelude containing only individual coercion classes.

## Sequencing and early returns

[Parser](lib/parser.ml) expands the supported `do` syntax into binds, actions, returns, local definitions and branches. It extracts nested `←` expressions in source order. A guard that returns early puts the remaining statements in the other branch. A failed binding pattern can take its own alternative. The parser expands `if let` into a match with a wildcard fallback. For `←` it lifts the action once before splitting on its result. The other branch and the continuation remain outside the pattern bindings. Independent declarations and input batches can run in parallel. Each block retains the order of its actions.

A dictionary with a universally quantified type needs its input types before search can introduce its binders. [Synth_instance](lib/synth_instance.ml) defers an unresolved telescope just as it defers a class with a missing input. In `String.split`, a later `ToForwardSearcher` instance determines the iterator family needed by earlier quantified dictionaries. The next pass resolves them with the learned substitution. If the pass makes no progress, application elaboration still requires every dictionary when building the checked term.

When the input type of an unannotated callback is unknown, [Application](lib/application.ml) first tries to resolve class constraints whose input parameters are available. For example, the output of instance search for the state type of `modify` can determine the type of the variable in `fun st => { st with ... }`.

[Do_notation](lib/do_notation.ml) splits the expected type into a monad and result, derives the input and output universes and infers each bound type separately. It constructs ordinary applications of `Bind.bind` and `Pure.pure` using the selected dictionaries. A different source monad can use `liftM` after abbreviation expansion and `MonadLiftT` search. An identity continuation can disappear only when its result type agrees with the bound type. For example, returning a natural number as an optional natural number must keep the inserted coercion.

A `let mut` introduces a local. Each subsequent assignment checks the previous type and rebinds it. A branch whose continuation needs updated state passes the assigned variables to a shared local function. This avoids duplicating the rest of the block. Following `slean-elab-do` and `Lean.Elab.BuiltinDo.For`, a loop carries the outer variables written by its body in declaration order. The state is a right-nested product, a single value or `PUnit`. For early returns an additional `Option` stores the result, with `Unit` padding if there are no mutable variables. `break` and `continue` select `ForInStep.done` and `ForInStep.yield`. An early return selects `done` and forwards the stored value through enclosing loops.

Iterator search leaves the element type and universe open. A proof binder also leaves the membership dictionary open and receives a proof tied to the actual collection. All-numeral list and array literals try a rigid element first to approximate Lean's search before numeral defaulting. This handles the two different choices tested by `Loops.custom` and `Loops.inferred`. General postponement of metavariable constraints remains incomplete.

[Loop_codegen](lib/loop_codegen.ml) recognizes saturated calls with the standard list, array and range dictionaries and `Id` or `Option`. It validates reachable definitions against the frozen iterator snapshot before emitting a tail loop. The callback can be inlined under that loop, preserving early termination and monadic failure. Other dictionaries keep the ordinary call. Iterations remain ordered and the compiled batch scheduler distributes independent calls.

The shared lowering pass projects known methods from closed dictionaries and combines saturated calls. For `BEq.beq` it calls the selected comparison directly when the field has a known constant head. A custom comparator supplied by a parameter still goes through its dictionary. Given a lambda continuation and a selected `Option.bind`, it checks the two constructor equations with a fresh payload and continuation before lowering to `Option.rec`. Unknown dictionaries retain dynamic dispatch. The `Option.getD` branches return thunks so strict evaluation skips an unused default. [Actions](examples/Actions.lean) exercises both a custom bind and a large unused default. The [sequencing proofs](proofs/Actions.lean) describe the source behavior.

### String interpolation

[Lexer](lib/lexer.mll) keeps literal chunks separate from token arrays for embedded terms. Each embedded term uses ordinary lexing, including nested records, comments and recursive interpolation. Escaped opening braces remain literal. [Parser](lib/parser.ml) applies the appropriate conversion to every nonempty piece, including literal pieces, and combines the results from left to right. A wholly empty interpolation converts one empty literal.

[Lower](lib/lower.ml) inspects the selected method before specializing a closed dictionary. It can eliminate identity and eta wrappers while leaving custom conversions intact. Compiled `String.append` uses the runtime's UTF-8 representation after validation against the [pinned reference](tools/primitives.sh). For a left-associated sequence, the code generator can concatenate the resulting strings in one pass. Kernel conversion continues to use the checked definitions.

## Executable code

[Vermod](vermod/DESIGN.md) specifies the contract audit, boundary
schemas, shared Lean inputs and cross-language conformance tests.
The [LeanOx adapter](VERIFIED-MODULES.md) translates versioned requests
at build time. [Module_report](bin/module_report.ml) reads the checked
environment and contract audit. [Module_schema](bin/module_schema.ml)
serializes the same types used to generate the OCaml interface. Only
reporting builds stream the environment to the adapter for hashing.
The generated libraries have no dependency on Python
or Vermod at runtime. The host test driver receives only calls and
the shared comparator checks its output against stock Lean examples.

[Entry_schema](lib/entry_schema.ml) uses the output target to type each entry.
Programs only need schemas for arguments. The [JSON driver](lib/driver_codegen.ml)
can print arbitrary constructed results. Libraries also require a schema
for the result. [Binding_codegen](lib/binding_codegen.ml) derives the
public signature and the corresponding input and output conversions in
one traversal. Each [codec](runtime/bindings.ml) has a single OCaml type
for both directions. A Lean `Option α` uses OCaml `option` and delegates
the payload to the same codec as a standalone `α`. A sealed signature keeps the runtime representation
private. Both targets use the same lowered functions and optimizer.

[Module_contract](lib/module_contract.ml) checks named theorems after
the kernel pass and before lowering. It follows definitions from the
statements for coverage, then audits dependencies including proof
bodies for axioms. The scheduler explicitly trusts `propext` and
`Quot.sound`. The policy library requires no axioms. An integer bound
must apply the entry to every Nat binder in order and compare the
result to one binder with `Nat.le`. It changes only the boundary codec.
[Boundary_types](lib/boundary_types.ml) emits record and variant
declarations in dependency order, sharing one codec per Lean type.
A constructor argument that names a member of its own inductive family
becomes a reference. Each member is checked before the family can be
published. A generation request uses one checker over the already
checked environment. Entries are closed, share reductions and each
receive the full reduction budget. Neither the checker nor the schema
table crosses requests. For a family without universe parameters, the
table caches its generic declaration independently of its applications.

Parameter binders must be types. The schema records their positions
and checks that recursive references pass those parameters unchanged.
Constructor payloads omit the parameters, matching the erasure in Lower.
A codec factory accepts one converter per type argument and constructs
the recursive conversion records together. Child conversions use the
local records directly. Binding_codegen names closed codec applications
at module scope in dependency order. Generic field conversions stay in the scope of their factory parameters.

A public function can also quantify over data types. Entry_schema
records their erased positions while discovering the argument types.
The OCaml call supplies E in those slots. Each call uses a fresh
extensible variant constructor per type variable, local to
`abstract_codec` in [bindings.ml](runtime/bindings.ml). Packing and
pattern matching on that constructor preserve the OCaml type without
a cast. An unexpected tag fails to decode. Conversions depending on
those tags are shared within the call and never published globally.
A type-only function takes unit so the result generalizes in OCaml.

Function conversions reverse the direction for arguments. When Lean
calls an OCaml function, the adapter decodes its input and encodes
its result. A returned closure does the reverse and keeps its original
type tags alive. Outer binders have already become locals, so a Pi
body with a loose index depends on the argument and is rejected.
Callbacks run only in the generated program. Theorems quantify over
pure total functions and provide no guarantee about OCaml effects.

The emitter reserves a whole family before visiting external dependencies.
Lean declaration order determines the OCaml `type … and` group and its
matching `let rec … and` group of conversion records. Constructor names
in mutual groups include the type name, so siblings can both use `more`.
Each conversion calls the corresponding child codec. Only finite acyclic
inputs correspond to Lean values.
The same signature seals the runtime and supplies the public .mli.
Both files are staged before publication. Individual renames are
atomic, so use the Dune rule to coordinate readers of the pair.

The [scheduler example](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/examples/verified_scheduler/dune) generates
the partition functions from [their proofs' source](proofs/Scheduler.lean).
The host enforces positive grain and schedules the resulting intervals.
The kernel checks the Lean definitions and proofs. Correct translation,
conversion and execution still depend on the compiler and runtime.

The JSON driver accepts `Lean.Name` as an array of strings and natural numbers and `Char` as a string containing a single Unicode scalar. [NameParts.lean](proofs/NameParts.lean) models the conversion between components and names after parsing. It leaves JSON validation and the runtime representation outside the proof.

The CLI checks the whole input before compiling the requested roots. Each worker lowers a reachable declaration into a pure expression language using fresh local ids. Proof and type arguments retain their positions as erased values. Only dependencies that remain in the lowered program need executable implementations. Successive batches discover outgoing dependencies, including mutual recursor references. The linker orders definitions by original declaration group. Native closure calls use OxCaml functions. A saturated global call statically names its destination. Partial applications become closures. Natural operations use Zarith.

[Lower](lib/lower.ml) applies inline annotations before discovering executable dependencies. Imported annotations come from the `Lean.Compiler.inlineAttrs` extension. The module writer orders entries by `Name.quickLt` and reads them back during staging. Source and binary metadata are separate from the kernel definition hints. Each declaration has an independent expansion budget, so scheduling cannot affect which calls are expanded.

- `macro_inline` substitutes level parameters and arguments before lowering the result. This permits lazy arguments to conditionals. The frontend rejects recursive macro definitions and hidden public macro bodies.
- `inline` and `always_inline` specialize saturated applications, retaining local bindings for nontrivial runtime arguments. Partial calls can still produce closures. The ordinary budget of 64 expansions per declaration also applies to `inline_if_reduce`. Forced and macro expansions bypass this heuristic and use the overall step limit.
- `inline_if_reduce` can contract a recursor on a visible literal or nullary constructor. A stuck recursor retains the call. This is a limited form of Lean's case analysis.
- `noinline` prevents expansion. The native backend also requests `[@inline never]` on the generated OxCaml function. Primitive operations and dedicated conditional forms keep their own lowering rules.

[OpenSubstitution.lean](proofs/OpenSubstitution.lean) models substitution when the replacement mentions an outer variable. Its proof relates evaluation before and after lifting free indices through a binder. The elaborator uses this operation to reduce beta redexes under binders in inferred result types, including the type of `Sigma.snd` specialized to a constant family. Closed arguments still use the kernel’s ordinary instantiation path.

[Inlining.lean](proofs/Inlining.lean) models substitution of a literal for a de Bruijn index. The induction maintains agreement between environments under each binder. Compiled tests exercise indices 0 through 39 at 32 depths with three literal values. This leaves general multi-argument substitution and code generation unproved.

Lean 4.36 stores the Boolean decision in the first field of `Decidable`. Equality can obtain the decision by specializing a local or global `DecidableEq` dictionary. The elaborator emits `ite` or `dite` and checks any named branch hypotheses. The shared lowering pass converts saturated conditional applications into branches before evaluating either alternative. The OxCaml backend emits pattern matching. The interpreter backend emits a terminal case in a helper with the free variables of its alternatives, keeping the continuation shared. The pinned primitive reference covers the comparison and branching operations used here.

Recursor bodies come from the validated computation rules. When the rule passes unchanged minor premises to recursive calls on direct fields, the generator emits a local pattern match and drops unused recursive hypotheses. Higher-order cases can use the general compiled rules. For singleton elimination from a proposition, the compiler recovers computational fields from their positions in the indices. This supports the accessibility recursor underlying well-founded recursion in the [library example](examples/Library.lean). Natural folds use an ascending loop. A direct tail call on an accumulator becomes a descending loop.

For a natural accumulator updated by a single addition of a literal or captured variable, the generated program calls `descend_add`. It computes `step * count + seed` using the checked arbitrary-precision operations and calls the original zero branch once. A successor uses step one. Neither an index-dependent increment nor doubling the accumulator qualifies. [LocalRec.lean](proofs/LocalRec.lean) proves the formula for both addition orders and its preservation under a terminal function. The recognition pass and emitted OxCaml are outside this proof.

For a single accumulator, [Codegen](lib/codegen.ml) checks whether the step uses only its two inputs, captured variables, small natural literals, let bindings, `Nat.succ`, `Nat.add`, `Nat.sub`, `Nat.mul`, `Nat.div` and `Nat.mod`. Specialization of a higher-order call can expose such a step. When both runtime inputs and all captures are immediate Zarith naturals, [the runtime](runtime/runtime.ml) runs this step on unboxed machine integers. Adding nonnegative machine integers can overflow only into a negative result. Multiplication checks the bound before multiplying, and subtraction saturates at zero. Division by zero yields zero and remainder by zero returns the dividend. On overflow the loop restarts from its original inputs with arbitrary precision. The step restriction excludes effects during replay. The base case runs once, outside the overflow handler.

`Descent.restartCorrect` in [Inlining.lean](proofs/Inlining.lean) proves that the restart agrees with an exact loop under a per-step correctness hypothesis. It does not verify the machine instructions or code generator. The compiled suite checks 280 arithmetic loop inputs against kernel evaluation, including large initial values, overflow during addition and multiplication, saturating subtraction and zero divisors.

The backend generates one deterministic source listing with `--emit-ml`. For executable builds, the number of object partitions is bounded by the requested jobs and the ceiling of the entry count divided by 16. Functions reached by more than one partition and their dependencies go into a common base. Mutually defined recursors stay together. After compiling the base, the scheduler builds private objects concurrently and links them with a small driver. The compiler runs with explicit argument vectors in a temporary directory, and only a successful build replaces the destination.

The runtime represents inductive values by constructor names and immutable field arrays. Input strings, literals and formatter output use immutable UTF-8 strings. A field projection or a generic or specialized string recursor materializes Lean 4.36.0's byte array structure with its erased validity proof. Both forms work for hashing, formatting and JSON output. The [display example](examples/Display.lean) proves that matching on the string constructor and rebuilding the string preserves the value. The library tests also check reconstruction by projection. A compiled batch shares immutable globals. Each call owns its intermediate values. The scheduler reports batch errors in input order. The `panic!` and `unreachable!` terms elaborate to `panicWithPosWithDecl` with a Unicode source column. The native runtime emits each diagnostic on the calling domain and returns the instance default. The interpreter backend uses Lean's borrowed calling convention. The runtime has no general IO monad or Lean C ABI support.

[Arrays](runtime/arrays.ml) stores a logical length alongside the backing array and an atomic count of claimed slots. Only the visible prefix belongs to the value. A push can claim the next free slot once, write it and then return the longer prefix. A competing push, an extension after a pop or a capacity miss copies the visible prefix into a new buffer. Pop shortens a view and set copies before writing. Generic projections and recursors can still observe the logical list field.

A compiled batch divides the domain budget among requests. A request with at least two domains can split a map or filter over more than 2,048 elements. Chunk size is the larger of 1,024 and the length divided by four times the domain budget, rounded up. Each worker builds its chunk privately with a nested budget of one. Joining in input order preserves the order of retained elements. The code generator disables splitting for each entry point that can reach a panic diagnostic or a checked access with a runtime bounds error. Folds and short-circuiting predicates keep their sequential traversal.

[ArrayChunks.lean](proofs/ArrayChunks.lean) proves the ordered join law for arbitrary trees of mapped or filtered arrays. For a positive grain it then constructs a partition using the scheduler's chunk count and slices at successive multiples of the grain. Induction on the chunk count shows that the first k pieces reconstruct the prefix up to the kth boundary, clipped to the array size. The final boundary covers the input. Tests compile this model and compare it with the optimized traversals and independent Python calculations. The proofs leave memory ownership, allocation and scheduling to the implementation. [Array tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/arrays.py) compare 3,169 outputs to Lean on one and eight domains, exercise competing pushes on a shared prefix across batch boundaries and check diagnostic order.

[Lower](lib/lower.ml) checks the reachable native implementations of printing, string operations, array operations and hashing against the pinned reference declarations and their dependencies before emitting code. This extra check is specific to compilation. Kernel conversion keeps opaque operations opaque. [Hash64](lib/hash64.ml) supplies wrapping 64-bit mixing and UTF-8 string hashing to both the module writer and the generated executable. The runtime preserves the `UInt64` wrapper around `BitVec` and `Fin` so projections see the unsigned result.

[Pretty](runtime/pretty.ml) renders Lean format trees with separate explicit work lists for lookahead and output. It accounts for the starting column, signed indentation, hard newlines in text, alignment and the two flattening behaviors. A width probe stops when it overflows or finds a forced break. The renderer rejects an individual indentation over eight million spaces. It produces plain text and ignores tag metadata.

## Verification and outstanding work

[The reference benchmark](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/tools/bench_references.py) rebuilds the
Rust checkers, logs revisions and validates each verdict. For installed
modules it disables the LeanOx cache and uses slean's cold proofs mode.
For exports it passes the same NDJSON path to all three checkers.
Gruszka packs the export in memory. The optional prepacked measurement
times a second Gruszka invocation on a freshly generated Susz file.
Wall times include process startup. [FASTER.md](FASTER.md) records the
workloads, revisions and results.

With `STOCK_BATCH` above one, [the stock runner](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/stock.py) reads the import graph from the header checker after it verifies the source headers against the binaries. The runner selects a large dependency closure, then adds modules with overlapping closures. It excludes candidates that import a group member or are imported by one, including transitive paths. A generated empty module imports the group. Leanox checks shared dependencies once. For each source the Lean replay bridge creates an environment with only that source’s imports. A failed build marks every member of the group as failed. Comparison failures remain specific to a single member.

The source oracle stages the installed dependencies of a local package next to the locally compiled files. This preserves lookup of installed siblings once the first local file creates a package directory. It links individual module parts and IR companions. The temporary directories are removed without following the links.

`make check-facades` rebuilds installed modules containing only imports,
scope delimiters and settings, excluding sources exercised by `check-stock`.
The runner builds `Init` as its own root because the project loader
resolves an imported `Init` from the installed library.
The scan selects candidates only. Stock Lean must replay each output and
confirm that both public and private regions on both sides contain no
constants. The ordered imports must agree in both regions, including
export, meta and import-all flags. The extension comparison also checks
aliases, protected names and match patterns. These files exercise module
assembly against installed dependencies and count separately from tests
of declaration elaboration. The ordinary `--all` comparison continues
to reject empty reference interfaces.

The runner compiles [Stock.lean](test/Stock.lean) into a temporary Lean module once per suite invocation. Only comparison processes see that directory on their Lean search path. Each comparison starts a new Lean process and reads both public interfaces once. Private parts are indexed separately for structural body checks. The temporary directory lives until all workers finish.

[Stock.lean](test/Stock.lean) checks signatures of rebuilt modules against the installed public declarations. An explicit `--levels` group allows Lean to normalize universe expressions in the signatures of `instHashableProd`, `Std.DTreeMap.toList_iter` and selected hash map iterator lemmas. The default comparison keeps the order of maxima. The `--option-callback` mode checks equality of two applications whose last argument is a function out of `Option`. It builds a proof using `Option.rec` for the two cases, `funext` for the continuations and `congrArg` for the applications. Lean’s kernel checks that the proof has the equality of the complete bodies as its type. For selected definitions it also compares the terms from both private module parts after renaming universe parameters by position. For the `--convert` signatures in the string slicing and dependent hash map tests, Lean checks both types and their definitional equality in an environment built from the shared imports alone. For `--defeq` bodies, Lean checks conversion in the installed environment so it can unfold its own generated helpers. The test first expands local definitions and theorem proofs from the generated module to prevent an accidental lookup of Lean's version.

For `--cases` the kernel compares applications to constructor arguments with symbolic fields. When the inductive itself comes from the rebuilt module, both sides may refer to it only after the test verifies that the inductive block, its constructors and recursor rules agree with the installed module and do not depend on other local definitions.

- `make test` runs without Lean. The suite covers the four slean inductive/eta fixtures, a modified proof, invalid references and universes, native positive and negative programs, evaluation, serial and parallel verdicts, and work distribution. It compares 320 evaluations of six native functions with the corresponding terms compiled by Lean and stored in `test/data/functions.ndjson`. Both sides use Leanox reduction. The oracle suite separately checks the generated terms using Lean's kernel, including the 766 arithmetic equations.
- The executable tests check 2,148 Boolean comparisons with standard and custom instances, check 766 arithmetic equations against machine-integer calculations and explicit boundary values on one and four domains, compare 640 compiled results against kernel reduction, check dependency partitioning and output order across batch boundaries, and exercise malformed input, partial application, recursive structures and proof erasure.
- `make oracle` checks the embedded instance metadata against the pinned toolchain and runs Lean source checks and Lean's replay checker against generated exports. It compiles [Library.lean](examples/Library.lean) through both the bootstrap and native frontends, checks Unicode string handling and tests compiled merge sort on 48 additional lists against the host sort. Standard Lean verifies by reflexivity that the default order on natural-number lists agrees with the specialized comparator. It also confirms rejection of a constructor type referencing an unavailable constructor. The nonterminating structure-eta fixture is deliberately confined to the native suite.
- [Interpolation tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/interpolate.py) compare 1,878 interpolated strings and 938 evaluations of the [joining model](proofs/Interpolation.lean) with standard Lean on one and eight domains. They include escaped braces, multibyte characters, embedded nulls, nested interpolation, custom dictionaries, format rendering and integers larger than a machine word.
- [Display tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/display.py) compare 1,893 results with standard Lean, including widths 0 through 139, large naturals and embedded nulls. A separate module built by both compilers checks eight signatures and four instance bodies. A Lean client imports the generated module and synthesizes instances.
- `make arena` exercises four suites from an external Lean Kernel Arena checkout. See the [instructions](LEANOX.md#lean-kernel-arena) and [results](BENCHMARKS.md).
- `make compare-olean MODULE=Lean` compares binary declarations against `leanexport` and checks argument binders independently against the Lean environment. The smaller oracle suite covers `Init.Prelude` and a freshly compiled three-part module. [Compacted region tests](test/compact_test.ml) exercise malformed inputs without Lean.
- `make compare-extensions MODULE=Lean` compares decoded aliases, protected names, classes with output positions, structure fields and parents, global instance priorities and synthesis orders, and inline attributes with the environment loaded by [Extensions.lean](bridge/Extensions.lean). The reference program enables Lean initializers. Use only trusted modules. [Mixed project tests](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/mixed.py) exercise import order, shadowing, cache invalidation, compilation, replay and sibling isolation.
- Further kernel work includes proving arithmetic shortcuts, conversion corner cases and connecting the Lean models to the executable algorithms. Full native elaboration, runtime and compiler coverage, complete phase and visibility checks, remaining environment extensions, persistent incremental builds and the language server remain separate substantial ports.

### Reading executable Lean IR

[Ir_decl](lib/ir_decl.ml) describes Lean 4.36 IR and decodes it over
either compacted objects or runtime values. It checks tags and field
counts and returns immutable declarations. These retain no references
to the source image. The evaluator, ahead-of-time compiler and
reachability analysis use the same traversal of direct calls and
partially applied functions.

[Ir](lib/ir.mli) indexes `Lean.IR.declMapExt` in a module's `.ir` and
`.ir.sig` pair. A single read of the public `.olean` supplies exported
symbols and initializers. Additional initializers from the IR follow
in declaration order. For files written without the `module` header,
the public `.olean` itself contains the IR, imports and attributes.
Both paths use the same declaration index and lazy decoder. The inspector `ir_show --entries` reads a
requested part with the earlier parts its pointers may reach. An IR
implementation sees its signature, the server sees the public part,
and the private part sees both server and public parts.

```sh
dune build --profile release tools/ir_census.exe
_build/default/tools/ir_census.exe "$(lean --print-libdir)" 8
```

The census decodes each companion on a separate domain and merges the
per-module summaries. The installed Lean 4.36.0 library has 2,588
companions with 419,741 function bodies and 1,029 extern declarations. All
decode, and every function called without a body is one of those externs.
Those 1,029 names are the runtime an interpreter needs before it can run
arbitrary compiled Lean code. The census lists them by call count, led by
array, natural number, string, reference cell and machine word operations.
Decoding took 3.7s on one domain and 0.43s on eight on the Apple Silicon
machine in a single run each, before the loader also read export tables. The oracle alias runs the census.

### Measuring startup dependencies

[ir_reach](tools/ir_reach.ml) uses the runtime linker and
`Ir.iter_initializers`. Marking a module before descending into imports
handles shared dependencies and reentrant plugin loads. The evaluator
owns the lock and runs each action. The analysis uses a private table
and records action names without executing them. It rejects missing
imports. A named initializer supplies a value for its declaration.
An action without a separate initializer runs for its effect.
The [linker test](test/ir_link_test.ml) reenters a shared import
and separately raises in its first action. No later action, sibling
or parent may run after the failure.

```sh
dune build --profile release tools/ir_reach.exe
scan=_build/default/tools/ir_reach.exe
lib=$(lean --print-libdir)
"$scan" "$lib" 8
"$scan" "$lib" 8 Lean
"$scan" --constants "$lib" 8 Init
```

The default combines Lean startup with `Lean.Elab.runFrontend`.
Giving a module alone selects its startup actions. The scan links
that root's imports, as the runtime does with `--root`. Entry names
must resolve in that closure. The graph follows direct calls,
partial applications and exported Lean implementations of externs.
Dynamic lookup by name can reach other functions. `--constants` also
includes every nullary IR body in those modules, even unused ones.
Workers decode separate modules and the caller merges their root lists.

### Running Lean IR

[Ir_eval](lib/ir_eval.ml) normally links all companions on separate
domains and merges their declarations in path order. With explicit
`--root` arguments, [Ir.closure](lib/ir.ml) uses the same parallel
[discovery queue](lib/module_files.ml) as kernel imports. It resolves
each module in search path order and merges the inputs in deterministic
dependency order. Each directory is checked for a companion first and
then an embedded object. A modular object whose companion is missing
is an error, even when a later directory provides the same name. Unrelated programs with the same entry name stay
outside the index. Root selection controls linking. Initialization
still follows the requested actions and entry owners. The two loaders
share discovery and cycle checks, with separate file readers and
resolvers. The kernel reader never loads executable bodies from IR.

For modular files the IR companion supplies the imports. The linker also needs exports
and initializer attributes from the public `.olean`. For that second
read, [Olean_decode.extensions](lib/olean_decode.ml) opens the extension
array with a name table private to that image. It checks the objects it
reads and leaves unrelated constant and import data untouched. A full
module import still validates the constant arrays and reads the header.
The linker merges public and companion actions in their original order.

[Ir_index](lib/ir_index.ml)
counts the entries once, then fills a power-of-two array of nullable
entry references. Each entry already holds its key. Linear probing
stops at the matching name or the first vacant slot. At least half
the slots stay vacant, and the interface permits no mutation after
construction. The first occurrence of a repeated specialization
determines both the code and its owning module. Each
entry carries its address and a reference to its module's decoder.
The module lock protects its shared name table. On a cache miss the
reader takes that lock, checks the entry again and atomically publishes
the declaration after a successful decode. A failed decode can be
retried. Later readers need one lookup and an atomic read.

The file image stays mapped while the program uses it. Each machine
resolves the shared declarations for its own domain and keeps its own
step budget and evaluated constants. The [link test](test/ir_link_test.ml)
checks physical sharing across readers of `Init.Prelude` and checks
both link orders for two independent loads of its declarations.

[Ir_code](lib/ir_code.ml) resolves a function the first time that
machine calls it. Callee names become direct references, `inc` is
dropped and `dec`/`del`
clear the variable's slot (Lean's reference counting marks there that the
frame lets go, so the collector can reclaim what Lean would free), each
jump points at its join point's code, and a call whose result is
returned immediately becomes a tail call, so IR loops run in constant
stack. A constant is evaluated once per machine. Variables take frame
slots by lexical depth (the branches of a case share slots, a join's
body starts after its parameters): Lean numbers variables across the
whole declaration, and frames sized by those numbers were mostly empty,
3.8 GB of them while elaborating a 100-line file, some large enough to
go straight to the major heap. Compiling that file got 12% faster and
resident memory fell from 3 GB to 1.8 GB.

[Ir_frame](lib/ir_frame.ml) uses that same numbering for calls.
Function parameters start at slot zero. Join parameters start at
the lexical depth of the join. Resolution therefore needs only a
base and a count for a join, and the arity and frame size for a
function. It checks the arity of every jump. [Ir_moves](lib/ir_moves.ml)
plans simultaneous assignments at resolution time. A destination with
no remaining readers can be overwritten. Each such copy releases its
source. What remains is a permutation, handled by swaps along each
cycle. The interpreter follows the plan and jumps to the shared body
without allocating a temporary array. [The exhaustive test](test/ir_moves_test.ml)
compares the plan with reading a frozen frame first.

Resolved calls read directly from the caller into a fresh frame.
[The frame allocator](lib/ir_frame_stubs.c) has separate entry points
for direct calls and closures. Both check the destination range, copy
caller arguments with source checks and represent erased arguments
by unit. A closure also supplies an immutable prefix. No frame aliases
the caller, even on a tail call.

For a small nonempty frame, the allocator initializes just the local
slots before installing the parameters. Between allocation and the
last store it cannot call back or allocate. If a source index is
invalid, it fills the remaining slots with unit before raising.
A major frame starts fully initialized and uses `caml_initialize`
for references into the nursery. The [allocator tests](test/ir_gather_test.ml)
exercise valid and invalid transfers across the size boundary.
The [frame test](test/ir_frame_test.ml) forces a minor collection
inside a 300-parameter callee with a young caller argument or capture.

A closure holds its target, arity and an immutable array of captures.
Both the interpreter and the [native emitter](tools/ir_aot_values.ml)
create this representation directly. The host list interface converts
at the boundary. Saturation uses the array length.
Each resolved application site remembers the first named function
it calls with exactly the remaining arguments. The reference belongs
to the machine that resolved the site. An identical name object leads
straight to that function cell. All other names go through the machine's
string table without replacing the reference. This avoids repeated
writes when many different closures pass through one site. Each call
reads the cell's current state and the actual closure's captured values.
If the target has resolved code, the frame
takes the captured values first and copies the remaining operands
directly from the caller. This preserves argument order and keeps
resolved code private to the executing domain. The frame checks the
actual parameter count, even when a closure claims another arity.
First calls, host callbacks, partial and excess applications still
use lists. An excess application passes the list suffix to the result.
Instruction and expression dispatch pass the machine and frame
explicitly. OxCaml compiles the instruction walk as a loop with
`[@loop]` and inlines expression evaluation at a binding. A tail
call enters the same evaluator in tail position.
Clearing a dead slot consumes no fuel. [Probe.Calls](test/data/ir/Probe/Calls.lean) checks the
permutation and partial application paths against Lean. A separate
[IR test](test/ir_frame_test.ml) forces an overlapping jump and
rejects arity mismatches.

[Ir_value](lib/ir_value.ml) defines the values. OxCaml's collector owns all
storage and every value is treated as shared, so `isShared` is true and
`reset` never yields a reusable cell. A boxed scalar, a constructor
without fields, a machine word and an erased argument share the
representation of a Nat. A value is a [Lean_obj](lib/lean_obj.ml), the
layout compiled code uses. A Nat is a Zarith `Z.t` (an immediate, or
a custom block when big), a `String` an
OxCaml string, a constructor with fields a mixed block tagged with its
constructor index (object fields, then the scalar area as raw words, Lean's
small scalars packed in them by byte offset, then one raw identity word).
The mixed-block header stores the scanned field count plus one in eight
bits. For Lean's largest constructor with 255 object fields, a fully
scanned block holds the fields at their usual offsets and a final pointer
to the raw words in a separate block. Both layouts keep the scalars and
identity outside the collector's scan. The [layout test](test/lean_obj_test.ml)
checks the boundary through promotion and compaction.

The interpreter and both emitters compute scalar byte offsets with
`Ir.scalar_byte_offset` before execution. At access time `Ir_value`
distinguishes offsets from the start of the payload (IR) and from
the scalar suffix (runtime helpers). It checks the lower bound before
subtracting the base and checks the remaining space without adding
the width to the supplied offset. For a mapped constructor, one
unboxed layout supplies the field count, suffix start and byte length
to the reader. The [frame tests](test/ir_frame_test.ml) exercise both
origins and the wide layout before and after saving and mapping.

Resolution computes the scalar word count and folds fieldless
constructors into immediate values. For a block, `Ir_value.map_ctor`
reads fields from the current frame into their final slots. The
allocator zeroes the scalar area once. The `ir_aot --values` backend
uses the same constructor operation.

For the experimental frontend, `ir_aot --select FILE DIR` reads one
IR name per line. [Layout](tools/ir_aot_layout.ml) checks that each
selected name has a body before writing files. Only selected edges
participate in grouping mutually recursive functions and modules.
[Code generation](tools/ir_aot_values.ml) calls selected functions
directly and leaves other definitions and constants with the current
machine. As in the interpreter, `Ir_code.direct_call` chooses eligible
externs and removes erased arguments. Generated units bind each primitive
once and read its operands with `Ir_value.leaf`. No domain shares a
machine or frame through those bindings.

Each linked program owns its compiled table. Before initialization,
[Ir_selection](lib/ir_selection.ml) compares every linked selection
with the generator's input, including its entire body. A named
selection records each defining module. A function may be omitted
only if both its module and its name are absent and no installed
body refers to it. A specialization provided by a different module
is still checked. The complete selection needs no additional traversal.
For a smaller closure the installer gathers all direct and partial
calls from the present bodies, whose bytes must match before any
registration. This lets LeanIR run from its own imports. The separate
`--emit --values` mode follows exported symbols and always checks
its complete graph.

An unselected callee may change implementation, but its signature,
body versus extern status and symbol must still match. A named selection
can call an extern whose implementation comes from a different root.
The installer checks its export binding when the provider is linked.
If both provider and implementation are absent, that binding may be
missing. A changed binding still fails. The call goes through the
runtime resolver and fails if the implementation is unavailable at
execution. The runner compares exact bytes emitted by the same OxCaml serializer with sharing disabled.
It never unmarshals the bytes. All checks finish before registration
because direct calls can bypass the table. This guards against stale
generated code. It does not authenticate the library.

Both paths charge `Ir_eval.step` before each executable instruction.
`Ir.tail_call` identifies calls whose return is folded into the same
step. Join declarations and reference count annotations cost no steps.
Use the runner only for trusted execution. Kernel replay never runs IR.

Everything else is a host value, one constructor each of the extensible
`Lean_obj.host`: arrays, byte arrays, closures, references, thunks, handles,
packed region objects, and floats (an OxCaml boxed float in a `value array`
would make it a flat float array). Each host extension carries one
boxed payload. Its fully scanned tag-zero block has two fields, the
extension slot and the payload. Even a constructor with only object
fields has an unscanned identity word. The only fully scanned
constructor blocks are the wide ones described above. This lets
`is_host` classify a block from its header without reading its fields.
`Ir_value.value` is abstract with the kind `value non_float`, so
arrays of values are pointer arrays.

Lean tasks can share a suspended computation. [Ir_value](lib/ir_value.ml)
stores its state in an atomic cell. The first domain to acquire its mutex
evaluates the suspension. Waiting domains recheck the cell after taking
the mutex, and every later read of a successful result is lock-free.
Region serialization uses the same force operation as the interpreter.
A compacted thunk already stores the result.

Lean's IR distinguishes an unboxed scalar from the object passed
through a polymorphic function or saved in an environment extension.
On a 64-bit target `UInt64`, `USize`, `Float` and `Float32` boxes are
zero-tag constructors containing a scalar word. The interpreter and
checked emitter share `Ir_value.needs_box`. A direct call reads the
declared result representation. Initializer publication and `evalConst`
exchange boxed objects. For example, a widget's hash in a pair needs a
box even if the number fits in an immediate. The compacted region oracle
passes lists of all four types between Lean and LeanOx in both directions.

`Ir_value.Integer` owns the signed interpretation. Lean stores a small
`Int` as an unsigned 32-bit pattern. The same scalar means −1 as an
`Int` and 4294967295 as a `Nat`. The positive `Int` 4294967295 has a
heap object instead. A host `BigInt` keeps heap integers distinct from
scalar Nats of the same magnitude. Above the Nat scalar range a Zarith
block suffices for both. `ptrAddrUnsafe` returns the full tagged word
for a scalar. Compacted regions store a heap number with the sign in
the used limb count, even when its magnitude fits a scalar.

Arrays are persistent ([Varray](lib/varray.ml), one
polymorphic module that compiled code shares): the newest version owns the buffer
and older versions record their differences, so linear use updates in
place, as Lean does for unshared arrays, and shared use stays correct
without reference counts. Arrays are shared across domains (references,
task results, promises) and reading an old version reroots its family,
so each buffer operation holds the family's lock, one compare-and-set
(a `Mutex` cost the compiled benchmark 12%). A frozen cell keeps its
original extent and an immutable reader. Element reads use that reader
without locking. A pop changes only the visible length. The first
update or snapshot under the lock materializes the full backing store,
even through a shorter view. Publication follows successful decoding.
A failed read releases the lock so another operation can retry.

Each edit records its inverse. An assignment saves the displaced
value. A swap saves just the indices, since reversing the path swaps
the same pair again. Both use one lock acquisition and one version
transition. The root counts edits against the buffer. After as many
edits as the buffer's capacity (at least four), the next edit starts
a new family. This bounds a reversal by the capacity and amortizes
the copy over the preceding edits. [Array tests](test/varray_test.ml)
cover shortened views, failed reads, concurrent first updates and
reversals through mixed assignments and swaps. Without that bound,
old versions of `PersistentHashMap` nodes (32 slots) sat 40,000
differences away and initializing `Lean` took 80 s. The bound
brought that down to 0.55 s.

[Byte_vector](lib/byte_vector.ml) represents a byte array as either a
string from the host or an immutable prefix of a growable buffer. Only
one child can claim the first unused byte of a prefix. The claim is
atomic and the child becomes visible only after the write. A competing
child copies exactly the parent prefix. No reader or copy operation
accesses the unused suffix. When the buffer fills, the next child grows
it geometrically up to the host string limit. A linear chain of pushes
therefore takes linear total time. Extending an older, already claimed
version costs a copy.

Size and indexed reads use the prefix directly. A consumer needing a
string, including region export and byte-array identity comparison,
gets a cached immutable snapshot of exactly those bytes. Concurrent
readers may compute identical snapshots. String updates and arbitrary
byte replacements still copy.

[Ir_runtime](lib/ir_runtime.ml) resolves extern functions over these values.
A family chooses its operation during resolution, so an operation it
lacks is counted as open. [Ir_primitive](lib/ir_primitive.ml) describes
operations that take one, two or three values without a machine context.
This includes effects on objects passed in, such as writing a reference.
[Ir_text](lib/ir_text.ml) groups UTF-8 string, byte array and slice
operations. It supplies the same typed primitives to the interpreter
and generated modules. Slice offsets are byte offsets. The parent
slice can be mapped, so `field_of` decodes its payload and offsets
before inspecting their representation. The five-argument comparison
and slice copy use the general adapter.

For a direct call to a known primitive, [Ir_code](lib/ir_code.ml)
removes erased and `void` operands once using the declaration. The
instruction reads the remaining operands from the frame through
`Ir_value.leaf`. Only the immediate check is inlined. For blocks,
the reader leaves mapped constructors in place and passes the
tag of a mapped leaf to the same decoder used by `view`. That
decoder handles strings, big numbers and arrays. Primitives use the same tag,
field and scalar accessors for mapped and heap constructors. This
also lets an array or reference keep the original value when the
primitive only stores it. A call through a closure or by name uses
the same function through the general extern adapter, which still
materializes a one-level view. IR bodies, compiled
overrides, initialized constants and arity errors keep their ordinary
dispatch and diagnostics. The instruction costs the same step as before.

[Ir_word](lib/ir_word.ml) implements all ten machine word types. Values
on the interpreter stack have the same representation as their unsigned
bit pattern as a Nat. The arithmetic itself uses native 64-bit operations.
The low bits give wrapping results at every width. Division, comparison
and arithmetic right shifts read signed operands through sign extension.
An integer converted to `Float` rounds directly to double. For `Float32`
the conversion preserves a guard bit and whether any lower bit was set,
so a double rounding cannot turn a near miss into a tie.

[Ir_profile](lib/ir_profile.ml) reads Lean's profiler options through
the compiled getters. Each machine remembers the last immutable options
object and its setting. Each action charges its full duration to its
parent as child time and records only its own time. A suspended fiber
takes the current frame with it so unrelated work on that domain
cannot become a child. Individual reports go to the current Lean
error stream. A mutex protects the process-wide category totals.
Display takes an immutable snapshot and writes it to process stderr
after releasing the lock. Simultaneous workers can overlap in time.

[Ir_os](lib/ir_os.ml) is the operating system as Lean's `IO` sees it:
handles and the standard streams, paths, directories and metadata, the
environment, clocks, the platform and the build constants. `IO.appPath`
captures the executable's absolute path at startup so a later directory
change or runner replacement cannot break discovery of a sibling solver.
A handle reads
ahead like C's `FILE`; each domain has its own current streams, as each
thread does in Lean. Errors are Lean's own: [a small C stub](lib/ir_os_stubs.c)
classifies an errno with the constructor and text Lean's runtime gives
it, from a table read out of Lean's runtime and keyed by errno name, and
supplies nanosecond `stat`, the clocks, `flock` and the target triple.

[Ir_environment](lib/ir_environment.ml) coordinates access to the process
environment across IR domains. A short lock protects reads and updates.
Child launches can overlap. Each registers before copying the environment
and stays registered through `posix_spawnp`, which can read the parent's
`PATH`. A pending update stops new launches and waits for current launches
to return. Running children hold no lock. Native libraries accessing the
environment independently do not participate in this protocol.

Child processes start with `posix_spawn`, which is safe while other
domains run, unlike `fork`; a program that cannot run, or a directory
that cannot be entered, gives a child that reports it and exits with 255,
as Lean's does. Lean closes a child's taken standard input when its last
reference goes; its own code takes the input only to write it and drop
it before reading the child's output, so here the taken input closes when
the parent first reads that output or waits for the child. Host objects
such as handles extend `Ir_value.foreign`, an open type, so each module
adds its own without touching the value type. The general IO heartbeat
counter changes only when explicitly set. The kernel keeps a separate
task counter.

[Ir_system](lib/ir_system.ml) serves synchronous Unix queries from
`Std.Internal.UV.System`. Paths, clocks and error conversion use the
same operations as `IO`. Environment and account queries read the
current process on each call. Group records carry an unboxed 64-bit
ID after the name and members, while user records have optional boxed
IDs. The [Unix resource calls](lib/ir_resource_stubs.c) return the
sixteen UInt64 fields of `RUsage` as one scalar block, with CPU times
in milliseconds and peak RSS in KiB. Priority calls follow Lean 4.36
in narrowing the process ID to 32 bits and checking the signed priority
before narrowing it. On Unix, direct calls to the Windows time zone
database return Lean's two operation-specific invalid argument errors.

[Hardware queries](lib/uv/hardware.ml) read the same libuv archive as
the pinned toolchain. The [Unix binding](lib/uv/stubs.c) copies the
public libuv 1.x records before freeing each native array. CPU times
are five UInt64 fields in milliseconds. The speed follows the model
and times in the scalar section. Interface records keep libuv order
and share IP conversion with DNS. The [probe](test/data/ir/Probe/Hardware.lean)
compares stable fields and hashes the complete interface list.

Process titles use the same binding. Like [Lean 4.36](https://github.com/leanprover/lean4/blob/v4.36.0/src/runtime/uv/system.cpp#L23-L48),
the getter uses a 512-byte buffer. Setters for titles and environment
variables share the embedded NUL check. The host controls argument
storage. When libuv has no writable argument buffer, both operations
report its error through `IO.Error`, as in stock `lean --run` on macOS.
Without the archive all eight calls stay unresolved.

The [IR probe](test/data/ir/Probe/System.lean) compares per-process
facts against Lean's other APIs inside each runner, then compares
stable observations between the runners.

[Decode](lib/decode.ml) is the one decoder of Lean's `Name`, `Level`,
`Expr` and `ConstantInfo` into kernel declarations, a functor over a view
of Lean objects. `Olean_decode` applies it to compacted objects addressed
by pointer (the `native` loader, `olean_write`); [Ir_kernel](lib/ir_kernel.ml)
applies it to runtime values, packed or built. (`leanox check` reads
`.olean` files through the flat store, `olean_store.ml`, a separate
decoder tuned for that path.)

The kernel bridge ([Ir_kernel](lib/ir_kernel.ml)) answers Lean's
`addDeclCore`, `addDeclCheck` and explicit `addDeclWithoutChecking`.
[Ir_kernel_decl](lib/ir_kernel_decl.ml) uses the same signature and
value checks as the substitution checker. Ordinary definitions,
including standalone partial definitions, check before insertion.
An unsafe definition or a mutual block first checks every signature
against the original environment. Members of a block have distinct
names and share their universe parameters and safety annotation.
Lean's persistent `Kernel.Environment.add` builds a private extension.
All members are visible to the bodies. Only a successful check
returns the extension. An open body can never be decoded as a closed
one, even through a reference from an earlier member.

For unsafe inductives a field such as `Unit → m (Stream m)` mentions
the family but returns an application of a local type constructor.
That occurrence affects the recursive and reflexive flags. It supplies
no induction hypothesis. Direct recursive fields still supply hypotheses.
For unsafe declarations, the written type determines whether a nested
inductive application is visible. An array of `IO.Ref Tree` introduces
array and list recursors. Unfolding the reference alias would incorrectly
introduce recursors for the reference implementation and its proof field.
The source checker and binary replay both use `Recursor.analyze` for
these unsafe families. Replay checks the rules independently in Nbe.
Safe families retain the positivity check and reject this pattern.

[Ir_kernel_env](lib/ir_kernel_env.ml) looks up constants in Lean's kernel
environment by their original `Name`. Each domain owns the decoder,
its arena, the reverse map to Lean names and the cache keyed by
`ConstantInfo` identity. Only Lean values move between domains.
Decoded terms never leave their arena, so each arena can number them
consecutively. The internal name with no components decodes back to
`Name.anonymous`. A single empty component is quoted by `Env.name_part`
and stays distinct. Runtime declarations can use both. File entries
still require a nonempty key matching the declaration. Lookups first
consult the supplied environment, even when a worker has already
decoded a constant with that name. The
decoder shares the logical fields of a constant between
the kernel and elaborator. The kernel keeps the outer binders for
recursor generation. Only the elaborator collects argument names,
nested binder information and source group membership. The
pinned primitive declarations are immutable and shared after a single
initialization. Imported constants precede the
ones being added (kernel `line`). A safe declaration may not use unsafe
or partial constants. Primitive dependencies (`Nat.add`, …) must equal
Lean's `Init`. The bridge constructs the four quotient constants at
`init_quot`. Both addition APIs validate inductive and quotient
packages. LeanChecker replays one quotient declaration for each of
the four constants. The kernel environment's `quotInit` flag records
successful package installation, so later requests reuse that environment.
The presence of a name alone cannot authorize reuse. Unsafe inductives relax positivity while retaining checks
on field types, constructor results and recursors. LeanOx also guards
against replacing an existing constant on explicit unchecked insertion.

[Ir_kernel_error](lib/ir_kernel_error.ml) keeps the constructor tags
and fields of Lean's `Kernel.Exception` together. A rejected declaration
can replay inference with the query syntax table and its own universe
parameters. [Ir_kernel_diagnostic](lib/ir_kernel_diagnostic.ml) follows
the failing subterm through binders, reconstructing Lean's local context
with the original names, types, binder annotations and let values.
Replay can refine a rejection and can never accept the declaration.
Some failures still return `Kernel.Exception.other`.

[Ir_inductive_error](lib/ir_inductive_error.ml) replays failed
inductive signatures in two stages. It checks the family types against
the input environment, then checks constructors with all family names
in a private extension. This lets Lean shorten those names in error
messages. It uses the same telescope code as recursor generation to
reconstruct the locals from Lean's nested-occurrence scan and the
fields of earlier constructors. No constructor or recursor is inserted
by replay. The normal success path still validates the complete block
before publishing any of it.

Both environment APIs distinguish unchecked addition, ordinary checking
and checking with an `IO.CancelToken`. For an ordinary declaration the
bridge tests the token after name, universe parameter and closedness
checks, before type inference. A pending interruption cannot replace a
more specific header error. An unchecked addition has no token.

[Ir_kernel_scope](lib/ir_kernel_scope.ml) applies a declaration's
heartbeat limit against work already done in the current task.
Zero lets the check proceed without a limit. Each checker charges
the larger of reduction and inference steps or fresh scratch terms.
Steps can stop a reduction in progress. Allocation is sampled when
the checker returns or raises, before publishing an extension.
All signatures and bodies in a mutual block share that allowance.
The compiled front end gets `Kernel.Exception.deterministicTimeout`
on exhaustion. The standalone proof checker keeps its own fuel.

The same bridge passes both checked entry points' `maxRecDepth` to
the substitution checker. Lean 4.36 scales a nonzero argument by 16
in machine-word arithmetic. A call to inference, weak-head reduction
or conversion borrows a level and returns it on success or exception.
Consecutive binders of the same kind share a level. Following the next
head of a reduction also stays at the same level. A request to reduce
a subterm such as a recursor's major premise borrows another. Each
checker owns its counter. Siblings and other tasks retain their allowance.
[Probe.Depth](test/data/ir/Probe/Depth.lean) checks the boundary,
an unlimited call, a chain of type aliases and the scaling wraparound.
Optimized reductions can take a different number of levels from Lean.

Each top-level IR call and submitted task starts at zero. A suspended
fiber saves its count and restores it on resumption, as exercised by
the [task test](test/task_budget_test.ml). The units are local to
LeanOx. Exact cutoffs can differ from Lean, whose kernel takes
different reduction steps. Standalone kernel queries and general
runtime allocations are still unmetered. Polling for cancellation
during inference remains open.
[Probe.Declarations](test/data/ir/Probe/Declarations.lean)
compares exceptions and environment visibility with the pinned kernel.

[Ir_kernel_query](lib/ir_kernel_query.ml) implements `Kernel.check`,
`Kernel.whnf` and `Kernel.isDefEq` with the substitution checker.
Each call owns its terms, local definitions and syntax. It follows
`FVarId` references through the supplied local context, including let
values. Only the input decoder can resolve free variables. A variable
absent from that context stays neutral during reduction. Its type is
`Null`, so inference fails if it needs that type. Typed locals retain
their direct pointer through OxCaml's `or_null`. Imported declarations
use a closed decoder in the same arena. A side table
records the source expression for each binder. Substitution and
lambda inference carry the source to the new binder, even when two
binders have identical kernel children.
[Ir_query_syntax](lib/ir_query_syntax.ml) gives an annotated occurrence
its own id, sharing its kernel node with the underlying expression.
It retains the original metadata maps across substitution. Weak-head
reduction consumes the outer annotation. Lean's constructors rebuild
the answer with its names, annotations and cached flags. The checker
has no IR evaluator for proofs. The flat store has no syntax table.

Inductive declarations ([Ir_inductive](lib/ir_inductive.ml)): the
constants are built as Lean values with Lean's binder names, as Lean's
`add_inductive_fn` does (`motive`, `t`, the fields, `field_ih`), over a
small builder of locals and binding that calls Lean's own `mkForallEx`,
`mkInductiveValEx`, `Name.appendAfter`. What needs the kernel (the
eliminating universe, K, recursive/reflexive/nested) comes from LeanOx's
`Recursor.generate`, and LeanOx's kernel then checks the whole block, its
recursors against its own construction, so the builder is presentation
and is not trusted. A nested occurrence (`List Tree` in a constructor of
`Tree`) is a family of its own, built on the occurrence with the nested
type's constructors instantiated, in the order LeanOx's kernel finds
them, rather than Lean's detour through auxiliary types renamed back:
the constants are the same (`Tree.rec_1`, `motive_2`).

Installation order matters too. Lean writes the private constants by
traversing the environment's persistent hash map. Entries that share a
bucket can retain insertion order. Ordinary blocks install all types,
all constructors and then all recursors. A block with nested occurrences
installs each declared type with its constructors and recursor, followed
by the auxiliary recursors. In the [declaration test](test/data/front/LeanDeclaration.lean),
`Count.Step.rec` and `Count.Batch.parts` share their low ten hash bits.
Interchanging them changes the private declaration order.

Substitution can turn a constructor's field type into an application
such as `(fun _ => Tree) key`. For the minor premise the builder keeps
the original field type. To determine the induction hypothesis it
contracts the head application as it opens the field's binders.
[Ir_beta](lib/ir_beta.ml) shares argument collection and de Bruijn
substitution with the metavariable traversal. That traversal also
expands lets. The builder only exposes the head lambda. The ordinary
kernel still generates and compares the complete recursor and its
computation rules. The [client proof](test/data/front/Basics.use.lean)
reduces through two nodes of a two-argument family.

`mkCasesOnImp` is built the same way; the elaborator
adds the result as a definition, which the kernel checks.

`evalConst` ([Ir_env](lib/ir_env.ml)) decodes the IR the compiler
stored in the environment (`Ir.Decls`, the decoder of `.ir` files, over
runtime values) and adds it to the running program with what it calls.
Compiled code stands for a declaration only if the environment has the
declaration from the module the program compiled it from. A name keeps
its declaration once declared, since closures and evaluated constants
refer to it by name; Lean reuses names across environments (each
`#eval` compiles its own `_eval`), so a declaration that differs from
the program's, and whatever calls it, is declared under a fresh
version of its name. `runInit` runs the initializer of an imported
declaration whose module the program does not have, the same way, and
gives the declaration the value (`context.set_initialized`), as module
initialization does for the program's own modules.

A nullary `evalConst` reads an imported initializer's published value
first. If Lean's regular init attribute identifies a declaration whose
initializer has yet to run, the call returns Lean's `Except.error`.
This lets an attribute handler recover when applied in the defining
module. The initializer never runs a second time.

The [source runner](tools/Run.lean) tokenizes frontend arguments and
passes each option to Lean's `ShellOptions.process` for validation,
early exit and changes to compiler options. A single alias table supplies
both long and short spellings. Long-only options keep their internal
codes private. For `--print-prefix` and `--print-libdir`, Lean's
`shellMain` derives the installation paths from the running executable
via `IO.appPath`, independently of the search path for imports.
The scanner accumulates file operands
while processing options, so Lake can give the source path first and
`--setup` last. At `--` it appends the untouched arguments. At `--run`
it passes the remaining arguments directly. A parameter ends a short group and takes
the rest of the group or the next argument. A partially consumed group
at `-r` remains in the file list, matching the upstream option scanner.
The shell passes plugin paths and explicit symbols to Lean unchanged.
Only the runner's `--plugin-ir` bindings can select an IR initializer.
`LeanOx.run` prepends
`--run` to the same `LeanOx.shell` entry so postponed compilation is
disabled and program arguments remain untouched. Only options backed
by the interpreter are exposed. The `runMain` extern uses the same
environment lookup as `evalConst`. If the requested declaration is
missing, an unrelated linked definition such as Lake's `main` cannot supply it. Lean checks
the source signature before emitting IR. The interpreter passes the
argument list when present, followed by the world token. Successful
`Unit` and `PUnit` results already represent exit status zero. An IO
error prints Lean's diagnostic and returns one. The CLI's named entry
uses the same calling convention and trusts the requested signature.

Compacted regions (`.olean` parts) are read in place, as Lean maps
them. `Lean.CompactedRegion.read` ([Ir_region](lib/ir_region.ml)) loads a
part read-only. Concurrent reads share the published mapping. Each
read acquires one reference under the registry lock. Only the last
free removes the path, so other tasks can still resolve dependencies.
Packed values keep their mappings alive independently of the registry.
The loader returns the root as
`Ir_value.Packed`: a region and a byte offset. The evaluator reads a
packed object's tag, fields and scalars straight from the bytes, a field
being another packed object or a boxed scalar; nothing is decoded ahead.
Runtime functions receive their arguments through `Ir_value.view`, which
decodes one level (a constructor with packed fields, a string, a big
number, or an array read from the region until first updated); deeper
reads go through `tag_of`/`field_of`/`u64_of`, which decode leaves and
leave constructors packed. The file base resolves serialized pointers
and may repeat across files with the same key. For `ptrAddrUnsafe`,
caches and compaction, each mapping reserves its own aligned range
once. The runtime identity is that base plus the object offset, even
for an unpacked constructor or array view. These identities are 0 mod 8.
Fresh heap addresses are 4 mod 8. A `.server` or `.private` part resolves pointers
into the parts it depends on. Reading every part of `Init`, `Std` and
`Lean` and walking their constant names takes 1.64 s on one domain and
0.16 s on eight, with memory equal to the files; decoding everything
eagerly took 28 s and 9.4 GB.

`CompactedRegion.save` (the same module) writes a value's object graph
with `Compact_write`, the writer LeanOx's own `.olean` output uses, at the
address Lean derives from the key's hash, walking the graph once and
sharing by identity. A `Compactor` remembers what earlier parts of a
module wrote, so `.server` and `.private` parts point into them. Lean
imports the `.olean` files Lean's front end writes on LeanOx.
[The front-end test](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/front_end.py) runs Lean's front end on LeanOx
over [fixtures](test/data/front) through [Ir_compile](lib/ir_compile.ml),
compares the messages with `lean -o` byte for byte and compares the
public and full declaration views with the same comparator as the
bootstrap. Stock Lean then imports both `.olean` files and checks the
output of each client. A fixture may import modules
Lean compiles first (`InitUse` imports `Inits`, whose initializers run
through `runInit`).
The [query fixture](test/data/front/Queries.lean) distinguishes
locals by their free variable ids even when their user names agree.
The [SAT fixture](test/data/front/Sat.lean) checks DIMACS output for
large atoms separately from the solver and the bit-vector proof.
The [bit-vector probe](test/data/ir/Probe/Bitvectors.lean) compares
the computed hash fields of nested expressions with stock Lean.
It exercises all ten constructors, every unary and binary operator
and a 130-bit constant. The ordinary frontend suite also checks the
`omega` and `grind` examples below against installed dependencies.
The [declaration fixture](test/data/front/LeanDeclaration.lean) defines
two mutually inductive types and a pair of mutually recursive functions.
Its [client](test/data/front/LeanDeclaration.use.lean) checks the
generated recursors, rewrites with the imported theorem and reduces
a concrete tree.

[The library build](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/init_build.py) uses the same
[front-end comparison](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/frontend_oracle.py). The [stage planner](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/bootstrap_stage.py)
sends each round of newly discovered source paths to the
[OxCaml scanner](tools/check_headers.ml) in one batch. Domains parse
headers independently. Documentation commands end the scan before the
body. Results follow input order and use Lean's dependency JSON format,
including a row for each failure. Only the work list is deduplicated.
The ordered import lists keep external and repeated dependencies,
including both implicit imports of Init. A missing header or a parser
error fails the build. Independent modules run in separate processes.
After a compilation failure, the driver compares successful branches
and previously verified dependencies. It excludes failed and blocked
jobs even when their files remain from a previous build. Only complete
builds can publish a stage or run clients.

With `AOT=1`, the Make source targets pass Dune's checked executable
to the same driver. [The generation rule](tools/aot/checked/dune)
owns a directory because the set of OxCaml units depends on the IR
call graph. The installed Lean library is outside Dune's source tree.
The rule therefore rereads it on each requested build and lets Dune
compare generated files by content. Ordinary builds leave this rule
disabled. The runner still checks each linked input before execution.

The [build queue](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/bootstrap_queue.py) walks the graph in reverse
topological order. Each module's priority is its estimated cost plus the
largest priority among its direct dependents. Source bytes estimate
compilation work. One average file's worth of bytes per module accounts
for process startup. The coordinator submits only enough work to fill
free slots, so a newly ready module on a long chain can run next.
A module becomes available to its dependents after both compilers succeed
and their messages agree. Failed imports block their descendants while
independent modules continue.
Each side imports the modules it wrote. `--installed Init` selects a
shared base library and refuses a local copy that would shadow it.

After comparing logical declarations the driver checks executable
declarations from both formats with `compare_modules --ir`. [Ir_compare](tools/ir_compare.ml)
uses the same decoder as the evaluator on both trees. It compares
ordered imports, exported symbols, initialization actions and every
decoded function or extern in order. It ignores storage addresses,
object sharing and fields the evaluator does not decode. This is a
comparison of the interpreter's inputs. It executes no IR and does
not establish correctness of either compiler. Files without a module
header contribute their embedded IR. A selected compiler stage
undergoes the IR comparison again, including older manifests that
predate the check. The negative test swaps executable code while
preserving identical logical declarations.

For a full-source comparison, [bootstrap_stage](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/bootstrap_stage.py)
records the toolchain and a SHA-256 digest per module over both trees'
sources, three object parts, IR and IR signature. The driver removes
stale outputs before each compilation and publishes the manifest
after the library comparison succeeds. An explicit `--extend DIR`
requires a subset closed under imports and a different output directory.
The driver checks the copied files against the pinned sources and
recorded digests before compiling dependents. It compares the entire
graph again and checks the reused digests before publishing. Examples
and clients always run again. This detects changes to trusted local
artifacts. An earlier stage can come from another LeanOx revision.

`make std-collections` tests the hash set and tree set dependency
chains this way, then runs the same client against both outputs with
stock Lean and checks the LeanOx roots with the separate proof checker.
`make std-lemmas` runs the same sequence on the larger lemma closure.
The [proof client](test/data/front/StdSetLemmas.use.lean) checks
both explicit lemma applications and simplification.
`make std-sets` builds the complete set imports. The
[client](test/data/front/StdSetRoots.use.lean) exercises iterator
lemmas, decidable equivalence and bounded tree slices. The same
client runs under `make bootstrap-sets`, which adds `Init` as a
source root and removes the installed base from the dependency
exclusions. Each compiler then consumes its own generated `Init`.
`make bootstrap-data` adds the full `Std.Data` import. Repeated
`--client` options run both the set client and a
[data client](test/data/front/StdData.use.lean) with stock Lean.
The latter checks that two extensional maps agree on repeated keys,
parses integers from a byte slice and proves signed parsing correct
for decimal representations of natural numbers. The standalone
checker reads each resulting root with the store cache disabled.
`make bootstrap-std` adds `Std` and a [third client](test/data/front/Std.use.lean).
It proves a bit-vector identity using a simplifier lemma from `BVDecide`,
checks calendar arithmetic across a leap day and exercises IPv4
round-tripping and rejection. Each client imports the corresponding
build in a fresh stock Lean process.
`make bootstrap-environment` continues through `Lean.Data.Json` and
`Lean.Environment`. Its [client](test/data/front/LeanEnvironment.use.lean)
decodes a name from JSON and retains two versions of a persistent map.
After adding an axiom to an empty kernel environment, it checks the
old and new views and the exception on a duplicate addition.
`make bootstrap-lean-data` adds `Lean.Data` and its
[client](test/data/front/LeanData.use.lean). The client converts a
file offset after a Greek letter and a supplementary Unicode character
into an LSP position. It checks the UTF-16 column and the inverse UTF-8
offset after JSON-RPC serialization. Inserting that column into a name
trie changes the longest matching prefix only in the new version.
The [parser client](test/data/front/LeanParser.use.lean) for
`make bootstrap-parser` parses and reprints terms, tactics and commands.
It also checks rejection of incomplete input and trailing tokens.
The [command client](test/data/front/LeanCommand.use.lean) for
`make bootstrap-command` checks that a local universe disappears
when its scope ends. It elaborates a definition in a namespace,
infers its type in the updated environment and proves its value
outside the namespace.
The [frontend client](test/data/front/LeanFrontend.use.lean) for
`make bootstrap-frontend` passes the previous snapshot to
`IO.processCommandsIncrementally` across two edits. It replaces
a definition with an ill-typed one and then corrects it. The old
definition and the temporary diagnostic must disappear. A proof
in the final edit uses both the retained and replacement definitions.
The [simp client](test/data/front/LeanSimp.use.lean) for
`make bootstrap-simp` imports `Lean.Elab.BuiltinCommand` and
`Lean.Elab.Tactic.Simp`. It exports a definition, opens a theorem
for a single example and runs `simp only` on a goal and a hypothesis.
Both builds must reduce the exported definition to the same value.
The [arithmetic client](test/data/front/LeanOmega.lean) for
`make bootstrap-omega` exercises `omega` on natural division,
integer inequalities and remainders. The bootstrap driver's
`--example` option runs a stock client against both dependency
trees and also compiles the client with each frontend. The module
comparison then checks the generated proofs. The Make target checks
the resulting LeanOx module with the store cache disabled.
The [importing client](test/data/front/LeanOmega.use.lean) uses the
proof of both word bounds to build a pair of `Fin (2^64)` values from
a `Fin (2^128)`. It evaluates inputs on either side of the first
carry and at the largest possible input.
`make bootstrap-declaration` adds `Lean.Elab.Declaration` and the
mutual recursion example. The driver builds all examples before
running the `--client` files, so the declaration client can import
the examples from the two generated trees.
`make bootstrap-deriving` adds `Lean.Elab.Structure` and
`Lean.Elab.Deriving`. The [example](test/data/front/LeanDeriving.lean)
extends a chunk with a worker number, proves that moving work preserves
the chunk and derives instances for both structures. The
[client](test/data/front/LeanDeriving.use.lean) uses the equality proof,
checks the inherited fields through JSON and tests ordering and hashing.
`make bootstrap-tactics` adds `Lean.Elab.Parallel` and seven tactic
modules. The [example](test/data/front/LeanTactics.lean) proves how
the count and cost of two batches combine. In `MetaM.par'` two jobs
assign different values to the same initially open metavariable and
another throws an exception. Both frontends must collect results in
input order and leave the original metavariable unassigned. Stock
Lean [imports the result](test/data/front/LeanTactics.use.lean) and
reruns the computation.
`make bootstrap-bvdecide` adds `Lean.Elab.Tactic.BVDecide`.
The [SAT example](test/data/front/Sat.lean) exercises incremental
solving, congruence with uninterpreted functions and the LRAT path
for a carry identity. It checks the diagnostic for the sole unsigned
eight-bit counterexample to `x + 1 > x`. The [stock Lean client](test/data/front/Sat.use.lean)
uses the imported identity to prove that doubling is a left shift.
It prints the axioms of both theorems. Each uses a native verification
axiom generated by Lean. During independent replay the kernel accepts
these declarations as axioms and keeps IR execution disabled.
`make bootstrap-grind` adds `Lean.Elab.Tactic.Grind`. The
[example](test/data/front/LeanGrind.lean) combines quantified rules,
congruence and natural number arithmetic to show that splitting a
batch preserves lookups and keeps tickets distinct. A third proof
normalizes a polynomial for the offset of a grid cell. A
[stock Lean client](test/data/front/LeanGrind.use.lean) specializes
the first two results, rewrites with the third and lists the axioms
of each proof.
`make bootstrap-all-tactics` adds the `Lean.Elab.Tactic` umbrella.
The [cache example](test/data/front/LeanAllTactics.lean) uses
`split`, `solve_by_elim`, `injection` and a focused `conv` rewrite.
Its [client](test/data/front/LeanAllTactics.use.lean) evaluates a hit
and a miss, uses the two-job theorem and lists the proof dependencies.
`make bootstrap-elab` adds `Lean.Elab` and compiles
[Scheduler.lean](proofs/Scheduler.lean), the same source that Dune
uses to generate the OxCaml bindings. The bootstrap takes example
paths directly and derives client and module names from each filename.
Stock Lean [imports the scheduler](test/data/front/Scheduler.use.lean)
from each build. It checks the three demo ranges and proves that
the worker owning a live index is unique. The client reports
`propext` for coverage and `propext` and `Quot.sound` for ownership
and disjointness.
`make bootstrap-meta` adds `Lean.Meta`. Its
[example](test/data/front/LeanMeta.lean) opens two lambda binders,
checks which local variable the body refers to, then increments that
variable with `replaceSubexpr` and type checks the result.
The [client](test/data/front/LeanMeta.use.lean) imports the metaprogram
and checks the resulting function on pairs of distinct arguments.
`make bootstrap-lean` adds the compiler, server and top-level Lean module.
[LeanRoot](test/data/front/LeanRoot.lean) defines a round-robin increment
and proves its bound for a nonempty pool. The [client](test/data/front/LeanRoot.use.lean)
checks the imported IR declaration with `Lean.IR.findEnvDecl`, runs the
function and specializes the proof. This comparison still starts from
the pinned toolchain's IR for the frontend. After the library has
passed declaration comparison, `init_build.py` switches the interpreter's
library search root to the rebuilt tree for the examples.

`ir_run --compile SOURCE OUTPUT` links and initializes Lean. It resolves
`lean_shell_options_mk`, `lean_shell_options_process` and `lean_shell_main`
by exported symbol in that IR tree. The host passes the output path and any
`-Dname=value` options in order, then the source path. Lean owns the option defaults, module name,
frontend invocation and diagnostics. The option processor can return
an exit status directly. The shell uses the same IO error path as main.
No separately compiled Lean entry module is needed.

The [Mathlib driver](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/mathlib.py) assembles a temporary source
tree from the checkout and its Lake packages. The bootstrap queue
retains external Lean imports and builds the selected source closure
in two separate trees. The driver scopes compiler options by library
and exposes the widget sources that `include_str` reads. Header comparison
checks all flags independently of the compiler builds. Selecting
`Mathlib.Basic.Complex.Basic` also compiles the MathlibComplex client
against each tree and compares the generated proofs, including a
`ring` proof about the real coordinates of a complex product.

If a Mathlib branch fails, the queue still compares declarations and
IR for every successful module. With `--audit-partial`, the driver also
checks that every local dependency succeeded. It imports the maximal
successful roots together in stock Lean on each tree, compares the
output and replays the LeanOx tree without a cache. Failed or blocked
jobs contribute no roots, even if older artifacts remain on disk.
The original build still exits with failure.

For third-party builds the stage manifest records the installed library
names, compiler options by library and hashes of shared resource files.
The Mathlib driver supplies both widget directories. An explicit
`--extend` requires the same inputs and checks each copied source and
compiler product before use. Only imports from declared installed
libraries can lie outside the recorded subset. Full toolchain stages
still require every requested module to succeed.

[bootstrap-shell](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/bootstrap_shell.py) reuses a verified Lean
compiler tree. The direct compiler entry compiles Run.lean. This shell
compiles Run.lean into a fresh directory. The second shell compiles
LeanRoot.lean. All three LeanOx processes run with PATH pointing to
the null device. Each compiler reads imports from its own stage.
Both shells pass declaration and IR comparisons before use. Stock
clients import both products and LeanOx checks each generated root
with caching off. The shell is a module
with a separate Run.ir, so its outputs stay outside the compiler tree.
This keeps the compiler's exact IR membership check intact.

`--compiler-stage` selects the compiler separately from the module
search path. The driver verifies the exact Lean import closure against
the saved comparison before linking and rejects extra IR companions.
Every module is a new job. Only the compiler reads IR from the previous
stage. Both output trees use their own freshly produced imports. The
stock frontend provides the reference build in each stage.

The direct compiler entry reads its complete import path from `LEAN_PATH`.
The bootstrap sets only the fresh output directory. Partial builds and
standalone fixtures explicitly add the pinned installed library.
The compiler's own `-I` roots provide executable IR independently. An
empty import tree must therefore reject even `import Init`, as tested
in [front_end.py](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/front_end.py).

`bootstrap-lake` adds `Lake` and `LakeMain`. The source path resolver
accounts for the pinned distribution's separate `src/lean/lake` tree
when planning, copying and fingerprinting. Output paths still follow
module names. [The client](test/data/front/LakeProjects.use.lean)
loads a TOML library target, rejects a duplicate key and exercises
the CLI version command.

[The CLI comparison](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/lake_cli.py) runs the upstream LakeMain
entry on the evaluator after comparing its library, with a fresh
workspace at the same absolute path as the stock run. This preserves
the paths in setup-file JSON and prevents reuse of prior build results.
The evaluator loads Lake from the selected tree. Both Lake processes
launch the pinned native Lean compiler for package jobs. The two
providers agree on a public interface but differ in its implementation,
so an ordinary import succeeds and an all import fails. Identical and
conflicting legacy modules exercise both outcomes too.

[The cache comparison](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/lake_cache.py) gives each driver a fresh
local cache at the same path. Only the dependency opts in. After two
edits, the other driver restores its first version from the cache while
the importing module proves the expected value by reflexivity. Check
the build log to exclude recompilation of the dependency and compare
cache files byte for byte. The same test checks package URL maps with
quoted names, Unicode values and invalid JSON or value types.

A second project uses a Lean configuration. Swap which process
writes the configuration and which reads it. Check the package
in setup-file JSON and the inode and modification time of the
compiled lakefile before and after a source change. This exercises
configuration elaboration in the interpreter and cache compatibility
in both directions.

[ImportBench](tools/ImportBench.lean) measures the imports of a stock
Lake configuration. A separate process times each registered extension
callback and then runs Lean's scoped import loop on the finalized
environment's imported entries. Its control descriptor retains the
scoped namespace map, passes entries through unchanged and counts
global entries. The control state is discarded. This avoids calling
extension-specific initializers or insertions twice.

`bootstrap-toolchain` compares the planned graph with the installed
`.olean` inventory before starting compilation. The header parser
keeps the ordered imports and Lean's `isModule` flag together.
The flag determines the required stage products. A source using
`module` requires all companions. A legacy source embeds its data
in one `.olean`, and stale companions fail stage validation.
[The replay client](test/data/front/Toolchain.use.lean) loads the
generated LeanChecker and uses its kernel replay on LeanRoot.

**Comparing generated modules.** slean's `xtask core-modules` inspired
[compare_modules](tools/compare_modules.ml). The two source builds use
the same toolchain and sources. Once both finish, the driver supplies
their sorted list of module names. With `--imports` each line also
contains the expected direct dependency names separated by tabs.
The comparator checks them against the reference module before
comparing both compiled headers, including the flags. This catches a
schedule that missed an edge even if an installed module happened to
satisfy both compilers. Each domain compares one pair at
a time, using private decoders. The coordinator reports discrepancies
in module order. [Olean_compare](lib/olean_compare.ml) checks the public
and full views, including imports, declaration names in order, safety,
universe parameters, binder metadata retained by the decoder, types,
bodies, proofs and recursor rules. It shows sample names found on only
one side or the first position that changed. The count includes the
full view once per module. The check compares decoded terms, so
alpha-renaming and erased expression metadata can agree. Extensions
and IR are outside this comparison. Stock clients and independent
kernel checks still run.

The optional [slean comparison](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/slean_kernel.py) uses source
fixtures from a local checkout. Lean 4.36.0 supplies the expected
messages. A negative case must fail compilation on both frontends
with the expected diagnostic. One fixture exercises parser recovery
followed by kernel lookups of the anonymous constant. The comparison
checks the entire message stream, including source positions.

Module initialization runs as a compiled program's does before `main`
(`Ir_eval.initialize`): for the module of the called function, its
imports first, then each `builtin_init` and `init` entry of the module in
declaration order, read from the `.olean` and the `.ir` (the attributes
preserve declaration order). An entry with an initializer function gives
its declaration the function's result; an entry without one is an
`IO Unit` action. The program publishes each result under a lock, so
an `IO.Ref` made by an initializer is one object everywhere. Later
imports and plugin loads use the same traversal.

When Lean asks whether a module initializer is linked, the demangled
symbol must match the entire module name and its optional package from
`modPkgExt`. A suffix match would let the linked `Init` claim a module
such as `Local.Init` and suppress its interpreted initializers. Explicit
plugin bindings already identify the module directly.

The recursive mutex
from [Ir_sync](lib/ir_sync.ml) lets the initializing task load another
module while other tasks wait, even on the same domain. Each module
is marked started before entering its imports, as in generated Lean C.
An error during startup stops the runner. During loading the original
`IO.Error` goes back to the Lean caller. Lean's `Lean.Environment` imports 804 modules with 106
initialized values, initialized in 14 ms.

[Ir_loop](lib/ir_loop.ml) runs Lean's event loop on one domain.
It waits in `select` on watched descriptors and a nonblocking wake pipe.
For high descriptors that `select` rejects, the [poll binding](lib/ir_poll_stubs.c)
waits on the same watches. The number of watches determines the storage
required. EOF and errors wake the caller to perform the actual operation.

[Ir_alarms](lib/ir_alarms.ml) gives each scheduling domain an indexed
min-heap. A key remembers its heap and slot. Reset replaces it and
repairs just one path, even when another domain issues the reset.
Detached keys have no slot. Deadlines are exact nanoseconds and a
shared sequence number breaks ties. The one-day cap applies only to the
OS wait. A domain publishes its heap when it becomes nonempty and
removes it when it empties. The loop reads this immutable list, locks
one heap at a time and merges due alarms before dispatching callbacks
outside all queue locks. Inserting an earlier local minimum wakes the
poller, including when a new heap appears after its snapshot.
The poller sets an atomic sleep flag before taking its snapshots.
Only the first producer to clear that flag writes a wake byte. Both
ends of the pipe are nonblocking, so the [wake operations](lib/ir_signal_stubs.c)
can run without releasing the runtime lock. If
timers are already due and no descriptors are watched, dispatch
starts immediately.

`Loop.alive` observes a [single activity count](lib/ir_socket_stubs.c)
shared with the socket finalizer. An armed timer, signal subscription,
listening socket or outstanding request counts once across retries,
resets and dispatch. The count drops before publishing a completed
one-shot result. Idle repeating timers and canceled signal subscriptions
continue to count while live. Internal pipes and idle resolver workers
never count. [The stock probe](test/data/ir/Probe/Loop.lean) runs alone
because other clients in the same process would change its answers.

[Ir_poll](lib/ir_poll.ml) implements the two Unix options of
`Std.Internal.UV.Loop.configure`. They accumulate across calls.
Enabling an option wakes the event domain so it can apply the change
at the next wait. The default path calls `select` directly. With idle
accounting enabled, the event domain adds the monotonic elapsed time
of each wait to its nanosecond counter. With profiling signals blocked,
it restores its previous signal mask before dispatching callbacks,
including after an interrupted wait. Other domains keep their masks.

[Ir_signal](lib/ir_signal.ml) shares one Unix handler per signal number.
The [handler](lib/ir_signal_stubs.c) sets a lock-free pending bit and
writes a byte to a nonblocking pipe. The first subscription creates
that pipe. A full pipe already promises a wakeup. Only the loop and
registering callers dispatch pending arrivals, under the registry lock.
A new subscriber joins after dispatch to existing listeners. The last
departure restores the saved disposition if LeanOx still owns it.
Hosts must serialize changes to the same signal disposition. LeanOx
rejects existing custom handlers and reserves synchronous fault signals
and SIGPIPE.

Concurrent calls to `next` share one pending promise. The task cell
reports which publisher won. If the caller already resolved a repeating
listener's promise, the arrival stays buffered for the next wait.
Cancellation releases the promise and leaves the handle listening.
The registry owns the state separately from the caller's handle. Its
finalizer sets a flag and wakes the loop without taking the registry
lock. A canceled subscription can then leave the registry. The
[ownership test](test/signal_test.ml) covers collection, handler
restoration and concurrent callers. The [stock probe](test/data/ir/Probe/Signals.lean)
exercises one-shot and repeating delivery.

[Ir_timer](lib/ir_timer.ml) gives each timer its own lock. Its armed
state pairs the current alarm key with a promise. Only a callback with
the current key can fire. Reset, cancellation and stop invalidate the
previous key even after the loop has detached that callback. The timer
publishes the result before another caller can request the next tick.
Promise observers enqueue work or wake waiters. Lean code runs off the
loop domain.

An idle repeating timer remembers its next deadline. The loop holds no
reference to it. On the next request, one remainder operation skips
missed periods. A zero-period repeating timer starts immediately and
then ticks at one millisecond. The [clock test](test/timer_test.ml)
instantiates the same functor with a manually advanced clock, so stale
callbacks and missed periods can be tested deterministically. The
[Lean probe](test/data/ir/Probe/Timers.lean) compares actual behavior
with stock Lean, including a short timer among very distant deadlines.

[TCP](lib/ir_async.ml) and [UDP](lib/ir_udp.ml) use the same
[descriptor owner](lib/ir_socket.ml). Queued operations retain it until
their last syscall. Collection closes the descriptor and retires any
listener. This can happen later than Lean's reference-counted release.
[Ir_socket_io](lib/ir_socket_io.ml) provides the common request lifecycle,
address conversions and one pending read slot per socket.
A second concurrent read raises EALREADY. The callback keeps the socket
alive through select and carries a ticket identifying the request. Under
the socket lock it checks the ticket before consuming data. Cancellation
clears the slot and removes the watch. Even a callback already detached
from the queue cannot consume the next request's data or keep the old
promise alive. The [TCP probe](test/data/ir/Probe/TcpCancel.lean) checks
overlap, repeated cancellation and reuse.

UDP shares TCP's address conversion and byte-array concatenation.
[Nonblocking native operations](lib/ir_udp_stubs.c) send a complete
datagram in one call and inspect MSG_TRUNC on receive. Oversized packets
yield a resource error and leave the next packet available.
[The probe](test/data/ir/Probe/Datagrams.lean) uses local IPv4 and IPv6.

[Ir_blocking](lib/ir_blocking.ml) gives blocking DNS and random-byte
requests a FIFO separate from the event loop and the Lean task pool.
Up to four domains start on demand. They take work under the queue
lock and release it before entering libc or settling a promise.
The [resolver binding](lib/ir_dns_stubs.c) retains address order,
protocol duplicates and the EAI codes lost by OCaml's Unix.getaddrinfo.
An empty hostname or oversized random request fails before a promise
is returned. Lookup errors arrive through the promise as Except.error.
TCP and DNS share IP address conversion. The [probe](test/data/ir/Probe/Blocking.lean)
submits twelve lookups before waiting and compares the resulting
addresses and errors with stock Lean.

A pending socket operation, blocking request or armed timer owns its
promise until completion or cancellation. While that owner exists the
promise cannot be dropped. A drop is observable only if Lean also
requested the result task. The promise tracks both events atomically.
Whichever happens second, cancellation or observation, registers the
pending promise with the weak monitor. An ordinary Lean promise starts
in the released state. A caller retaining the promise can still resolve
it. A caller retaining only its result task eventually observes `none`
when the last reference disappears.

[Ir_dropped](lib/ir_dropped.ml) pairs weak references with result cells.
It requests collection only when a waiter exists, the task pool is idle
and the table has entries. A minor collection and sweep usually find
young drops. If none were found and work is still stuck, the collector
domain runs a full collection, spacing these to target a tenth of elapsed
time. This relies on frames clearing dead variables at `dec`, above.
The table is global, so an unrelated watched promise can still trigger
collection during an I/O wait.

[Ir_task](lib/ir_task.ml) runs Lean tasks on OxCaml domains. A pool job,
a promise resolution or a continuation from `map` or `bind` fills a
[task cell](lib/ir_task_cell.mli) once. The cell holds one atomic value.
While waiting or running it contains registered callbacks. Once finished
it contains the result. The first successful publication takes the
callback list and runs it in registration order. A registration racing
with publication either joins that list or reads the finished result.
The same state answers `IO.getTaskState`.

A worker suspends a waiting fiber with an effect and takes other work.
The fiber resumes on its original domain, whose machine it uses. This
lets a tree of tasks wait for their children on a fixed pool. Outside
the pool a wait blocks. Every priority shares the pool.

[Ir_sync](lib/ir_sync.ml) implements mutexes and condition variables
using a [monitor](lib/ir_monitor.ml) over the same cells. A guard
protects the lock state and FIFO of waiters. An exclusive unlock
selects one waiter to retry. Further releases can share that wakeup
until the selected caller retests the lock under the guard. If the
caller fails while waiting, its peers all retry. A recursive owner is
the running task or, outside the pool, its domain. Only the outermost
unlock wakes a waiter.

The last shared reader wakes one writer. A writer wakes the full queue
since several readers can proceed together. Each `notifyOne` selects
one waiter, even when an earlier notification is still in flight.
Registering a condition wait before unlocking lets the cell remember
a notification that arrives before suspension. The [monitor test](test/monitor_test.ml)
controls these interleavings explicitly.

[Ir_task_pool](lib/ir_task_pool.ml) has a shared queue for new jobs
and a queue per worker for suspended computations. A fresh job starts
under a deep effect handler. A continuation already carries its handler,
so the worker resumes it directly from the worker loop. The task and
kernel budget travel with the continuation.

Each sleeper has its own condition and a slot in a dense array. Under
one mutex the pool removes either the last sleeper for fresh work or
the specific owner for a resumption. In the latter case the last
sleeper fills the vacated slot. If a continuation arrives while its
worker is waking for fresh work, the worker passes that wakeup to
another sleeper before resuming. No handler runs under the mutex.
One counter covers both queued and running jobs so the promise
collector cannot observe a gap as a worker takes a job.

[Ir_task_call](lib/ir_task_call.mli) gives each top-level IR call
one condition variable for its blocking caller. A cell captures the
call that created it. This includes both stages of a bind, even if
another domain later resolves the dependency. The caller wakes on
completion or on the first OxCaml exception in its workers. A worker
can raise before resolving a promise that the caller is waiting on.
The filler stops counting the waiter before waking it. If an exception
wins the race, the caller stops counting itself. Only one of them can
decrement the count. Other calls in the batch keep their own results.
Lean IO errors remain values, and dropping an ordinary promise keeps
Lean's `result?` and `result!` behavior.

For an extern without an OxCaml definition, the
evaluator looks for a Lean definition exported under the same C symbol with
`@[export]`, read from `Lean.exportAttr` in the module's `.olean`, and runs
its IR instead. Of the installed library's 1,029 externs, 873 have a
native definition or belong to a covered family, 66 run as exported
Lean code and 90 remain open. The default frontend scan finds only
`Lean.Dynlib.Symbol.runAsInit` unresolved without explicit plugin bindings.

[Ir_dynlib](lib/ir_dynlib.ml) owns the Unix loader handles. Each symbol
retains its library. The [binding](lib/ir_dynlib_stubs.c) requests lazy,
global loading and checks the loader error after lookup because a valid
symbol can have address zero. Collection closes temporary handles.
`Runtime.markPersistent` and `Runtime.forget` retain a process root, so a
library reachable through a larger object stays loaded too. Rooting costs
one list entry per call and retains the graph for the runner's lifetime.

The optional `--plugin-ir LIB SYMBOL MODULE` table belongs to the linked
program. A binding pairs a canonical library path and exact symbol with
a trusted module from the same build. Lookup still goes through the Unix
loader. The symbol must belong to that handle. The evaluator calls the
module's compiled IR initializer and shares its results with the host.
The [oracle](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/ir_plugin.py) checks the order of nested loads, a
shared registry, repeated calls after failure and concurrent requests.
The broken plugin records a second event if initialization ever
continues past the error. Neither execution may record it.
LeanOx cannot call a native-only initializer or import a native heap
object. No mapping is inferred from a symbol's spelling.

[Ir_ffi](lib/ir_ffi.ml) serves four private `Lean.Compiler.FFI` calls.
At build time [Flags.lean](lib/ffi/Flags.lean) imports the pinned module
with private declarations visible and captures the exact bytes for C,
internal C, internal linker, static and shared linker flags. The generated
module holds immutable strings shared across domains. The public Lean
functions split and relocate those flags. A missing or different Lean
version leaves the four externs unresolved. The same build probe records
`System.Platform.target` for the version header and platform queries.
Without a matching toolchain the runner uses the host triple.

[Ir_cadical](lib/cadical/ir_cadical.ml) translates Lean's signed words
and solver operations. Each [solver](lib/cadical/solver.ml) owns a
[native handle](lib/cadical/stubs.cpp) and a lock. A search takes
exclusive ownership, releases the lock and runs outside the OCaml
runtime. A second domain can observe the searching state and set an
atomic cancellation flag. The solver polls it without entering OCaml.
The handle stays rooted until the search returns. Independent solvers
share no lock.

The binding uses CaDiCaL 2.1.2 from the Lean toolchain. Without it,
47 externs remain open, ten reachable from the front end. With
`bv_decide +uf`, Lean uses incremental SAT for refinement and separately
invokes the command-line solver for an LRAT certificate. Lean's tactic
checks that certificate. Kernel replay never invokes the IR runtime.

[Ir_expr_compare](lib/ir_expr_compare.ml) owns the cached data,
equality and orders of names, levels and expressions in the IR.
Identity, unequal hashes, different constructors and leaf comparisons
need no visited table. A recursive comparison remembers only proven
equal pairs below its root. This table belongs to one comparison, so
alpha equivalence cannot supply a result to structural equality.
Applications walk the function spine in tail position.

[Ir_expr](lib/ir_expr.ml) implements instantiation, abstraction,
lifting and lowering of bound variables, search, replacement and the
kernel's printer (`Expr.dbgToString`). [Ir_mvars](lib/ir_mvars.ml) is
`instantiateMVars`: a pass that replaces assigned metavariables and
writes normalized assignments back, then, only when needed, a pass that
resolves delayed assignments by substituting free variables.
Reads and writes of the context use Lean's exported operations.
The persistent assignment map uses the derived hash of `MVarId`.
Only private tables keyed by names can use the name hash directly.
The [assignment probe](test/data/ir/Probe/Assignments.lean) mixes
all three insertion paths and reads each result back.
Replacement and both assignment passes share `map_children`, which
visits children in order and passes the binder depth explicitly. Only
the body of a lambda, forall or let increments it. Physical identity of
all children preserves the parent. The assignment passes share a
separate application walk that handles the arguments outside in.
The traversal cache has one table per substitution scope; an entry records the outermost
scope its result depends on, and moves down when a deeper scope ends. New
expressions come from Lean's own exported constructors (`Lean.mkAppEx`
and the rest), so the hash and cached data word of an expression have one
definition, in Lean. Traversals remember subterms by identity for the
length of one call, as the C++ does by pointer, and keep a node whose
children come back physically unchanged, so sharing survives.

Pointer identity. Lean's `ptrEq`, `PtrSet` and its expression caches
compare `ptrAddrUnsafe` results, so equal addresses must mean the same
object. OCaml's collector moves objects, so constructor objects (their
last raw word, claimed by a C compare-and-set), closures, arrays and
references carry an atomic identity word, zero until
first asked and then claimed by compare-and-set (`Ir_value.address`).
Strings and other leaves get addresses from a weak table keyed by
content; an address there may change once the copy it was given for is
collected, which costs a cache miss, never a wrong answer.

```sh
dune build --profile release tools/ir_run.exe
_build/default/tools/ir_run.exe -I "$(lean --print-libdir)" Nat.toSuperscriptString 1234
```

`ir_run` links the given directories and runs one function, or with
`--calls FILE` one call per line on separate domains. Arguments are natural
numbers or strings with a leading quote. [The oracle test](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/ir_eval.py)
builds [Probe.lean](test/data/ir/Probe.lean) with Lake and compares the
output of each batch byte for byte with stock Lean on one and eight domains. The probe
covers loops and ranges, lists, array insertion and sorting, Unicode strings,
machine words and hashing, `Std.HashMap` and `Std.TreeMap`, JSON printing
and parsing, `Except` and `Option`, names, derived `Repr`, `BEq`, `Hashable`
and `Ord` instances, references in `IO`, thunks and closures.
The [bitvector probe](test/data/ir/Probe/Bitvectors.lean) compares
hashes and the results of Std's memoizing evaluator on the same
expression trees. A 70-bit assignment for a 65-bit variable tests
truncation. The 130-bit expressions include shared operands, shifts
beyond the width and zero divisors. Logical evaluation includes
all four gates and both branches of a conditional.
The [channel probe](test/data/ir/Probe/Channels.lean) creates the
waiters before closing each channel. An empty channel wakes pending
receivers with `none`. A full buffer rejects the pending send and
retains its earlier values. A zero-capacity channel can still deliver
the pending value. The cancellation test checks a waiting descendant,
its sibling branch, the surviving reasons and live token counts.
The [lock probe](test/data/ir/Probe/Locks.lean) checks recursive and
shared locks, condition signaling and 96 tasks updating one counter.

In single runs on the Apple Silicon machine, linking the whole library took
about 1.1s. Three larger calls took 0.5s, 1.6s and 5.0s in the evaluator
against 0.7s, 1.0s and 2.8s for `lean`, whose times include startup and
which runs library code natively. These are not benchmarks. Before
resolving calls once and running tail calls in constant stack, the first
call took 15.9s.

### Compiled code in native #eval

Native `#eval` first reduces the term in the kernel. If that sticks or
exhausts its budget and the file has compiled imports, it evaluates again
with [Ir_bridge](lib/ir_bridge.ml) installed as a hook in the renderer's
own checker. The build links the IR companions of the compiled imports
once, on demand, and evaluations on other domains share the program.

When reduction reaches a definition or opaque constant applied to all the
arguments its IR takes, the bridge converts the arguments to runtime values,
runs the function in an IR machine and converts the result back to a term.
The conversion follows Lean's object layout. Types and proofs are erased. A
structure with one relevant field is that field. A constructor without
relevant fields is its index. `Nat`, `Int`, `String` and `Array` have their
own forms. A function, such as the method of an instance, becomes a closure
that reduces in the kernel when compiled code calls it. Scalar fields are
packed as Lean packs them: `usize` fields first, then the others by
decreasing size, each group in declaration order, with an enumeration
stored in the smallest machine word that holds its constructors. A type
with computed fields, such as `Name` with its hash, is built by calling its
compiled `_override` constructors. A proof in a result becomes a fresh
local of the proposition. Floats have no kernel form. If any argument or the result
cannot be converted, the call is left to the kernel and the reason is added
to the stuck diagnostic. An opaque constant whose result has no kernel form,
such as a `Format`, returns a handle: a fresh local of the result type that
a later compiled call turns back into the value. Machine steps are charged
to the evaluation budget.

A result of type `Std.Format` is printed by the compiled `Format.pretty` at
width 120. When the renderer cannot display a value, the command is
elaborated again as `repr e` and then as `toString e`, as in Lean.

Declaration and proof checking build their checkers without the hook, so a
theorem cannot observe compiled code. [The oracle test](https://github.com/querygraph/leanox/blob/6de387af751627d7b5bbb090538c1de8c95c011d/test/eval_command.py)
checks that `rfl` cannot prove a call to a partial function, compares
partial functions from a Lake-built module with standard Lean, and compares
thirteen evaluations over `import Lean` that need compiled code: a comparison
whose loop sits behind a classical decision, derived instances that exist
only as IR, an instance passed as a closure, `Repr`, `ToJson` and `Format`
output, fill layout, names and machine words. The unchanged slean fixture `elab/derived_from_ir.lean`
prints the same 30 lines as Lean 4.36.0.

Instance resolution now treats a constant that is itself a type and is
written with `def`, such as `Lean.SubExpr.Pos`, as distinct from its body.
Before this, `Repr Nat` could resolve to the instance for `Pos`. The
environment does not yet record the `reducible` attribute of imported
definitions, so other non-reducible synonyms are still seen through.
