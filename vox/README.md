# Using Vox

Run **`vox`** from the repository root. With Python 3.10 or newer,
you can read the contracts directly from a checkout. If you plan
to build, activate the switch first with
`eval "$(opam env --switch=5.4.0+ox --set-switch)"`.

```sh
export PATH="$PWD/aurox:$PATH"
vox --version
vox explain count
```

The export applies to this shell. `command -v vox` shows which
launcher is on your path. Run `vox --version` from your working
directory to see the version it selects. The source and Dune
launchers use the enclosing checkout's driver. The VSIX and
[its CLI](../GUIDE.md#start-with-the-command-line) use their
own driver even inside an older checkout. The OCaml
library is the `aurox` package. You can [run the example](../aurox/README.md)
without a prover.

## Tools

For [VS Code](../editors/vscode/README.md), install the release VSIX,
the OxCaml 5.4.0+ox switch with its native assembler and a local
Docker engine. The [CLI installer](../GUIDE.md#start-with-the-command-line)
uses the same bundled Python and AnTT. For a source checkout, point
`VOX_ANTT_IMAGE` at the [downloaded checker image](../tools/portable/README.md).
The first proof loads that image locally.

For the complete repository, install Python 3.10 or newer, Git, opam, OxCaml
5.4.0+ox, Dune, ocamlfind, yojson and zarith. For a separate AnTT
installation, use the sources
at [3237c149](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56)
and the two Linux x86-64 executables built from that revision.
The full Vox project also uses the [pinned Lean release](../lean-toolchain).
The standalone Aurox project needs only AnTT for proofs.

Set the paths to the tools you already have. AnTT runs on Linux
or in an existing container. On a Linux host, omit the container
line below.

```sh
export RATTLE="$HOME/src/rattle"
export ANTT=/path/on/linux/to/antt
export ANTT_CORE=/path/on/linux/to/antt-core
# Only for Docker, use the name of the running container.
export ANTT_CONTAINER=my-linux-container
vox doctor
vox check -j 8
vox verify
```

The [setup notes](../VERIFIED_OXCAML.md#v1--check-one-implementation-twice)
cover missing binaries. Vox never starts a compiler bootstrap. It
archives the standard library from the pinned Git revision, sends it
and generated sources to the Linux host and uses a fresh proof cache.
You can also keep the same environment keys and string values in
`_build/verified_oxcaml/tools.json` for a checkout. Explicit environment
variables take precedence. Use the environment for Dune's sandbox.

## Installation

To use the command and link the library from other projects,
install both into the switch. If another program already uses the
name `vox`, check `type -a vox` before installing.

```sh
make vox-install
ocamlfind query aurox
vox explain count
```

In a new shell, activating the switch puts the installed command
on your path. Set `SWITCH` and
`VOX_PREFIX` to choose a different switch and destination, for example
`make vox-install VOX_PREFIX="$PWD/_build/local"`.

### Standalone package

`make vox-package` writes a standalone Dune source package under
`_build/verified_oxcaml/distribution/aurox`. It materializes the shared
scheduler and bundles the proof driver, reviewed sources and templates
into the executable Python archive `vox`. Copy the package sources,
including that executable and `vox.json`, to another directory. From
the copy, use the bundled command in a subshell.

```sh
(
  export PATH="$PWD:$PATH"
  vox check -j 8
  vox verify
)
```

At the Vox repository root the same commands check the full project.
The standalone driver checks the client's
files against the included library contract. It currently recognizes
this scheduling signature, both implementations, the histogram functor,
eager selection, immutable publication and batches of first matches.
With an ordinary program, pass the file to `vox check FILE.ml`.
This runs only the module check with AnTT. It lists each
function and any direct claims. A named companion proof points
to the source line. `--json` includes its exact checked statement
under `evidence.statements`. A successful check can reuse local
evidence under `_build/vox`. The `vox build` command
uses the same store. A file without any obligations needs
a property or a law before it can pass. Use `vox prove FILE.ml` to request
a fresh proof in a new directory.
The name and implementation of the new function belong to its author.

## Commands

| Command | Result |
| --- | --- |
| `vox doctor --editor` | Compile a native object and try both AnTT kernels with the file checker |
| `vox doctor` | Check the tools and pinned revisions for this project |
| `vox explain` | List public bindings and what they guarantee |
| `vox explain count` | Show the histogram contract, allowed effects and proof names |
| `vox explain histogram_ok` | Show the exact reviewed kernel type |
| `vox explain select` | Read the preconditions for stopping a list traversal early |
| `vox diagnose aurox/first.ml --example first-miss` | Spend a place on a miss and find a lost hit |
| `vox explain First.batch` | Check the revision, worker modes and request order |
| `vox explain search_hidden` | Inspect the effect of inserting suppressed rows |
| `vox explain selection_result` | Compare the list, direct slots and bounded ranges with the sequential result |
| `vox explain range_hidden` | Check which changes to the TypeSec input preserve the visible prefix |
| `vox model FILE.ml --goal f` | Print a template for the generated obligation on exported function `f` |
| `vox diagnose --module FILE.ml` | Typecheck a file or stdin and look for machine counterexamples |
| `vox diagnose lib/parallel.ml` | Retype a source file and report the first failed obligation |
| `vox lsp` | Serve editor diagnostics on standard input and output |
| `vox model shapes.ml` | Inspect generated AnTT for a native module, without proving anything |
| `vox check shapes.ml` | See which claims belong to each function |
| `vox check catalog.ml --using shelf.ml` | Check a caller and its library, each in its own proof |
| `vox prove shapes.ml --out checked` | Check marked properties and any laws in shapes.antt |
| `vox build circuit.ml --using polarity.ml` | Print a checked object directory, validating a previous local build when possible |
| `vox model FILE.ml --goal f --split` | Draft one open clause per case of a data goal. Check the completed companion with `vox prove` |
| `vox check . --summary` | Count target functions, generated claims, hand proofs and laws. Also accepts a file |
| `vox check .` | Show the claims of every module, with the rules each one relies on |
| `vox build .` | Check the modules in vox.project.json and return one native directory |
| `vox verify --project .` | Check the last selected project and all its link objects offline |
| `vox verify --module shapes.ml checked` | Validate this saved module result against local sources offline |
| `vox prove "$project" --out "$report"` | Prove an exhaustive decision against your own rule and law |
| `vox prove "$project" --recall --out "$report"` | Check the TypeSec policy and search client with an additional law |
| `vox check -j 8` | Build, test and replay from scratch, then publish evidence |
| `vox verify` | Compare the latest evidence with the checkout, offline |
| `vox verify ID` | Verify a particular evidence directory against current inputs |
| `dune build @vox` | Check the full project in a Dune sandbox |
| `dune build @aurox` | Check the standalone Aurox library in a Dune sandbox |

Add `--json` to a command other than `lsp` for structured output. Progress goes to
stderr. Use `--timeout SECONDS` on `check` to limit a run. Optional
`VOX_JOBS` sets the budget of the Dune aliases. The ordinary build
does not invoke proofs. Dune may reuse an unchanged alias. Run
`vox check` for a clean, durable result.

[Prepare the versioned editor payloads](../GUIDE.md#reproduce-a-release)
and set `VOX_BUNDLE_DIR`. From the checkout,
`make vox-release JOBS=8` runs the Guide examples,
compares fresh checks at one and eight jobs, and replays the standalone
package extracted in an empty directory. It needs at least two available
domains. Read `_build/verified_oxcaml/releases/latest.json` for the
directory, archive digest, worker counts and three evidence identifiers.
If you have downloaded all seven files from the
matching release, add `VOX_COMPARE_RELEASE=/path/to/downloads` to
the make command. The release check hashes those files against its
fresh build before publishing a local receipt. It never runs the
downloaded command.

The release directory includes the VSIX, a separate copy of its
Docker image, the corresponding Debian sources and two Vox archives.
`aurox-VERSION.tar.gz`
builds the library and command on their own. The companion
`vox-VERSION-proofs.tar.gz` holds the exact logical inputs. In each
project directory, `program.json` describes the extracted program.
Open `vox/applications/Lib.antt`, `vox/lean/Vox.lean` and
`aurox/library/Lib.antt` to see the statements and proofs. Each
adjacent `claims.json` lists the checked statements and their axioms.
The `reject` subdirectories contain programs that must fail.
For a fresh verdict, run the checks on the corresponding source tree.

## Supported programs

For [your own module](../examples/programs/), use an ordinary
`.ml` file. See [the Guide](../GUIDE.md#a-module-of-your-own)
for automatic properties and handwritten AnTT. If a same-stem
`.mli` exists, the native compiler builds it first. A `val`
can request a Boolean proof with `[@@vox.check]` or require an
authored theorem named `law_f` for `f` with `[@@vox.law]`.
The total case budget (`--cases N`) defaults to 4,096.
For a standalone property over [algebraic data](../examples/data/),
Vox tries each outer constructor, splitting finite fields when
the program matches on their tags. Other fields stay arbitrary.
[Alternatives and aliases](../examples/parcel/) bind variables
by compiler identity. Keep one group of alternatives within a
pattern. Nest separate matches for independent choices.

[Pure match guards](../examples/shift/) may refer to the
bindings of the pattern. A false guard skips the entire arm.
Provide an exhaustive match ignoring guarded arms. Check every
reached guard's own preconditions before its Boolean result.
Expose a strict decrease outside a guard in recursive code.

[Machine options](../examples/meter/) support ordered `None`
and `Some` cases with optional guards. The payload must be a
variable or a wildcard. A final unguarded `_` may cover the
remaining cases. An addition in a reached guard needs its own
proof, even if the guard is false.
In an [immutable record](../examples/records/) it also splits
direct Boolean and enumeration fields. A change to the order
of fields in a literal has no effect.
When a property reaches a recursive definition, Vox can also
try [structural induction on one argument](../examples/album/).
For instance, a list of options needs three cases. The two
nonempty cases use the theorem on the tail. If the proof
needs a different argument, use `vox model FILE.ml --goal f`. That command also works with `--cases 0`.
A `proof_f` in the companion replaces the automatic cases for
that function. The generated goal still comes from OxCaml.

On trusted code, `vox diagnose FILE.ml --run` can search for a
failing call. It tries up to 64 calls per data property with up
to three layers of constructors with fields and Booleans for
free type parameters. A successful sample is inconclusive. This
search never runs during proof checking or editor requests.
Libraries of pure data use the [linked proof rules](../examples/circuit/).

Paths are relative to the invoking directory. In `--json`
output, a model includes `proof: false`. A successful module
check identifies the generated Code module, each theorem and
its target in `vox-module-1`. See [the trusted translation](../ARCHITECTURE.md#authored-oxcaml-modules).

[Use integers in data](../examples/sensors/) to carry a signed
value, compare it with another or choose a replacement.
[Read fields in checked arithmetic](../examples/bands/) when
an immutable record has fixed integer and Boolean fields.
The function may [construct or update a record](../examples/quotas/)
and return it directly or in a batch. A predicate on the
record bounds every integer field. A function can also
read these records [from an immutable array](../examples/inventory/).
It must justify the index and can use equality between
the fields at two provably equal positions. An offset
can include [multiplication by an integer literal](../examples/pixels/).
The proof checks the signed bounds and equality to the
mathematical product. Read the
[boundary](../ARCHITECTURE.md#integers-carried-by-data).

For `int option`, use fully applied `Option.is_some`,
`Option.is_none`, `Option.value` and `Option.get`. Either order
of the `~default` argument works. [Check both arguments](../examples/defaults/)
even on `Some`. Guard every reached extraction or put a presence
condition in the signature and check it at the call.

For integers, use `min`, `max`, `abs`, `succ`, `pred` and
their `Int` equivalents. [Check both ends of a signal](../examples/signal/).
Computing a minimum still evaluates both arguments. The
absolute value of `min_int` overflows.

With an ordinary `assert p; e` in a scalar function or worker,
Vox proves that computing the test is safe and that every
reached test succeeds. A terminal `assert false` must be
unreachable. See [brightness levels](../examples/levels/).

[Find the first match](../examples/latency/) with
`Iarray.find_index test xs` at the return of a function.
A present index satisfies the test and no earlier index
does. A missing result rules out every position. Use
`[@@vox.first p]` to require this for a separate condition
`p` on the same data and one more argument, the index.
The automatic proof checks all valid positions. A search
may stop before a later disagreement, so replay starts
at position zero before offering a counterexample.

[Return the matching element](../examples/offers/) with
`Iarray.find_opt test xs`. Use the same optional `first`
annotation and position argument. A hit now supplies
the element at that position. For optional elements a
hit on `None` gives `Some None`. The independent native
scan compares what the caller sees. With duplicate
prices two positions can yield the same result.

[Check a batch](../examples/frames/) with
`Iarray.for_all test xs` or `Iarray.exists test xs`.
Use `[@@vox.test p]` to state what the callback should
decide. The predicate takes the data arguments and an
index. For an empty input, `for_all` returns true and
`exists` returns false. The prover accounts for both
possible answers including any first stopping position.

[Guard the whole input](../examples/counters/) using an
earlier `Iarray.for_all` definition as `[@@vox.requires p]`.
For an array worker the validator takes the same data
arguments and checks the same array. If it succeeds,
the prover can rely on its test at each position.
A caller can validate once and reuse the unchanged
input. The result may need a new check.

[Discharge the guard](../examples/intake/) at a public
function. Write `if valid xs then Some (work xs) else None`.
Use the direct worker's universal precondition and the
same immutable arguments. The checked result covers
both paths. You can hide both helpers in the interface.

[Do the same for a parallel initializer](../examples/telemetry/).
Use fixed positive settings and check the result at every
position. The public claim covers rejection and publication
under every permitted schedule.

[Pass through an existing pool](../examples/photos/).
Write `if valid xs then Some (work pool xs) else None`.
Use the pool as the first parameter of both the public
caller and the worker. Keep it on the owning coordinator
inside `with_pool`, with only one batch active.

[Forward labelled arguments](../examples/tickets/).
Pass either or both of `~jobs` and `~grain` to a
guarded initializer. Vox follows the variable behind
each label. Rejection comes first. On acceptance,
the scheduler checks jobs before grain.

[Choose a function in an executable](../examples/radio/).
Put `[@@@vox.only limit]` at top level. Inspect the
selection in the report. Vox includes the helpers and
contract functions it needs. It still compiles the
whole file. Without a selection the default scope is
the full module.

[Check the predicates too](../examples/fares/).
Use `vox check DIR --review Unit.f` to read a contract, then
`--review Unit.f=SHA256` with the full reviewed digest to
require it. Repeat for more functions. The `reviews` in a JSON
report include the checked type, definition table, domain and
result. Locations and local variable names can change. An
application of a callback supplied at runtime has no captured
body to inspect. Review the terms again before accepting a new
digest. A digest change alone cannot establish which rule is stronger.

[Ask for a public result by name](../examples/postage/).
On `vox check`, repeat `--expect 'Unit.f requires pre ensures post'`
for each promised result. Omit the `requires pre` clause for an
unconditional rule. Choose `ensures`, `ensures_each`, `same_as`,
`first` or `test` followed by a name, or use `check` on its own.
Every use of the unit must have that public rule and a direct
proof. The result includes the matches in `expectations`. Review
the bodies of the predicates when changing a contract.

[Check an exported operation](../examples/cinema/).
A selected function can take its precondition and
postcondition from its `.mli`. A checked client must
use the verified exports. The report also lists any
public values outside the proof.

[Accumulate an integer](../examples/ledger/) with
`Iarray.fold_left step initial xs` at the return of a
function. To check a loop invariant, give the function
`[@@vox.invariant counted]`. Define `counted` earlier as a
Boolean function of the original arguments, the number of
visits so far and the current accumulator. It can be private.
Use `[@@vox.ensures within]` to state a result property
for the caller. The proof covers every prefix. A failure
to prove a step triggers a separate search on inputs up
to length two, starting with the actual seed.

[Keep a private counter](../examples/turnstile/) in a
fresh `int ref`. Visit an immutable array from zero to
its length minus one in a `for` loop. Each branch must
end with at most one update. Return the final read of
the same cell. `[@@vox.step moved]` checks a Boolean rule
on the original arguments followed by the index, old
value and new value at **every** step. Use the same
annotation for a left fold. Include it in the signature
of a public function.

[Fill a private array](../examples/exposure/) with
`Array.make (Iarray.length xs) 0` and a forward loop.
End each branch with a write to the current slot. Copy
the result with `Iarray.of_array`. Integer and Boolean
fillers may be literals or arguments. Use
`[@@vox.ensures_each correct]` for an answer at each
position. The client may also use a direct map on the
same input.

[Share a predicate](../examples/probes/) on a machine
function by leaving the element type open. Vox checks one
consistent type argument per variable, including every
occurrence on both sides of the arrow. The result at
the use must be Boolean. Look in `contracts` for the
specialized types. An interface must still declare the
full type of the predicate.

[Start with a direct loop](../examples/window/). Return
`Iarray.map f xs`, `Iarray.mapi f xs` or
`Iarray.init (Iarray.length xs) f` where `xs` is an immutable
array parameter. Pass a complete lambda or a named function.
The proof describes an array of that length and the value at
every position. The standard library's traversal is trusted.
A direct-only module needs no Aurox objects at link time.

[Use a direct reference](../examples/limiter/) with
`[@@vox.same_as direct]` on a standard `Iarray.init`, `map`
or `mapi`, a parallel initializer or a private fill.
[Compare a map with a private fill](../examples/negative/)
or [check a parallel range loop](../examples/edges/) against
an existing sequential loop. Each comparison stands on
its own. Native replay gives both the first different
answer and its range in a parallel fill. The
earlier function `direct` has the same data arguments,
precondition and result type. Each implementation uses
the same array parameter for its length. State any
additional result predicate on the direct function. Use
integers, Booleans or options of either as the result
elements. Native replay reports the first differing value.

Use `[@@vox.requires positive]` on a traversal to
require a condition on its data inputs. Prove the result at
each live position under this assumption. For example,
[number the rows of an image](../examples/rows/). Division of
a signed integer by a positive divisor truncates toward zero.
Vox needs a proof of positivity wherever division executes,
including an ignored result. A call from native code outside
the model has to meet its own preconditions.

Use `[@@vox.ensures_each correct]` to check a direct or parallel
result. The predicate takes all the data inputs, the element's
position and the returned element. Export it in the signature.
Omit any pool or scheduling labels from its inputs. A reachable
exception breaks this promise. See [the panel](../examples/panel/).

[Accept a job count and a grain](../examples/settings/) with
`let f ~jobs ~grain xs = ...`. An optional first pool parameter
can precede both labels. Pass each variable to the same label in
`Parallel.init`. The worker may use neither of these settings.
The theorem covers rejection of nonpositive values and agreement
at every positive pair. The two-constant form remains available.

To [use a data library in a parallel client](../examples/teams/),
give the library an explicit interface. Pass `--using library.ml`
on each command. Use qualified names such as `Badge.badge` and
`Badge.suspend_all` in the client. Each entry point in this
fragment directly maps one total unary operation. Its proof
can use an imported automatic property or an exact hand proof
owned by the library. Inspect `dependency` and `parallel.calls`
in the JSON result.

Map an earlier total data function directly over an immutable array
with `Aurox.Parallel.init`. Use `Iarray.length xs` and
`fun i -> f (Iarray.get xs i)`. Inspect the binding and both element
types in `parallel.calls.NAME.mapping`. The [pointwise result](../examples/duals/)
relates each output to that very input. Mark both functions with
`[@@vox.check]` to require that the output is true at each index.
A proof of the element property written in the companion can
discharge the batch property through a generated `lifted_NAME`.

A checked entry point can take an [explicit pool](../examples/pools/).
Pass its first parameter directly as `~pool` to `Aurox.Parallel.init`.
Use `with_pool` in the client and keep the handle on its owning
coordinator with one active batch. Inspect `parallel.calls` and
`parallel.assumptions` in the JSON result. The schedule proof
includes the worker return reports. A native diagnostic with
`--run` creates its own live pool.

You can [check functions on data and machine values in one file](../examples/timers/)
when their definitions are independent. Inspect `groups` with
`vox model FILE.ml --json`. Calls, references and contract
predicates keep functions together. Put both kinds of proofs
in the same companion. A cross-call between recursive data
and integer operations still needs a different representation.

Use `[@@vox.requires p]` to [check calls on data](../examples/inbox/).
The earlier predicate takes all the inputs and returns a Boolean.
Every reached direct call needs a proof, even when its result is
discarded. Vox combines this check with any result property, under
the caller's own precondition. See `callSites` in the JSON output.
A caller outside the verified module remains responsible for
the input condition. Pass a total wrapper to higher-order functions.

Use `[@@vox.ensures p]` to [specify the result](../examples/columns/)
of a total algebraic operation. Define `p` earlier in the module
with the same argument types followed by the result type and
return a Boolean. A public operation requires a public predicate.
Vox checks `p args (f args)` on admitted inputs, including an induction
step where applicable. `vox model FILE.ml --goal f` gives its exact
statement. Keep pure postconditions in one compilation unit.

For a [pure higher-order module](../examples/pipeline/),
supply one positional argument to each callback. Pass an earlier
unary function, a local function or an anonymous function with
a total body. A public callback argument requires a pure, total
and deterministic function. Check the `callbacks` in the JSON
record for the affected functions and argument positions. Those
conditions follow a reused build. The printed directory remains
the sole standard output of `vox build`. It prints the conditions
on standard error. Keep these programs in a single module.

For [machine operations](../examples/bounds/), `vox prove`
requires a safety proof even when the module contains no
annotations. Signed literals, addition, subtraction and
negation are supported. By default each intermediate result
must fit. `[@vox.wrap]` on one operation requests modular
arithmetic there. [Check a window and a parallel adjustment](../examples/arithmetic/).
`vox model FILE.ml --json` shows the program, supporting AnTT
definitions, target and wrapping sites. `vox-machine-1` records
the checked obligations. The case budget applies to the execution
paths of the proof and to the number of times one bound can
occur in a linear certificate.

[Name a contract](../examples/contracts/) on the same function
or its public `val`. Add `[@@vox.requires valid]` if a caller has
to establish `valid` on the function arguments. Add
`[@@vox.ensures selected]` to require `selected` on those same
arguments followed by the result. Both predicates must be earlier
unconditional functions returning `bool`. Export them for public
operations. Use `[@@vox.check]` with a precondition for a Boolean
property, or choose a result predicate instead of `[@@vox.check]`.
Place these conditions on scalar or optional results, including
helpers called by workers. A verified call has to meet the
condition even if its result is discarded. Native behavior is
unchanged for ordinary callers. See `contracts` in the JSON
results for the source locations and predicate identities.

[Optional values](../examples/optional/) can carry a signed integer,
Boolean or type parameter. Use `None`, `Some x` and an exhaustive
match with one branch for each constructor. The argument of
`Some` can be a variable or wildcard in a pattern. The same values
can appear in immutable arrays or as worker results. Every `Some`
construction evaluates its payload. Every read still needs both
index bounds. No special value of the payload means absence.

Use `vox model FILE.ml --goal f` to start a [handwritten
proof](../examples/bounds/#finish-an-open-goal-in-antt). Copy
the template into `FILE.antt` and fill the `?`. The two prefixes
serve different purposes. A top-level `proof_f : Code.Goal_f`
supplies a term for the generated obligation on `f`. A `law_f`
asks for an additional theorem of the author's choosing. For
machine arithmetic the goal describes all targets meeting its displayed
premises. For general sums and differences, the template
includes the exact target limits. An automatic proof can use
just the limit facts it needs.

To [share the writes](../examples/words/), allocate a private
array, bind the result of `Aurox.Scheduler.map` to `_` and
copy the completed array with `Iarray.of_array`. Supply a
positive literal or a labelled argument for each setting.
[The range call](../examples/heat/) checks grain before jobs.
A worker takes two parameters and
loops over `lo` through `hi - 1`. Each path writes once at
the loop index. The output can never be a source of reads.
The generated link order also includes `aurox__Scheduler.cmx`.

For [parallel workers](../examples/parallel/), the same file
can return an `Aurox.Parallel.init` over an input array's length.
The initializer checks jobs before grain. Each setting can
be a positive literal or its corresponding labelled input.
Mark a Boolean result array
with `[@@vox.check]` to require a true answer at each position and
exclude errors. The generated hand-proof template asks for just
the worker's obligation. A separate `law_f` can choose an
index-dependent result property. The `vox-parallel-1` record
includes the [scheduler contract](../ARCHITECTURE.md#parallel-callbacks),
read-only captures, failure sites and exact runtime link order.
For native counterexamples, `--max-elements N` adjusts the default
replay allocation budget of 1,048,576 total array elements.

Use `--using library.ml` on `check`, `model`, `prove`, `build`, `diagnose`
and `verify --module` to call a library with an explicit `.mli`. Repeat it
for several libraries. Inside a project, Vox reads the libraries
from `vox.project.json` and you can leave it out.

Each [library with arithmetic or arrays](../examples/dispatch/) has
its own proof. A caller sees its predicates, the functions without
a result rule and the rule of each function with `[@@vox.ensures]`.
It cannot see how that function works. If a proof needs more,
strengthen the rule. The library can use private helpers, a
companion proof and polymorphic scalar operations. Keep any
parallel entry point in the caller.

`vox prove` puts the proof of each library under `libraries/` in
the output folder. The `vox-machine-graph-1` result lists the rules
each function `assumes`. See [how the proofs connect](../ARCHITECTURE.md#machine-calls-across-files).
The command `vox diagnose client.ml --using library.ml --run` can
replay a failed call against the library that supplied its predicate.

A [linked data project](../examples/circuit/) produces a `vox-link-1`
result, including the operations and theorem arguments in order.
The [two-unit example](../GUIDE.md#a-proof-that-survives-a-change-of-library)
shows how to check it and link both objects.

For one file, `vox build` stores complete results under `_build/vox` in the
calling directory. Set `--out DIR` to choose another build store.
Use `--json` for the directory, key, claims and reuse decision.
A fresh `vox prove` always needs a new proof directory. The
[build rule](../examples/circuit/Makefile) requires Vox 0.4.0
and a trusted local store.

For a [directory of modules](../examples/station/) run
`vox build .` beside `vox.project.json`. Its `modules` list
contains filenames or entries such as
`{"file":"lamp.ml","using":"wire.ml"}`. Use simple names within
one directory. For several libraries write a list, as in
[the checkout](../examples/checkout/vox.project.json). A library can
use other libraries, and Vox proves each module once. A cycle is
an error. Give each library an explicit signature. A caller of
[pure data](../examples/circuit/) can use one library with no
dependencies. Omit launchers and independent tests you do not
intend to check.

`--expect` and `--review` accept a function of any module and list
its callers. The first list relies on the rule itself. The second
relies on rules proved from it.

The default store is `_build/vox` under the project directory.
Each target uses its own `--cases` budget. The `-j` budget is
shared among independent proofs. A successful build prints one
native directory. Use `--json` to see per-module claims, link
order, and the lists `built` and `reused`. The modules in
`recompiled` were built again with an unchanged proof. For example, in
`examples/station` run

```sh
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o station
```

`vox verify --project .` uses the last successful selection in
the default local store. With `--out`, give verification the
printed directory explicitly. Verification rechecks all module
records and link objects offline. Use `vox build` to compare the
installed tools, or a new store to replay all proofs.

For [the admission project](../GUIDE.md#a-decision-with-an-independent-rule),
use absolute paths for the project and a **new** output folder.
Provide `decision.ml`, `Spec.antt` and `Law.antt`. The recall profile
uses `verified.ml` and `recall.ml` in place of `decision.ml`.
Each profile checks the author’s `law` in AnTT and reports its
elaborated type. Review that statement against what your application
needs. Without `--module` or `--project`, `vox verify` applies to
`vox check` evidence.

For the separate `vox check` command these are the reviewed
library and application contracts.

| Checked | Outside this release |
| --- | --- |
| Resolved machine arithmetic for `chunks` and `range` | Unmodeled primitives, foreign calls, unchecked casts and unrelated arithmetic |
| `Parallel.init` and the scoped pool | Reentrant or concurrent submissions, escaped pool handles, asynchronous cancellation |
| A string source and ordered record consumption | Channel I/O, correctness of the decoder and observable callback interference |
| Two implementations of `Scheduler.S` and the histogram functor | Arbitrary new schedulers, coercions or effectful range callbacks |
| [Ordered selection](../ARCHITECTURE.md#ordered-selection) with private range buffers, preserved duplicates and least-index failure | Observable callback effects or a ranking that changes between runs |
| [TypeSec recall](../ARCHITECTURE.md#typesec-recall) in the full Vox project, from the 52 match arms to the first permitted IDs | Truth of the facts, clearance authority, index, ranking, logs and timing |

A different implementation can typecheck and still be outside the
recognized program. For instance, the scheduler signature cannot
prevent a module from skipping a range. See the
[translation boundary](../ARCHITECTURE.md#aurox-histogram) before
reusing a proof.

## Editor

[Verify a selected function](../GUIDE.md#verify-a-function-in-vs-code)
with the VS Code extension. After an edit that leaves the
generated AnTT unchanged, Vox compiles again and shares the
earlier kernel run. In the result, `reused` describes the
complete build and `replaySource` names the build that ran the
kernels. The command line and projects do the same.

Set the language server command to `vox lsp`, with your workspace
as the working directory. The standalone command works in a blank
project. The server accepts full document changes. Open an ordinary
`.ml` file and try `let f i = i + 1`. The diagnostic points to the
addition and gives a failing input. Add a guard and watch it clear.
An open companion `.mli` supplies the signature, even before saving.
It rechecks the implementation when the interface changes or closes.
An open `.antt` file can supply a pending `proof_f` declaration.
The editor can report V303 for a supplied proof. In a project,
a change from the last locally selected sources can produce
a V304 warning instead. Edits to a library also recheck
the open clients listed in `vox.project.json`.
Only a proof run checks the term.
Only the reader and compiler configuration are reusable. The editor
recompiles each edit and never runs the application.

In the checkout it also checks the scheduler, its signature, the histogram
and, in the checkout, the index client and string reader. It retypes
edits with OxCaml. The first query may need to build the dependencies.
Diagnostics are advisory.
An empty list of diagnostics says nothing about kernel acceptance.

Reproduce the same feedback without an editor using

```sh
vox diagnose lib/parallel.ml --stdin --json < lib/parallel.ml
vox diagnose --example overflow --run
vox diagnose --example underflow --run
vox diagnose --example tail --run
```

The examples change a copy in memory. Each returns status 1. The
optional `--run` builds and runs the failing case, so use it only with
trusted code. With 63-bit integers the first case adds 2 to the largest
integer before dividing. The second evaluates `0 - 1`, outside the
nonnegative arithmetic model, even though its final answer is zero.
The last case returns an empty interval for the single remaining item.

| Code | Meaning |
| --- | --- |
| V101, V102 | A valid input violates a bound or returns a different result |
| V103 | The typed policy branch returns the wrong constructor or pair. The diagnostic gives the exact inputs and both answers. |
| V104 | A call or pattern in `Recall.decide` changes a refusal reason, disclosure or branch result. Inspect the highlighted argument and concrete inputs. |
| V105 | The first-match code loses a hit, spends the wrong budget or reverses the result. Inspect the decision sequence and the limit. |
| V106 | A ranked query reads a refused payload or drops an approved payload. Check the highlighted match arm. |
| V107 | A stale update could win, or a successful update could retain the old token. Check the expected and replacement operands. |
| V108 | A batch request uses the wrong index or limit. Check the input lookup and the call to `select`. |
| V109 | A grouped read uses the wrong retention facts or clearance. Inspect the request index and the argument to `Recall.decide`. |
| V110 | A concrete input wraps at a checked step, falls outside an immutable array or violates a checked property or named contract. A parallel witness distinguishes a worker from the batch's first failure. [Reproduce the case](../examples/bounds/#reproduce-an-overflow). |
| V201, V202 | Unsupported construct or compiler error |
| V301 | Contract, policy or evidence mismatch |
| V302 | Open obligation, proof error or unfinished AnTT term |
| V303 | A companion supplies a proof for a generated goal. An informational note, pending kernel checking |
| V305 | Missing or changed public result requested with `--expect` |
| V306 | Missing or changed predicate definition requested with `--review` |
| V401, V501 | Timeout or tool failure, with no verdict. A rejected generated support file includes the AnTT location. |

Only `check` runs the complete proof and publication steps. Its diagnostics
and the editor use one-based source lines and zero-based byte columns in
`span`. LSP `range` positions use zero-based lines and UTF-16 columns.
Numbers outside signed 32-bit range in diagnostic data travel as decimal
strings so editors can display the exact witness.

## Reading a result

A successful check prints the location of its evidence directory.
`manifest.json` identifies the inventory. `source/` and `native/`
hold the exact inputs and artifacts. `capture.json` records compiler
arguments, imported interface digests, typed trees and source positions.
`model.json` includes the arithmetic counterexamples. The per-prover
directories hold the generated sources, logs, audited statements and
assumptions. Failed attempts remain separate. A failure leaves the
last success under its previous identity. Changing a source invalidates
that result for the current checkout.

Review the [scope of the proofs](../ARCHITECTURE.md#vox) before
relying on them. The trust policy is part of the reviewed checkout.
An offline consistency check assumes a trusted build host. Run the
clean replay yourself to check a third-party report.
