# Vox · Design

1 January 2027 · [Why Vox?](WHY-VOX.md) · [Roadmap](ROADMAP.md) ·
[How each feature works](ARCHITECTURE.md#vox) ·
[Plan and record of the milestones](VERIFIED_OXCAML.md)

This page describes Vox as it stands and [what we propose for proofs and
their history](#from-a-test-to-a-proof). The [original review](#what-the-review-found)
covers the code and documents at `b45fa59`, with later repairs recorded
beside the findings. [The roadmap](ROADMAP.md) puts the work in order.

## The design on one page

Vox tries to prove that an OxCaml function keeps its rules on every
admitted input. It can also find an input that breaks a rule or leave
the question open. A rule is a Boolean function in OxCaml.

```text
 .ml, .mli and rules ──► the OxCaml compiler ──► the program that you ship
                                 │
                           typed program
                                 │
                              reader ········ refuses what it can't read (V201)
                                 │
                          a small language
                   ┌─────────────┴─────────────┐
            model, statements             interpreter ··· counterexample (V110),
            and a search for proofs                       which the compiled
                   │                                      program can repeat
            two AnTT kernels ················ no proof (V302), too large (V402)
                   │
       the statements that they checked,
       compared with those that Vox expects
                   │
        a verdict for each function
                   │
       rules that a person approved ········· changed or gone (V306)
```

| Folder | Lines, without tests | Job | Does a proof depend on it? |
| --- | ---: | --- | --- |
| [vox/reader](vox/reader/) | 5,800 | Read the compiler's typed program into a small language | Yes |
| [vox/translate](vox/translate/) | 17,500 and 3,000 of AnTT | Write the model, the statements and the proofs. Find counterexamples | The model and the statements: yes, about 7,700 lines by our count. The search: no |
| [vox/solver](vox/solver/) | 200 | Find certificates for linear arithmetic | No. The kernels check each certificate |
| [vox/kernels](vox/kernels/) | 450 and 200 of shell | Send the files to both kernels and read their answers | Yes |
| [vox/build](vox/build/) | 1,200 | Compile privately, keep results by their inputs | Yes |
| [vox/report](vox/report/) | 1,300 | Say what was proved, about which bytes. Compare approved rules | Yes |
| [vox/command](vox/command/) | 1,300 | The `vox` command, the editor's worker, the language server | In part |
| [editors](editors/) | 2,500 of TypeScript | The VS Code extension. Its core is shared with Rox through grotto | It checks the report again |
| [aurox](aurox/) | 450 | Parallel operations with proved promises | Its scheduler is trusted code with reviewed statements |

[vox/suite](vox/suite/) and [vox/dev](vox/dev/) are for developers of Vox.

## Decisions, with their reasons

**1. Ordinary OxCaml, and a rule is a function.** There is no dialect and no
second language for specifications. `[@@vox.requires valid]` and
`[@@vox.ensures correct]` name Boolean functions, and `[@@vox.check]` marks a
function that must return `true` for every input. Any programmer or agent can
read a rule, run it and test it, and a counterexample is a call. The price: a
rule says "for every input" and can't say "there is", and it knows nothing of
time, memory or effects.

**2. One compilation.** Vox reads the typed program that the compiler wrote
while it made the object you ship. The compiler has resolved every name, type
and operator, so Vox doesn't resolve them a second time. The price: the reader
is tied to one version of the compiler, today OxCaml 5.4.0+ox, and its models
of the standard library are right for that version only.

**3. A closed list of forms.** The reader accepts what it knows and refuses
the rest with `V201`, the place, and often what to write instead. Nothing is
skipped or replaced by an assumption. The price is a small language. An agent
can stay inside it. Old code often can't.

**4. Every operation carries its own obligation.** Integers are the integers
of the machine. An addition must fit, an index must be inside, a divisor must
not be zero, and a call must satisfy `requires`, at each place where the
program does it. In the model, a computation is a function from what must hold
of its result to what must hold before it, and a failure is the empty type.
The limits of the machine are parameters of each theorem and its numbers come
in as premises, so a proof doesn't unfold 2^62.

**5. Two provers for two kinds of code.** Functions on machine integers and
arrays get the model above, and a search that follows every path with linear
arithmetic. Functions on plain data, such as lists and trees, become equations
in AnTT, and their proofs split cases, compute and use induction. A module can
have both. [Groups](vox/translate/groups.ml) decides which function goes
where.

**6. The search writes proofs, and the kernels judge them.** Nothing that the
search decides is believed. It guesses rules for loops, invents laws about
lists and tries inductions in turn, and each result is a proof term for two
AnTT kernels. The arithmetic solver returns the multipliers of a
contradiction, and the kernels add them up. A mistake in 10,000 lines of
search can lose a proof. It can't make one.

**7. Check what was proved, not that something was.** Vox asks the core
checker to print each statement and compares it with what it expects. For
claims about integers and arrays, [Statement](vox/translate/statement.ml)
spells the whole statement a second time from the checked program, and the
two have to be equal. The premises have to be the expected ones, in order.
Each fresh kernel run uses both kernels without axioms, holes, native
extensions or an old kernel cache. They have to refuse a type error, a hole
and an axiom in the same run. Vox can also reuse a saved result without
running the kernels again (finding 4).

**8. Read twice and compare.** Where a step must be right, a second reading
that shares little with the first has to agree with it:

- [Meaning](vox/translate/meaning.ml) runs the resolved program and the typed
  program on small and extreme inputs before each proof about integers.
- [Cases](vox/translate/cases.ml) compares the cases of a function with its
  body without inputs.
- [Tests](vox/reader/test/compare_compiled.ml) compare Vox's interpreter with
  the compiled program on 320,295 calls, and
  [the arithmetic](vox/translate/test/native_meaning.ml) with the machine at
  its limits.
- `vox diagnose --run` repeats a counterexample in the compiled program, which
  has to print what the interpreter computed.

**9. A counterexample is an answer of its own.** It comes from running the
program on inputs, never from a proof that failed. Vox shows `V110` only after
its interpreter has run the function on the input. A proof that Vox can't find
is `V302`, and says nothing about the program.

**10. A person approves the rule.** [The digest](vox/report/review.ml) of a
rule covers the typed definitions behind it: the predicates, the functions
they call, the types and the shape of the signature. Names of variables and
places in the file don't count. `vox check --approved FILE` compares, and Vox
never writes the file. With `--strict`, a rule that the file doesn't have is
an error too.

**11. Parallel code goes through one library.** Workers are pure functions.
[Aurox](aurox/) promises the result of a single thread under every schedule,
and its statements are locked after review. So a user proves ordinary
sequential code.

**12. No clock in a verdict.** By reading, the search has no timer, no threads
and no random choice, and its limits are counts. The same source gives the
same answer on a slow and a fast computer. Only the tools around it have
time limits.

## What you have to trust

| What | Why it is trusted | What checks it today |
| --- | --- | --- |
| The reader and the model | They say what an OxCaml program means. OxCaml has no written semantics | Decision 8. Nothing runs the AnTT model itself on inputs |
| The statements | They say what a rule means | Decision 7, and a lock on the scheduler's statements |
| The compiler and runtime | Vox proves nothing about machine code | The compiled program repeats counterexamples and passes the tests above |
| Both AnTT kernels | They judge the proofs | Each other, and the refusals of decision 7. AnTT is a research preview that isn't maintained. Vox takes its programs by digest |
| That memory is finite | So that a count of a list can't overflow | A reading of the code. See finding 6 |
| How modules join | Each module has theorems. Their sum is by construction | The digests of what one module offers and another relies on |
| Pure, total callbacks | For functions that are passed to parallel work | The report lists the assumption |
| The folder with earlier results | Results are used again without a kernel run | Their own digests. Anyone who writes there is trusted. See finding 4 |
| The settings for kernels | A developer can name other kernel programs | Nothing. See finding 5 |

## From a test to a proof

**Review on 1 January, Vox `e9f258a`.** Three consecutive lines in
[the arithmetic test](examples/arithmetic/tests/native.ml#L22-L24) show
what a function count misses.

| What the test asks for each sampled `x` | What Vox checks today |
| --- | --- |
| `Share.indivisible x` | The author supplies [the exact proof](examples/arithmetic/share.antt#L18) of [this property](examples/arithmetic/share.ml). |
| `Window.byte x` | Vox proves [the range](examples/arithmetic/window.ml#L10) for every machine integer. |
| `Window.clamp x = min 255 (max 0 x)` | The function has a safety proof. Its range permits zero at `x = 1`. The test requires one. |

The first two properties are already proved. The connection to each
assertion here comes from reading the source. Vox doesn't record it.
Replacing the body of `clamp` with zero would preserve both safety and
range. The third line is the one that would catch the mistake.

### What we can build on

| Earlier work | What we can reuse | What is missing |
| --- | --- | --- |
| V0–V14, the scheduler and applications | Typed code, machine limits, two kernels, negative controls and build inputs | A test run of a particular binary and a theorem about the model answer different questions. Keep both. |
| V15–V28, properties, induction and modules | Automatic cases, earlier properties and exact companion proofs | One difficult case can force an author to write the whole term. A separate `law_f` need not prove `Goal_f`. |
| V29–V62, records, assertions, loops and parallel work | Obligations on each path, inferred invariants and sequential specifications for parallel replacements | An assertion selected inside checked code is an obligation. A test in a separate driver has no such link. Keep the driver's guard and the schedule assumptions. |
| V63–V69 and the 0.8 series | Selection, rule digests, callers, recursive functions, counterexamples and editor review | A rule can be proved after losing a case. A digest comparison detects change but doesn't tell us what the new rule allows. |

[Named claims](vox/command/claims.ml) already let Rat ask about one
contract, property or safety question and replay the answer.
[Function reports](vox/report/functions.ml) distinguish generated proofs
from companion terms. They name a few direct uses, such as the element
proof behind a batch. They don't enumerate every lemma used.
[Function verdicts](vox/command/verdicts.ml) can even leave individual
questions unknown when a check fails. An importer must preserve that gap.

### What would justify the assertion

**Proposed with Rat and Rox.** For a pure, deterministic call at input
`a`, write `P` for the requirement, `Q` for the promise and `A` for what the
test asserts about the answer. Keep three questions separate.

1. **Implementation.** Did both kernels check that the selected function
   safely returns a result satisfying `Q` whenever `P` holds?
2. **Admission.** Does `P a` hold? Show the actual arguments. If it fails,
   show which clause excluded the test. A witness for some other input
   cannot help.
3. **Entailment.** For *every* result `r` of the right type, does
   `Q a r` imply `A a r`? Leave the implementation hidden here. Calling it
   again could make a weak rule look strong.

Check that the predicates themselves are safe where evaluated. For a
guarded property over many inputs, prove admission and entailment under
the original guard for every such input. Keep a witness that the guard is
inhabited. A sampled instance earns only that instance. If we can't
reconstruct the call, aliases, effects or guard, keep the assertion open.

Rat and Rox use this small example with us. Suppose `clamp x maximum`
requires nonnegative arguments and promises `result <= maximum`.

| Test | Admission | What follows from that promise |
| --- | --- | --- |
| `clamp 12 10 <= 10` | Admitted | Every allowed answer passes. |
| `clamp 12 10 = 10` | Admitted | Zero satisfies the rule and fails the assertion. This says nothing about what the program returned. |
| `clamp (-1) 10 = 0` | Excluded | The promise does not apply. Keep the test. |

For the second case a person could propose `result = min x maximum`.
Show why the test alone cannot choose that rule over, say, always
returning the maximum. Ask about `clamp 3 10` to distinguish them.
Prove the chosen rule for all admitted inputs, then repeat the two
checks for each assertion. The negative case still needs a decision.
Keep the old statement, its lost cases and the executable tests.

### How Vox and a person could share a proof

**Propose the rule separately.** Start with a typed assertion. Follow
the binding of its result and lift an independent expected expression
and its guard into an ordinary OxCaml property. For example,
[the fare test](examples/fares/tests/native.ml) computes the price before
calling `Gate.buy`. Generalize over `age`, retain the thresholds and ask
about the whole option value. [`Gate.allowed`](examples/fares/gate.ml)
only distinguishes a sale from a refusal. Show the candidate, a case that
distinguishes it from the old rule and any extra assumptions. A human
chooses the public promise. Searching for a proof never changes it.

**Work from the first open case.** Preserve its source, typed variables,
path conditions, induction hypotheses, available facts and exact conclusion
before retrying. In [the seat tree](examples/seats/seats.ml), inserting
on the left leaves `below m (reserve n left)` to prove. We know `n < m`
and `below m left`. Abstract just the subtree. The proposed helper is
already an ordinary property that an author can write today.

```ocaml
let still_below n m seats =
  if n < m && below m seats then below m (reserve n seats) else true
[@@vox.check]
```

Try applicable proved facts first. Then propose guarded properties like
this one and equations suggested by the recursive calls. Run candidates
on retained examples, boundary values and previous failures. A failing
candidate goes away. A surviving one still needs a proof. Check the
helper and the original goal, rejecting circular justification. Record
which facts the final term used separately from what search tried.

Charge trials, failed retries and successful work to one deterministic
budget. Try independent candidates in parallel with fixed work shares
and a stable choice among successes. Keep counterexamples to the
program (V110), an open goal (V302), exhausted work (V402) and tool
failure distinct. [The present search](vox/translate/machine_module.ml)
gives individual candidate laws fresh allowances (findings 12–15).

**Let a person finish one case.** Show the same open case in the terminal
and editor. Let the author try a helper privately, see which goal it
closes, and keep it as OxCaml. For example, [the filter compiler](examples/filter/filter.ml)
needs one equation for running two lists of instructions in sequence.

The arithmetic test gives a smaller example. In `indivisible` the only
interesting path has `0 <= x && x <= 1` and needs `x <> 1 - x`. A person
could select `x` and ask Vox to split at zero. On one side the bounds
force `x = 0`, so the comparison is `0 <> 1`. On the other they force
`x = 1`, so it is `1 <> 0`. Have Vox prove that the two cases exhaust
the path, that the subtraction fits and that both answers hold. Save the
split against the goal it applies to. The same split is a candidate for
automatic search on a short integer interval.

For a branch still open, generate a separate draft with just its binders and
goal. Preserve existing companion files. Assemble that term with the
automatic branches, reconstruct the whole expected statement independently
and check it with both kernels. A hole, extra premise or stale branch
cannot close it. Keep whole-goal `proof_f` available. Only make hand
proofs available to later rewrites after the exact audit in finding 9.

This extends [the way Vox leaves a loop body to the author](vox/translate/goal.ml#L420).
Today [the data prover](vox/translate/data_module.ml) deliberately omits
manual proofs from the list of earlier properties it can rewrite with.

### What the Den should show

The private prototype can follow a pinned assertion to a question and
back. A link says why someone related the two. The public package report
and the private history are separate. **Attaching checked Vox evidence
to that history is still proposed.**

* **Vox** owns typed questions, answers and proof dependencies. Keep
  the implementation proof, admission and implication individually
  selectable. Bind each to the source and effective interface, statement,
  assumptions, target and integer width, toolchain, kernels, options,
  raw report and artifacts. A missing or ambiguous selector stays open.
* **Rox** captures the source map and opens the exact excerpts in the
  editor. Identify an assertion by repository, stable test ID and part.
  Pin both endpoints by commit, tree, file path and digest, UTF-8 byte
  range and excerpt digest. A marker helps locate it. An edit needs a
  fresh comparison, even when the name and line survive.
* **Rat** reads the history and binds observations to that exact link
  and input. Check against an independent list of expected assertions.
  Count direct matches once. Related translations are for navigation.
  A lost assertion must stay visible even if a different one gains a proof.
  For opam include the patched tree and resolved dependencies.
* **The Den** should show the original assertion, rule at release, latest
  check, remaining premises and why support changed. Follow an assumption
  to the caller that established it, only at that call. Show whether a
  proof was generated, written or mixed. Keep statement approval, review
  of the link and retirement of the test as separate human decisions.

For example, an entry for the equality could read as follows after
checking the original bound and then the stronger rule.

```text
Test       clamp 12 10 = 10                     retained
Earlier    result <= maximum                    proved
           Input admitted. The rule allows 0.   assertion open
Now        result = min x maximum               proved
           Input admitted. Only 10 follows.     assertion follows
Review     New rule and link await review.
```

A new proof of the same statement changes the evidence. A stricter
requirement or weaker result can lose coverage even when the new proof
passes. Replay after a code, dependency or tool change. Keep a timeout,
withdrawal and later recovery in order. Two kernels, ten tests or a
successful replay don't multiply the theorem count. Filter private
records before any public grouping or counting. Keep the proof tools
and history out of the native program.

[V70 and the following milestones](VERIFIED_OXCAML.md#v70--follow-one-assertion)
give the checks that decide whether this works.

## What the review found

Nine readers went through the reader, the model, the search, the proof steps,
the evidence, the command and editor, the tests, the Guide and the other
documents. After that we tried Vox on small files written to break it. A
finding marked *run* is one that we saw when we ran Vox. The others come from
reading the code.

In short: the middle of Vox is built defensively and holds. Its search is
kept out of what you trust, it refuses what it doesn't know, and its tests
ask for refusals more than for proofs. The review still found one wrong
proof, in the reader, which is fixed. The weak places are at the edges, where
a user or a build meets Vox: approvals, earlier results, rules that say
little. Behind them are two larger debts. The part that must be right has no
edge and only tests on an interpreter to hold it to the machine. And nothing
is measured on code that we didn't write.

### What holds up

- **The search really is outside the trust.** Guesses, laws and certificates
  all go through the kernels, and the audit builds its expectation on its own.
- **Refusal is the default.** Every match in the reader ends in one, and it
  finds variables and library functions by the compiler's identity, not by
  their spelling. We tried a function that never ends, a division of a
  negative number, a missing case in a match, a rule defined twice and
  `abs min_int`. All five got the right answer (run).
- **A kernel run can't pass by accident.** A claim counts only when the
  script ends well and the log has both kernels, each requested name once
  with its statement, and "axioms: none" after it. A crash or unexpected
  output is never a success.
- **Refusals are tested more than proofs.** The tests of the commands and
  examples name a refusal about 800 times and a proof about 430 times. Each
  kernel run has its own negative controls.
- **Messages are plain and give the input**, such as "share with cents = 0,
  guests = 0 fails because dividing 0 by zero raises Division_by_zero".
- **An honest result can't go stale.** The key of a result covers the bytes
  of the module and all it uses, the Vox program, the compiler, the kernels
  and the options.
- **The files are small and say what they do**, with a few exceptions below.
- **The documents name their own gaps.** Most of what follows is written down
  somewhere already. It wasn't in one place.

### A wrong proof

1. **A client could prove something about a value that its library doesn't
   have** (run, and fixed). A library gives a name two values, first the
   constant 10 and then a number that it computes. Its clients get the second
   one. Where the library selects its functions with `[@@@vox.only]`, Vox
   skipped the second line, and [the reader](vox/reader/constants.ml) gave
   clients the last constant of the name, not its last value. Vox then proved
   that a client returns 10, with both kernels, and the compiled program
   returned a number above 1,000. Vox 0.8.0 has this. The reader now gives a
   client a constant only if it is still the value of its name at the end of
   the library, and [a test](vox/command/test/shadowed.t) keeps it so. The
   kernels were right all along: they checked the proof of a model that
   wasn't the program.

### Where a user can be misled

2. **An approval can be bypassed in two ways** (run). A function that gets a
   new rule isn't reported, because [the comparison](vox/report/approved.ml)
   only walks the rules that the file names. And an approved file that the
   project no longer lists counts as "not checked", which passes. So the
   wrong fare of the Guide gets through when its function moves to another
   file. Since 30 December the report names both, and with `--strict` each
   is an error ([tests](examples/fares/test.t)). The editor's command that
   approves a rule asks nothing.
3. **A rule that allows no input is proved, and nothing says so** (run).
   `[@@vox.requires impossible]` makes `n + 1` "ensure" that the result is 42.
   A rule that follows the code, or that accepts everything, passes too.
4. **An earlier result is believed as it lies in its folder** (run). A check
   that finds a folder for its key runs no compiler and no kernel. It reads
   the saved output of the reader and the saved log. With a folder prepared
   by hand, Vox reported a function that divides by zero as "safety by Vox".
   `vox prove`, which the documents called fresh, printed "kernels checked"
   for a result that it took from there (run). It now says that it used an
   earlier result, and the Guide says how to get a fresh check.
5. **Other kernels give the same report.** Five settings, in the environment
   or in a file of the home folder, replace the released kernels with any
   program. Their digests aren't compared then, and the text of the answer
   doesn't change. The JSON has the digests.
6. **A count that can't overflow is decided by an analysis that nothing
   checks.** [Counts](vox/translate/counts.ml) changes `a + b` into a sum
   that stops at `max_int`, where it judges both to be counts of a list. The
   model then has no overflow there. The reason is that memory is finite. The
   theorem and the report don't mention it. The written argument didn't add
   up: four counts below 2^60 can pass `max_int`, which is 2^62 - 1. The
   comment now gives bounds that do, and says what they assume: a program of
   less than 2^63 bytes. It doesn't hold on a machine with 31-bit integers,
   which [Target](vox/translate/target.ml) accepts. Since 30 December Vox
   doesn't rely on it there ([a test](vox/build/test/width.ml)).
7. **The comparison of two readings can pass without comparing.** It counts a
   function as agreeing when either side needs more than 300 calls, and
   nobody counts the comparisons that were made. It also starts after several
   steps have rewritten the program, so it doesn't cover those.
8. **Nothing ties the AnTT text of the model to the machine but reading.**
   The tests compare an interpreter in OxCaml with the compiled program. The
   definitions that the kernels see, such as what a checked sum is, are
   [templates](vox/translate/templates/) that no test runs on numbers.
9. **For plain data the audit of statements is loose.** It checks the
   premises exactly. Of the conclusion it checks that it is an equation
   between Booleans that ends in `true` and names the function and each
   rule. For a proof by hand it compares the name of the goal, and the goal's
   definition has no second spelling. The audit is there to catch a generator
   that states less than it should, and here it could miss one.
10. **The first sorts don't prove what a reader expects.** The merge sort
    keeps order and length, the quicksort order and membership. A sort that
    returns one element many times passes the first, and one that drops a
    duplicate passes the second. In [the directory](examples/directory/), a
    search that always answers `None` keeps its rule.
11. **A valid file could end in a tool error** (run, and fixed).
    `type t = None | Other` gave `V501`, because the model spelled the
    constructor in two ways. A function with the name `unfolding` gave `V501`
    too, because AnTT reserves the word and Vox's list didn't have it.

### The search

12. **Nothing limits the work of a search.** `--cases` counts the paths of
    one proof and is put back after each failed attempt. Each candidate law
    gets 10,000 whatever the option says. Six kinds of retry are nested, and
    each starts from nothing. That is how a trial ran for two hours. No test
    noticed, because the tests compare answers and hide the rest of the
    output. A kernel run has no limit either.
13. **Fixed limits turn into "no proof" silently**: 20,000 steps to match a
    property, the best 300 ways, 16 properties, the first four instances, and
    some twenty more. Each was added after a slow run.
14. **A false law is sent to the prover without a trial run**, though the
    interpreter is at hand. A false law costs every kind of proof attempt.
15. **A failure names a place, not what was tried or what is missing.** The
    missing inequality is known inside and is only used to look for inputs.

### The structure

16. **The trusted part has no edge.** [vox/translate](vox/translate/) is one
    library of 99 modules with 7 interfaces, and the reader has no interface
    at all. Model, statements and search are side by side, and all three are
    strings built with `sprintf`. Five tables list the built-in constructors.
    A skeptic who wants to read what must be right can't be told where it
    ends.
17. **What Vox reads isn't written down in one place.** The reader refuses
    at about 270 places in 36 files, and the translation refuses more of what
    the reader let through. Nothing lists the forms, and about half of the
    refusals have no test. One invariant carries a lot and is stated only in
    the comment of a test: the model evaluates the arguments of a call from
    left to right and the compiler from right to left, which is the same only
    because an argument can do nothing that shows.
18. **The path through the translation isn't written in one place.** The
    decoder also rewrites the program, and
    [four layers of retries](vox/translate/translate.ml) decide by error
    codes which steps run. Which program was proved depends on which retries
    fired. The reader's passes depend on their order in the same unwritten
    way, and finding 1 came from two of them.
19. **Some files are too long for one sitting**: `prove.ml` with 1,420 lines
    and one chain of 58 functions, `moves.ml` with 816, a function of 166
    lines in `machine_module.ml`, a match of 200 lines in the reader's
    `pure_term.ml`, the thirteen commands of `vox.ml`, and a function of 409
    lines in the editor's core. The audit chooses how strictly to compare by
    the prefix of a claim's name.
20. **Reader and translation are one program and still talk in JSON.** The
    small language has no type. The reader builds it by hand, and a
    misspelled operation is found only when the translation decodes it.
21. **One event has several codes.** Every `Failure` of the reader is
    `V201`, also a mistake of Vox itself, so a defect reads as a limit of the
    language. Every other `Failure` is `V301` with exit 1: a file that can't
    be read, a damaged folder of results, a failed audit, a wrong option. A
    spent budget exits with 2 from `check` and 1 from `claims`.
22. **Two programs share the repository.** LeanOx fills `lib/`, half of
    `AGENTS.md`, `GOAL.md` and `ARCHITECTURE.md`, and the version file.
    Aurox's scheduler is a link into LeanOx.
23. **Vox doesn't use what is new in OxCaml.** No checked source has a mode.
    The reader ignores modes on functions and refuses them on expressions.
    Purity of a callback is assumed where the compiler could tell.

### The tests

24. **The release doesn't run every test.** `make vox-release` left out the
    tests of the reader and the report, and with them the comparison with the
    compiled program. It runs them since 30 December. Three test programs
    were built and never run, and are gone now. The test in VS Code and the
    install tests are run by hand. The repository has no CI.
25. **No test changes the source by itself.** The 432 edits of examples in
    the tests are the mistakes their authors thought of. The random programs
    know only `int` and `int list`, and all of them are inside what Vox
    reads. The larger runs, their scripts and the saved timings are outside
    the repository.
26. **Tests pin text where they should check validity.** The solver's tests
    ask for the exact multipliers of the program it replaced, and its search
    for integer points never runs there.
27. **All examples are small and ours.** None has a parser, a decoder, a
    balanced tree or a hash table, and no third-party package is checked.

### The documents

28. **The Guide is in the order of the releases.** Its plain chapters start
    at 56% of the book, existing code and CI at 89%, and what you trust is on
    the last page. Nine sentences about limits looked out of date, and eight
    were (run, and corrected). The first proof and the first counterexample
    are described and not shown.
29. **A command in the Guide didn't exist** (run, and fixed): `vox diagnose
    --example overflow --run`, also in two README files. The check of the
    Guide looks at listings and links, not at commands.
30. **One idea has fourteen names**, among them rule, property, law, claim,
    promise, contract and predicate, and several have two meanings.
31. **The design was a plan with its history.** `VERIFIED_OXCAML.md` has 4,069
    lines, and its picture of the architecture is the plan of the first week.
    This page replaces that part.

### Found after the review

32. **A rule that Vox proves for a library can fail in a check of its
    client** (run). A library has a record, a function that returns it with
    a number kept between 0 and 100, and a rule that says so with two
    comparisons. `vox check box.ml` proves the rule.
    `vox check user.ml --using box.ml` stops with `V302` at the rule in
    `box.mli`, also for a client that doesn't need the rule. Vox 0.8.1 does
    the same.

    The cause is that Vox translates a library in one way when it is checked
    alone, and in another when a client uses it. Alone, a function that
    compares integers next to a record goes to the prover for arithmetic
    (`compared` in [Groups](vox/translate/groups.ml)). For a client it
    stays with the prover for data, because a client that links to the
    library's proof can only use its records as plain data. That prover
    settles a comparison by splitting the integer into negative, zero and
    positive. This is enough for 0 and 1, and not for 100.

    Nobody needs this library's proof in that form, though. A client that
    shares its type gets copies of what it uses
    ([Imported](vox/translate/imported.ml)). So does any other client,
    because the library has a type of its own and a rule (`connection` in
    [Translate](vox/translate/translate.ml)). A client that maps a function
    of the library over an array in parallel has the library's part in its
    own run ([Data_link](vox/translate/data_link.ml)). So Vox picked the
    weaker form for a reader that isn't there. With the rule on a function
    from integer to integer in the same library, both checks passed.

    Fixed on 30 December. When the form for clients has no proof, a library
    with a type of its own or a list gets the proof that it has alone, and
    its result says so.
    [The test](vox/command/test/alone.t) has three clients, a kept proof
    and a rule that is false.

33. **The recorded tests of the translation aren't tied to the reader.** Some
    2,000 lines in [vox/translate/test](vox/translate/test/) each hold what
    the reader said about a program, and the proof that Vox made of it. None
    holds the program. A test program, `recompile`, once read the programs
    again and compared. Its folders were never in the repository, and those
    that we still have lack the sources. So if the reader says something
    else today about such a program, these tests still pass.

## Ideas

These came out of the review. The roadmap takes up the ones that we judge
worth their cost.

**The approvals file as the place where people read.** Keep each approved rule
as text beside its digest, and let Vox check that the two agree. Then
`git diff` shows what changed in a rule, in OxCaml, in any review tool. A team
that reads nothing else can read that one file.

**The old version as the rule.** When an agent rewrites a function, ask Vox
whether the new one returns what the old one returned. No rule has to be
written. The answer is a proof or an input where the two differ. The same
question about two versions of a rule tells a reviewer what an approval would
change.

**Break the code to test the rule.** Change an operator, a constant or a
branch, and look for a proof again. A change that keeps its proof is either
harmless or a hole in the rule. This measures rules the way mutation testing
measures tests, and the answer is exact.

**A witness for every rule.** Find one input that satisfies `requires`
and show it in the report. Distinguish a proved empty domain from an
unsuccessful search. Keep the conditional proof visible and check
admission for each test separately.

**One budget for all the work**, in units that don't depend on the machine,
never put back. Running out is an answer of its own with the place and the
method. Print the cost with every result, so that a test can pin it and a
search that got ten times slower shows as a difference.

**Try before you prove.** Run every candidate law on sample inputs first. The
same runs can propose laws: compute small terms on small inputs, and take the
equations that hold there as candidates.

**A protocol for agents.** One command takes a helping property and answers:
it holds, it is false for these inputs, it is open at this place, or the
budget ran out. Candidates for one program are independent, so they can be
tried on many cores.

**Run the model on a tiny machine.** The theorems hold for any limits. Take a
machine whose integers go from -4 to 3, and let the kernels compute every
function on every input. Compare with the interpreter. That tests the
templates and the model, which nothing tests now.

**Random programs of more than one file.** The comparison with the compiled
program reads one module at a time. Give it libraries, selections and names
that are bound twice, and it finds mistakes like finding 1 by itself.

**The program as data.** The first plan was to hand the kernels the program
as data, with one interpreter in AnTT that says what it means. The scheduler's
arithmetic is done that way. Then the trusted translation is a printer, and
the meaning of OxCaml is one file that a person can review. The same data
could go to a second prover, which is the best insurance against the state of
AnTT.

**One table of what Vox reads.** Each form of OxCaml with the place that reads
it, the words of its refusal and its test. The list for users and the tests
of the refusals come from the table, and a refusal outside it breaks the
build.

**A second reader by another author.** Have a different agent write a second
translation from the same description, and let the kernels prove the two
models equal. A mistake then has to be made twice.

**Types for what is trusted.** A type for the small language, with one printer
and one decoder. One typed tree for AnTT terms, so that a statement and a
proof are different types. A library for the model, and a library for the
search that can only add proofs. A claim as a typed value, so that the audit
is one table of what it compares for each kind.

**A strict mode for builds.** No earlier results, only the released kernels,
every rule approved. One option that a team sets in CI and then doesn't have
to think about.

**Let OxCaml say what it knows.** A mode says that a value is unique, local
or safe to share. A unique array can be modelled as a value that is replaced,
which would bring mutable arrays into reach without a proof about aliases.
A portable function with contended data can't race.

**Other finders.** An SMT solver, or the solver with cuts for integers, could
propose certificates that the kernels check. Nothing new would be trusted.
