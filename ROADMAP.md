# Vox · Roadmap

1 January 2027 · [Why Vox?](WHY-VOX.md) · [Design and review](DESIGN.md) ·
[Plan and record of the milestones](VERIFIED_OXCAML.md)

Start with [one assertion](#next-follow-one-assertion). The numbered
items keep the order of the wider work from [the review](DESIGN.md#what-the-review-found).
Each one says why it matters, what to build, and how we'll know that it
is done. A box is checked when its test is in the repository and passes.

The order follows four rules:

1. **Say nothing that isn't true.** Close every way in which Vox can report
   more than it checked.
2. **Find out how well it works**, on code we didn't write, before making it
   stronger in the places we happen to know.
3. **Make it stronger**: a search that ends, less to trust, more of OxCaml.
4. **Make it pleasant**: review, agents, documents, packaging.

The open boxes of [V68, V69 and "Trust less"](VERIFIED_OXCAML.md) stay where
they are, and the items here say where each of them fits.

## Next, follow one assertion

**Can the next maintainer tell which part of a test a proof covers?**
Start in [the arithmetic test](examples/arithmetic/tests/native.ml#L22-L24).
A hand proof, an automatic proof and a stronger assertion stand side by
side. Keep all three when the code changes. [The design](DESIGN.md#from-a-test-to-a-proof)
explains what has to follow from the rule alone.

- [ ] **[V70](VERIFIED_OXCAML.md#v70--follow-one-assertion) · Attach evidence.**
  Rat and Rox can already trace the private example both ways. Next,
  connect each assertion to its own admission and implication checks
  and the implementation proof. Start with the existing named claims.
  A weaker rule, an excluded input and missing evidence must look different.
  This takes the first witness and replay work from items 2 and 5.
- [ ] **[V71](VERIFIED_OXCAML.md#v71--derive-a-missing-fact) · Derive help.**
  Lift a guarded assertion to an editable property. Use the first open
  case to propose a helper, test it and prove it under the budget of item 4.
  Measure proofs recovered on unchanged goals, including item 3's holdout.
- [ ] **[V72](VERIFIED_OXCAML.md#v72--finish-one-case) · Accept one step.**
  Expose the same goal to a person and to item 7's tools. Accept an
  OxCaml property or a branch proof and audit the full statement. Keep
  the public rule and approval fixed while changing only its proof.
- [ ] **[V73](VERIFIED_OXCAML.md#v73--keep-the-history) · Compare revisions.**
  Carry item 6's review to Rat, the Rox editor and a private Den. Show
  which assertions and callers lost support, including losses hidden
  by unchanged totals. Keep publication separate.

## First: small repairs

Each takes hours. They come first because they are wrong today.

- [x] A client gets a constant of its library only if the library still has
  it under that name. The review found a wrong proof here
  ([finding 1](DESIGN.md#a-wrong-proof)), which Vox 0.8.0 has. Fixed on
  30 December in `c171d12`, with [a test](vox/command/test/shadowed.t).
- [x] `make vox-test` and `make vox-release` run the tests of the reader and
  of the report, and with them the comparison with the compiled program and
  the cases of approved rules that Vox shares with Rox. They left those out.
- [x] The test programs `prove`, `recompile` and `reviews` are gone. They
  were built and never run. They compared this program with the one that it
  replaced, on recorded folders that the repository never had. `vox check`
  and its tests do what `prove` did. What `recompile` guarded is open, and
  is in item 10 ([finding 33](DESIGN.md#found-after-the-review)).
- [x] A valid file doesn't end in `V501` because of its names.
  `type t = None | Other` did, and so did a function with the name
  `unfolding`, which AnTT reserves. A constructor of the program that an
  option, a list or a Boolean has too now gets the name of its type in front.
  `dev words` compares the names that Vox refuses with AnTT's own list,
  before every build of the checker's image.
  [The test](vox/command/test/reserved.t) has each case.
- [x] `vox prove` says when it used an earlier result, in its first line and
  as `"reused"` in its JSON. `vox check` says it for a library without claims
  too. The Guide no longer calls `vox prove` fresh. It says how to get a
  fresh check today, which is to delete `_build/vox`.
  [The test](vox/command/test/store.t/run.t) shows each case. Making
  `vox prove` fresh by itself is a part of item 5.
- [x] `vox diagnose --example` is gone from the program, and now from both
  README files and the Guide too. The Guide's section about the formula for
  chunks has [an example with a test](examples/chunks/) in its place. The
  record of the milestones still shows the option as it was.
- [x] A count is taken to stay below `max_int` only for 63-bit integers,
  where the argument holds. The comment in
  [counts.ml](vox/translate/counts.ml) gives bounds that are true, with what
  they assume: a program has less than 2^63 bytes of memory. The processors
  that OxCaml supports have 63-bit integers, but 577 recorded tests of the
  translation say 31. For such a machine a sum of counts is now an addition
  that can overflow, and a program that joins strings is refused.
  [The test](vox/build/test/width.ml) compiles a program of each kind and
  translates it for both.
- [x] The Guide's sentences about limits agree with the program. A reader
  found nine that looked out of date. Each was tried: eight were, and are
  corrected. Vox reads a `raise`, a function inside another that calls
  itself, two functions that call each other, a product of two values, an
  abstract type and two strings to join. The ninth is still true: two equal
  numbers from `List.length` aren't enough for `List.combine`.
- [ ] `vox approveRule` in the editor shows the rule and asks before it
  records an approval. This is a change in grotto, with Rox.

## 1. Hold every rule to an approval

**Why.** `vox check --approved FILE` is what lets a team stop reading code.
In Vox 0.8.1 a new rule needs no approval, and an approved file that leaves
the project counts as fine. Both were tried, and both pass
([finding 2](DESIGN.md#where-a-user-can-be-misled)).

**What.**

- [x] A strict mode. With `--approved FILE --strict`, every rule of a function
  that the interface offers must be in the file. A rule that isn't is an
  error with the line to add. In a check of a project, a rule of a file
  outside the project is an error as well. Without the option, the report
  names what it didn't compare
  ([tests](vox/command/test/check.t/run.t)).
- [ ] The file shows what was approved. A new format, `approved-rules-2`,
  keeps the text of each rule beside its digest: the function's signature and
  the definitions that the rule uses. Vox checks that text and digest agree.
  Then `git diff` shows a change of a rule in OxCaml, and an approval is a
  reviewed change to one file. Rox reads the same format, so its cases in
  grotto change with ours.
- [x] Nobody needs the editor to propose an entry. The message for a rule
  that the file doesn't have gives the line to add, and the one for a rule
  that changed gives its new digest. Vox still never writes the file.
- [x] The Guide's chapter on approvals shows the setup that makes this hold:
  the file and the CI settings have owners, and the check runs in strict
  mode.
- [ ] Rox has the same option, and COMMON.md in grotto says what it means
  for both.

**Done when** the two bypasses are tests in
[examples/fares](examples/fares/test.t) that end in `V306`, which they are
now, and Rox passes the shared cases with the new format.

## 2. Say when a rule says too little

**Why.** A proof of a weak rule looks exactly like a proof of a strong one.
Vox proves a rule whose `requires` allows no input, and a rule that repeats
the code. Our own sorts are proved to keep order and length, or order and
membership, and no more ([findings 3 and 10](DESIGN.md#where-a-user-can-be-misled)).

**What.**

- [ ] A witness for each `requires`. Vox looks for an input that satisfies
  it and shows the input in the report. If it proves that there is none, it
  refuses the rule. If it finds none and proves nothing, it says so.
- [ ] A warning for a rule that can't fail: one that calls the function it
  describes, and one that holds for every result.
- [ ] `vox check --mutate`. For each function with a rule, Vox changes an
  operator, a constant or a branch, and looks for the proof again. It lists
  the changes that kept their proof, and leaves out those where it can prove
  that the function still returns the same. The cost is one check for each
  change, so this needs the budget of item 4.
- [ ] Our examples pass their own test. Both sorts prove that each element
  comes back as often as it went in. The search in the directory proves that
  `None` means absent. The shelf proves where the book belongs.

**Done when** the run with `--mutate` over all examples is a test with a
reviewed list of the changes that survive, and each of them is explained.

## 3. Measure on code we didn't write

**Why.** Every example is small and ours. The questions that a skeptic asks
[at the end of Why Vox?](WHY-VOX.md#how-would-you-convince-a-skeptic) have no
numbers yet. The numbers also tell us what to do next. The reasons for which
Vox refuses real files are the order in which the reader should grow.

**What.**

- [ ] A corpus of published opam packages at fixed versions, kept outside the
  repository with a list of their digests. Choose them by a written rule
  before looking at any result.
- [ ] One command that runs Vox on the corpus and writes a table: functions
  read, refused with their reasons, proved safe with no help, with a
  counterexample, given up, and the time and work for each. A first run needs
  only a time limit for each function.
- [ ] Every counterexample is looked at by a person: a real bug, a missing
  `requires`, or a mistake of Vox.
- [ ] Old bugs. Take commits that fixed a bug in these packages, and see
  whether Vox finds the bug in the version before.
- [ ] Stability. Rewrite each proved function without changing what it does:
  rename, reorder, name a part or put it back. Count the proofs that survive.
- [ ] Rules. For three packages, write rules for the interface. Count the
  lines that a person reads for 1,000 lines of code, and the hours it took.
- [ ] Agents. Give an agent each proof that Vox couldn't find, and count how
  often it finds a helping property within ten tries.
- [ ] The numbers go into WHY-VOX, with the failures, and are made again for
  every release.

**Done when** the table is in the repository and one command makes it again.

## 4. One search with one budget

**Why.** Nothing limits the work of a search. The limit of `--cases` is put
back after each failed attempt, six kinds of retry are nested, and each
starts from nothing. A trial of ours ran for two hours. Some twenty fixed
numbers turn into "no proof" without a word
([findings 12 to 15](DESIGN.md#the-search)).

**What.**

- [ ] One budget of work, counted in steps of the search and of the
  interpreter, so that it is the same on every computer. It is never put
  back. `--cases` becomes that budget.
- [ ] Running out is `V402`, with the function, the method that was running
  and what had been tried.
- [ ] Every result prints its cost, and the tests show it. A search that got
  ten times slower is then a difference in a test. Today the tests cut it
  off.
- [ ] No law goes to the prover before the interpreter has run it on sample
  inputs. A false law costs a few calls there, and every kind of proof
  attempt today.
- [ ] The search remembers what failed. A retry doesn't prove the same goals
  again.
- [x] A rule of a library has a proof in a project if it has one alone. A
  library that a client uses is translated for clients that link to its
  proof, and in that form the weaker prover gets its comparisons next to a
  record. A rule that Vox proved for the library alone could fail there
  ([finding 32](DESIGN.md#found-after-the-review)). Nobody links to the
  proof of a library with a type of its own or a list. So when that form
  has no proof, such a library now gets the proof that it has alone.
  [The test](vox/command/test/alone.t) has the library of the finding with
  three clients: one that shares its type, one that doesn't, and one that
  maps a function of it over an array in parallel.
- [ ] A library has one form of proof, whoever uses it. Today it has two,
  and the second is a second try.
- [ ] The path through the translation is one list of steps, and each retry
  is an entry in it, in place of four layers that catch error codes.
- [ ] A proof that wasn't found says what is missing: the place, the fact
  that would close it, and the helping properties that were tried. An agent
  can work from that.
- [ ] `prove.ml`, `moves.ml` and `lemmas.ml` are split by their jobs, and
  the attempt that may fail no longer shares mutable state with the proof
  that counts.

**Done when** the trial that ran for two hours ends with `V402` in minutes,
the fixed numbers are gone or reported when they decide, and every test of an
example pins its cost.

## 5. Trust less

**Why.** About 13,500 lines must be right for a proof to mean what it says,
and nothing marks where they end. Some checks pass when they shouldn't
([findings 1, 4 to 9 and 16](DESIGN.md#what-the-review-found)). This is where
["Trust less"](VERIFIED_OXCAML.md#trust-less) in the plan continues.

**What, cheapest first.**

- [ ] **No silent reuse.** `--fresh` uses no earlier result, and `vox prove`
  means it. A check that uses one compiles again and compares the reader's
  output with the saved one. A strict mode for CI refuses kernels that aren't
  the released ones. Every report names the kernels by digest.
- [ ] **Run the model on a tiny machine.** The theorems hold for any limits
  of the machine. Take integers from -4 to 3 and arrays of at most two
  items. Let the kernels compute each function of the examples on every
  input, and compare with the interpreter. Nothing tests the templates today.
- [ ] **Comparisons that count.** The two readings are compared before any
  step rewrites the program. Vox counts the comparisons and refuses a
  function with none. A run that doesn't end is no agreement.
- [ ] **Counts in the open.** The bound on a count becomes a lemma that the
  kernels check, with the premise that a list fits into memory. The report
  lists that premise for each function that uses it.
- [ ] **An exact audit for data.** The conclusion of a claim about plain data
  and the goal of a proof by hand get a second spelling, as claims about
  integers have. The audit takes typed claims, not prefixes of names.
- [ ] **An edge around the model.** One library writes the model and the
  statements, another the search. AnTT terms are a type with one printer, so
  that a statement and a proof can't be mixed up. The build keeps the search
  from making a statement. WHY-VOX gives the number of lines that are left.
- [ ] **A term for the join of modules**, so that a kernel checks that the
  theorems of several modules add up.
- [ ] **One list of assumptions.** The report and the documents take what is
  assumed from one table. The definitions in the templates are locked like
  the scheduler's statements.
- [ ] **One table of what Vox reads.** Each form of OxCaml with the place
  that reads it, the words of its refusal and its test. The list for users
  and the tests of the refusals come from it, and a refusal outside the table
  breaks the build. The table states the rule that lets the model evaluate
  arguments in its own order: an argument can do nothing that shows.
- [ ] **A type for the small language** between the reader and the
  translation, with one printer and one decoder, in place of JSON built by
  hand. The reader's passes get names and say what each needs from the one
  before.
- [ ] **Failures with their own codes.** A mistake of Vox in the reader stops
  being `V201`, and a damaged folder, a failed audit and a wrong option stop
  being `V301`.
- [ ] **The program as data.** Hand the kernels the program as a value, with
  one interpreter in AnTT that says what it means. Start with the functions
  on integers. The translation is then a printer, and the meaning of OxCaml
  is one file to review. The same data can go to a second prover.
- [ ] **Less riding on AnTT.** Build both kernels from source at the pinned
  revision in the release, and compare with the digests. Ask its authors for
  the proof about the second kernel. Check each statement in Lean as well
  where the program is data.

**Done when** each box has its test, and a mistake planted in a template, in
the folder of results and in a statement is caught in the tests.

## 6. Review where people already look

**Why.** The decisions that need a person belong in the pull request. Today
CI can only fail, and the reviewer opens VS Code.

- [ ] `vox review --since REVISION`. For each rule that changed: the old
  text, the new text, and an input that the old rule refuses and the new one
  allows, or a proof that there is none. For each function whose code
  changed: a proof that it returns what the old version returned, or an input
  where they differ. This needs no rule at all.
- [ ] A recipe for CI that puts this into the pull request.
- [ ] Protect named assertions and rules in CI. Report the counts too.
  A gain elsewhere must never cancel the loss of a required case.

**Done when** the Guide's wrong fare shows up in a pull request as "the rule
now allows 0, and the old one didn't", with no editor.

## 7. A protocol for agents

**Why.** The plan is that an agent does the tedious part. Vox gives it text
that was written for people.

- [ ] `verdicts` is the documented format for agents: each input as data, the
  standing of each rule, what is missing, and the next step.
- [ ] One command takes a helping property and answers: it holds, it is false
  for these inputs, it is open at this place, or the budget ran out. Several
  candidates run on several cores.
- [ ] A page for coding agents: the OxCaml that Vox reads, how to keep the
  part that needs a proof inside it, how to write a rule that says something,
  and what to do with each code. It ships with Vox.

**Done when** the measurement of item 3 with agents uses nothing else.

## 8. More of OxCaml, by need

**Why.** The reader should grow where real code needs it. Item 3 gives the
order. Until then these are guesses.

- [ ] Modes. Read `unique`, `local`, `portable` and `contended` from the
  typed program. A unique array can be changed in place and still be a value
  in the model. A portable function with contended data can't race, which
  replaces an assumption about callbacks.
- [ ] `try` and exceptions as results.
- [ ] Mutable records and arrays that don't leave their function.
- [ ] `Map` and `Set` as libraries with proved rules, in the way of Aurox.
- [ ] Functors, by proving each application.
- [ ] Floating point, only if the corpus asks for it.
- [ ] The open boxes of V68 and V69.

## 9. Documents that follow the program

- [ ] The tables of commands, options and codes in
  [vox/README.md](vox/README.md) are made from the program.
- [ ] `dev guide` runs every `vox` command that the Guide shows and compares
  the output.
- [ ] One word for each idea: *rule* for what an author writes, *property*
  for a rule that helps a proof, *claim* for what the kernels check, *law*
  for a fact about a library. A glossary says so, and the Guide follows.
- [ ] The Guide starts with the volume control and the command line, shows
  the first proof and the first counterexample as they are printed, and has
  what you trust at the front. New chapters: a good rule, what Vox can't
  read, work with a coding agent, CI in a project that exists.
- [ ] `VERIFIED_OXCAML.md` keeps the plan and the record. Its first picture
  of the architecture gives way to [DESIGN.md](DESIGN.md).

## 10. Tests and gates

- [ ] One target runs everything that a release needs, the test in VS Code
  and the install tests included. A configuration for CI is in the
  repository.
- [ ] The scripts of the larger runs, the generator of random programs and
  its saved programs move into the repository.
- [ ] The comparison with the compiled program tells one exception from
  another, uses larger inputs and fails when it made fewer calls than
  before. Its random programs have more than one file, with libraries,
  selections and names that are bound twice, and more types than `int` and
  `int list`. It runs with several seeds. The wrong proof of finding 1 was
  one such program away.
- [ ] The changes of meaning that no test notices, a quarter today, are each
  explained or caught.
- [ ] `V401` and `V501` have a test from the command line.
- [ ] Each recorded test of the translation has its source beside it, and a
  test reads the source again and compares. Today some 2,000 of them hold
  what an earlier reader said, without the program
  ([finding 33](DESIGN.md#found-after-the-review)).

## 11. Aurox as a package

- [ ] Its own scheduler file in place of a link into LeanOx, interfaces for
  `Histogram`, `Ordered` and `First`, `AUROX_MAX_DOMAINS`, and an opam file.
  It is the first voxie.

## 12. A repository of its own

- [ ] Vox apart from LeanOx: `lib/`, half of `AGENTS.md`, `GOAL.md`,
  `ARCHITECTURE.md` and the version file belong to LeanOx. This needs a
  decision about the history.

## What we don't plan

- To believe the answer of a solver. A solver may find a proof. The kernels
  check it.
- A second language for rules.
- Proofs about machine code, or about time and memory.
