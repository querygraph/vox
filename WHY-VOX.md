# Why Vox?

Agents write more and more of our code, and fewer people read it. Vox proves
things about OxCaml code for every input that its rules allow. Its sibling
[Rox](https://github.com/querygraph/rox) does the same for Rust, and is
learning more languages. People who have spent years on formal verification
ask us hard questions about this. Here are the questions, with our answers.
Where the answer is "not yet", it says so, and [the roadmap](ROADMAP.md) says
what we'll do about it.

In short: **agents write the code, Vox finds a proof or a counterexample, two
kernels check each proof, and people decide what must be true.**

## Isn't a proof derived from the code trivial?

It is, if the rule is derived from the code too. Such a rule says that the
code does what it does. No proof of it can find a mistake.

So the rule has to come from somewhere else: the requirement, the interface or
an older version you trust. Take the volume control from [the
Guide](GUIDE.md#verify-a-function-in-vs-code):

```ocaml
let correct n volume =
  if n < 0 then volume = 0
  else if n > 100 then volume = 100
  else volume = n

let nonnegative n = if n < 0 then 0 else n

let limit n =
  let level = nonnegative n in
  if level > 100 then 100 else level
[@@vox.ensures correct]
```

The rule `correct` never mentions `nonnegative`. Change the last 100 in
`limit` to 99, and Vox answers with the input 101.

Here the rule is as long as the code, which is common for a function this
small. What counts is that the two were written apart, so a mistake has to be
made twice in the same way to get through. For larger code the rule is much
shorter. [A compiler for mail filters](GUIDE.md#can-one-property-help-another)
has one rule of two lines: running the compiled steps gives the answer of the
filter.

What Vox derives from the code is a model of it and the routine steps of the
proof. That is the part nobody should have to write.

## Then what do I get without writing a rule?

A proof that nothing goes wrong on the way, for every input:

- No sum, difference or product leaves the range of an `int`, unless you
  [ask for wrapping](GUIDE.md#choose-what-happens-at-a-limit) at that place.
- No index is outside its array or string, and nothing is divided by zero.
- No `assert` fails, and no exception is raised.
- Every function that calls itself comes to an end.

You write nothing for that. A test tries the inputs somebody thought of. For
`let share cents guests = cents / guests`, Vox answers with `guests = 0`.

This isn't correctness. A function can read a valid position and still
[return the wrong item](GUIDE.md#did-i-read-the-right-item). Vox reports
`Safety only` in that case, so that nobody takes one for the other.

## Which rules are worth writing?

Those that are much shorter than the code, or that outlive it.

- **A property of the result.** "The list is in order" takes three lines and
  says nothing about how to sort. The Guide proves it for
  [a merge sort](GUIDE.md#prove-a-merge-sort) and
  [a quicksort](GUIDE.md#prove-a-quicksort).
- **Agreement with a simple version.** The fast loop returns
  [exactly what the plain one does](GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel),
  and the version that spares the stack returns
  [what the readable one does](GUIDE.md#does-the-fast-version-do-the-same).
  The plain one is the rule. When an agent rewrites a function, the version
  before the rewrite can be the rule.
- **Something that must never happen.** After
  [redaction](GUIDE.md#can-a-type-have-a-list-of-itself), no password is left
  at any depth of the data.

Even a modest rule gains value with time. It costs one reading. After that Vox
checks it again on every change, whoever makes the change.

## What can't a rule say?

A rule is an ordinary OxCaml function that returns a Boolean. Vox proves that
it returns `true` for every input. In the words of testing, it is a QCheck
property that is proved instead of tried on a hundred inputs. Any programmer
can read it and run it, and that sets its limits:

- It says "for every input". It can't say "there is a value such that",
  unless you write the function that finds the value.
- It says nothing about time, memory, files, logs or the order in which things
  happen. Vox reads code without such effects.
- About parallel code it says what the library promises: the result is the
  one that a single thread would compute, under every schedule.

A statement that needs more can be written and proved in AnTT, in a file next
to the code. Then a person has to read that statement.

## Isn't everything beyond that hard?

Often, yes. Loop invariants and properties of counts can take real work. Vox
tries a proof by itself and finds many, including the steps of an induction.
For others you add [a helping
property](GUIDE.md#can-one-property-help-another), or a proof in AnTT. Some
searches of ours run for hours and find nothing. Vox limits the size of a
proof and not yet the work of a search, so you have to stop such a run
yourself. Vox also doesn't read all of OxCaml (see below).

Three things have changed since verification got its reputation:

1. **An agent can do the tedious part.** It can try a hundred helping
   properties. It doesn't matter how it found one, because the kernels reject a
   wrong proof whoever wrote it.
2. **A helping property needs no approval.** A false one has no proof. A true
   one can't make wrong code pass. Only the rules that you promise to others
   need a person.
3. **You don't have to prove everything to gain something.** Vox works on
   [one function in an existing file](GUIDE.md#can-i-check-one-function-in-an-existing-file)
   and names the code that stays outside the proof.

We haven't measured how often an agent finds the missing property.

## What if the rule itself is wrong?

Then you have a proof of the wrong thing. No kernel can notice that. A person
has to. This is the strongest objection, and it applies to every verifier.
A rule can be wrong in three ways, and Vox doesn't help enough with any of
them yet:

- **It says too little.** The Guide has a sort whose rule only says that the
  result is in order. [A function that always returns the empty list would
  pass](GUIDE.md#sort-a-list). Our best sorts have the same weakness in a
  smaller form. The merge sort is proved to keep the order and the length, and
  the quicksort to keep the order and the set of elements. Neither is proved
  to return every element as often as it came in.
- **It allows no input.** If no input satisfies `[@@vox.requires]`, every
  promise about the result is true. Vox proves it and doesn't warn you.
- **It follows the code.** A rule that calls the function it describes proves
  nothing.

The test for all three is to break the code on purpose and see whether the
rule notices. The Guide does that by hand in every chapter.
[Vox should do it for you](ROADMAP.md#2-say-when-a-rule-says-too-little).

The objection also tells us where people should spend their attention. A rule
changes less often than its code, and reading it takes no knowledge of proofs.

## Nobody looks at code anymore. When does a person have to look?

Almost never at a proof. A person is needed for five decisions:

1. **A function that others rely on gets its first rule.** Is this what we
   mean? An agent can propose the rule. It shouldn't be the one who approves
   it.
2. **An approved rule changes.** This is the change to watch, because the
   easiest way to make a proof pass is to weaken the rule.
3. **There is a counterexample, and it isn't clear who is right.** For 101, is
   the answer 99 a bug, or did we mean something else?
4. **Something important stays unproved**, or code that was checked is taken
   out of the check.
5. **A proof rests on something new**: a statement in AnTT that somebody wrote
   by hand, or an assumption that the report lists.

If the code changes and the rules don't, Vox looks for the proofs again and
nobody has to look. When it doesn't find one, somebody has to help it, and we
don't know yet how often that happens. Proofs written by hand in AnTT break
more easily. Some needed changes from Vox 0.7.2 to 0.8.0.

## Can an agent just weaken the rule?

It can edit the rule. Whether you notice depends on what your build checks.
You keep a file with the digest of each rule that a person approved, and CI
compares:

```sh
vox check . --approved vox-approvals.json --strict
```

[In the Guide's example](GUIDE.md#make-the-wrong-price-provable) somebody
changes a fare from 250 to 0 and loosens the rule to "at most 250". The proof
passes. The approval doesn't: Vox stops with `V306`. It does the same when the
rule or its function is gone.

Without `--strict`, two ways around it are open. We tried both, and both
work. The option comes with the release after Vox 0.8.1:

- **A new rule needs no approval.** Vox compares the rules that the file
  names. A function that gets a rule that nobody approved passes, so a new
  function with a weak rule does.
- **Code can leave the check.** Move the function to a new file, leave the old
  file where it was and take it off the project's list. Vox then counts the
  approved rule as "not checked" and reports success.

With `--strict` both stop with `V306`: every rule that the check finds has to
be in the file, and the project has to check every file that it names. The
message for a new rule gives the line to add, once a person has read the
rule. Both are [tests](examples/fares/test.t) now. Without the option the
report still says what it didn't compare, in the lines `Rules that
vox-approvals.json doesn't have` and `Approved rules of files outside this
check`.

One part stays yours. Protect the approvals file and the CI settings as you
protect the right to merge, so that a change to them needs a person. Vox never
writes that file.

## Do I have to use VS Code?

No, with one exception. The extension is good for learning, for looking into a
counterexample and for approving a rule. Everyday checks run on the command
line and in CI, where agents work too.

The exception is the approvals file. Today the extension keeps your approvals
and writes the file when you export them. Without it you add each line by
hand. `vox check --approved FILE --strict` prints the line for a rule that the
file doesn't have, and the new digest for a rule that changed.

We think the decisions above belong in the pull request: the rule as text, an
example, and for a change the input where the old and new rule differ. **That
part isn't built yet.** Today CI reports the error, and you read the rule in
VS Code or in the text that `--review` prints. The file holds digests, so its
diff doesn't show what changed in a rule.

## Why not just write more tests?

Keep your tests. They run the real program with its real compiler, files and
network, which a proof doesn't. A proof covers every input that its rule
allows, which tests can't. Vox connects the two: a counterexample is an input
that you can put into a test, and `vox diagnose --run` runs the compiled
function on it.

An agent that writes both the code and its tests can make the same mistake
twice. It can do that with a rule as well. That's why a person approves the
rule.

## Hasn't this been tried for decades?

Yes, and much of it works. Dafny, Why3, Frama-C, Verus and Creusot turn a
program and its specification into formulas for an SMT solver. For OCaml there
are Gospel, a language for specifications, Cameleer, which proves OCaml code
through Why3, and Ortac, which checks specifications while the program runs.
coq-of-ocaml translates OCaml to Rocq, where people write the proofs. Kani and
CBMC check all inputs as far as a bound on loops and sizes.

What Vox does differently:

- **The rule is a function in the language you already write.** There is no
  second language to learn, and every rule can be run.
- **No answer of a solver is trusted.** Vox's own search and its arithmetic
  solver write proofs, and two kernels check them. A mistake in the search
  loses a proof and can't make one.
- **A failure comes back as an input**, where Vox finds one, and not only as
  "couldn't prove this".
- **The model comes from the compilation that made the program you ship**, not
  from a second reading of the source.
- **Each function gets its own verdict**, and CI holds a rule that a person
  approved.
- **Parallel code** is checked against a library whose promise holds for every
  schedule.

What it does worse:

- An SMT solver proves far more arithmetic by itself than Vox's search does.
- A rule can't say "there is", and the specifications of the other tools can.
- Vox is young. Its examples are small, and nobody outside our group has used
  it on a large program.

## What do I have to trust?

More than the kernels. This is the whole list.

- **The translation.** About 5,800 lines of OxCaml read the compiler's typed
  program. About 17,500 more lines and 3,000 lines of AnTT write the model,
  the statements and the proofs. The proofs needn't be trusted. The model and
  the statements must be right, and the code doesn't keep them apart from the
  rest yet. By our count they are about 7,700 of those lines. There is no
  written semantics of OxCaml to compare with. Vox compares instead: its
  reading of the typed program with the compiled program on many inputs, and
  two of its own readings with each other. Nothing yet runs the model itself
  on those inputs. A mistake here is a wrong proof, and we found one while we
  wrote this page. Vox 0.8.0 can prove something about a constant of a
  library after the library has given that name another value. Both kernels
  checked the proof, because what they got wasn't the program.
  [It is fixed](DESIGN.md#a-wrong-proof).
- **The OxCaml compiler and runtime.** Vox proves nothing about machine code.
- **The kernels.** AnTT is a research preview, and its authors say that they
  don't maintain it. Both kernels were days old at the revision that Vox pins.
  The main one has about 17,000 lines. The second one has a proof that it
  accepts no false statement without axioms. That proof isn't published, and
  the two kernels have a common origin. Vox takes the two programs by their
  digest and doesn't build them from source.
- **That memory is finite.** A count of the elements of a list can't
  overflow, because a list that long doesn't fit into memory. Vox uses this
  in the model. The theorem and the report don't say so.
- **How modules join.** Each module has its own theorems. That they add up to
  one statement about the whole program follows from how Vox builds them. No
  kernel checks that step.
- **The folder with earlier results.** Vox keeps results in `_build/vox` of
  your project and uses them again without running the kernels. Whoever can
  write there can put a result in. We tried it: with a folder prepared by
  hand, Vox reported a function that divides by zero as safe. Start CI with an
  empty folder.
- **Which kernels ran.** A released Vox brings its kernels and compares their
  digests. The settings `ANTT`, `ANTT_CORE`, `ANTT_BIN`, `ANTT_CONTAINER` and
  `ANTT_SSH`, in the environment or in `~/.config/vox/tools.json`, replace
  them with programs of your own, and the answer reads the same. Keep them
  out of CI.

What Vox does about the kernels: every run uses both, without axioms, holes or
native extensions. In the same run they have to refuse a type error, a hole
and an axiom. Vox reads back the statement that the kernels checked, so that a
proof of something else doesn't count. For functions on integers and arrays it
compares the whole statement with the one it expects. For functions on lists
and other data it compares the premises and only the outline of the
conclusion, and for a proof by hand the name of its goal.

A proof covers the model of the functions in its scope. It says nothing about
speed, the operating system or the code outside.

## If the translation is trusted, what do the kernels buy?

They take the search out of what you trust, and the search is the part that
changes every week. It guesses helping rules, invents laws about lists and
tries one induction after another. Any of that may be wrong, and still nothing
false gets through, because the kernels check each proof from the beginning.

The part that stays trusted says what an OxCaml program means. It changes
rarely, and it can be tested against the compiler. Keeping it small and apart
is [work we have to do](ROADMAP.md#5-trust-less).

## Why AnTT, and not Lean or Rocq?

For three reasons, and at a price.

- **It answers quickly after an edit.** On the two functions that we measured
  with both, AnTT took 0.8 seconds after a change to a proof and Lean 4.3.
  Lean was faster on a first run with one CPU.
- **Its kernels compute.** Most of Vox's proofs split the inputs into cases and
  let the kernel compute both sides.
- **It is the prover of Rattle**, so Rust and OxCaml code can be checked
  against the same definitions.

The price is the state of AnTT described above. If it has a hole that matters
here, we don't know it, and we haven't looked for one ourselves. Lean still
checks three facts about the scheduler. The reader, the model, the rules and
the approvals don't depend on AnTT. The part that writes proofs does, and
another prover would need a new one.

## Does it read real OCaml?

A part of it: integers, Booleans, characters, strings, tuples, records,
variants, options, lists and immutable arrays, with recursion, modules and
signatures, loops and references that stay inside a function, and the
parallel operations of Aurox. It doesn't read floating point, mutable records,
`try`, functors or objects, and nothing of `Hashtbl`, `Map`, `Set`, `Buffer`
or input and output. Vox stops at a construct that it can't read, names the
place and often says what to write instead. It never skips one silently.

This matters less for new code than it used to. The author is an agent, and
an agent can be told to keep the part that needs a proof inside what Vox
reads, and to put files and networks around it. For code that exists it
matters fully. There Vox checks [one function at a
time](GUIDE.md#can-i-check-one-function-in-an-existing-file) and lists what
stays outside. How much of the published OCaml code it can read, we haven't
counted.

## Should I really use it for all my code?

Run it on all your code. Don't expect it to prove all of it. For each function
you want to know which of these is true:

- It meets a rule that a person approved.
- It is safe, but nobody has said what it should return.
- There is a counterexample.
- Vox couldn't decide, or can't read it yet.

That list is useful from the first day, and more useful each time an agent
changes something. Then write rules where a mistake would be expensive: money,
permissions, privacy, data formats, shared libraries.

## How would you convince a skeptic?

With code we didn't write. Our examples show what can be done, not how often
it works. All of them are small, and all of them are our own. We owe you
these numbers, for published packages and with the failures included:

- How many functions can Vox read? How many does it prove safe with no help?
- How many real bugs does it find?
- How many lines of rules does a person read for 1,000 lines of code?
- How many proofs survive a rewrite that doesn't change what the code does?
- How long does a check take, and how often does the search give up?

We haven't measured this yet. [It comes
next](ROADMAP.md#3-measure-on-code-we-didnt-write), after the two ways around
an approval are closed. If the numbers are bad, the skeptics are right about
today's Vox, and we'll know what to work on.
