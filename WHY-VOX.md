# Why Vox?

Agents write more and more of our code, and fewer people read it. Vox checks
OxCaml code for every input its rules allow. Its sibling
[Rox](https://github.com/querygraph/rox) does the same for Rust, and is
learning more languages. People who have spent years on formal verification
ask us hard questions about this. Here are the questions, with our answers.

In short: **agents write the code and the proofs, small kernels check the
proofs, and people decide what must be true.**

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
`limit` to 99, and Vox answers with the input 101. This example is small on
purpose. The separation between rule and code is what matters, and it stays
the same for a sort or a search tree.

What Vox derives from the code is a model of it and the routine steps of the
proof. That is the part nobody should have to write.

## Then what do I get without writing a rule?

Safety. Vox checks that an index is inside its array and that machine
arithmetic doesn't overflow where that matters, for every input. You don't
have to write anything for that. A test tries the inputs somebody thought of.

Safety isn't correctness. A function can read a valid position and still
[return the wrong item](GUIDE.md#did-i-read-the-right-item). Vox reports

`Safety only` in that case, so that nobody takes one for the other.

## Which rules are worth writing?

Those that are much shorter than the code, or that outlive it.

- **A property of the result.** "The list is sorted and has the same elements"
  fits in a line and says nothing about how to sort. It covers
  [a merge sort](GUIDE.md#prove-a-merge-sort) and
  [a quicksort](GUIDE.md#prove-a-quicksort) alike.
- **Agreement with a simple version.** The fast loop returns
  [exactly what the plain one does](GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel).
  The plain one is the rule.
- **Something that must never happen.** A public search
  [must not reveal a hidden note](GUIDE.md#write-the-search-rule-yourself), not even
  that it exists.

Even a modest rule gains value with time. It costs one reading. After that it
holds through every rewrite, by a person or an agent.

## Isn't everything beyond that hard?

Often, yes. Loop invariants, linked structures, concurrency and laws about
counts can take real work. Vox tries a proof by itself and finds many,
including the steps of an induction. For others you add [a helping
property](GUIDE.md#can-one-property-help-another), or a proof in AnTT in a
separate file. Some searches of ours run for hours and find nothing. Vox also
doesn't read all of OxCaml yet, and it says so when it meets a construct it
can't translate.

Two things have changed since verification got its reputation:

1. **An agent can do the tedious part.** It can try a hundred helping
   properties. It doesn't matter how it found one, because the kernels reject a
   wrong proof whoever wrote it.
2. **You don't have to prove everything to gain something.** Vox works on
   [one function in an existing file](GUIDE.md#can-i-check-one-function-in-an-existing-file)
   and names the code that stays outside the proof.

## What if the rule itself is wrong?

Then you have a proof of the wrong thing. The guide has a sort whose rule only
says that the result is sorted. [A function that always returns the empty list
would pass](GUIDE.md#sort-a-list). No kernel can notice that. A person has
to.

This is the strongest objection, and it applies to every verifier. It also
tells us where people should spend their attention. A rule is usually shorter
than its code, it changes less often, and reading it takes no knowledge of
proofs.

## Nobody looks at code anymore. When does a person have to look?

Almost never at a proof. A person is needed for four decisions:

1. **An important function gets its first rule.** Is this what we mean? An agent can
   propose the rule. It shouldn't be the one who approves it.
2. **An approved rule changes.** This is the change to watch, because the easiest way
   to make a proof pass is to weaken the rule.
3. **There is a counterexample, and it isn't clear who is right.** For 101, is the
   answer 99 a bug, or did we mean something else?
4. **Something important stays unproved**, or now rests on a new assumption.

If the code changes and the rules don't, Vox checks the proofs again and
nobody has to look. If a proof breaks, the agent repairs it.

## Can an agent just weaken the rule?

It can edit the rule, but it can't do so unnoticed if your build checks
approvals. Vox keeps a digest of each rule you approved in a file next to the
code. CI compares them:

```sh
vox check . --approved vox-approvals.json
```

[In the Guide's example](GUIDE.md#make-the-wrong-price-provable) somebody
changes a fare from 250 to 0 and loosens the rule to "at most 250". The proof
passes. The approval doesn't: Vox stops with

`V306`. Vox never writes the approval file by itself. Protect that file and the
CI settings as you protect the right to merge, so that a change to them needs
a person.

## Do I have to use VS Code?

No. The extension is good for learning, for looking into a counterexample and
for approving a rule. Everyday checks run on the command line and in CI, where
agents work too.

We think the decisions above belong in the pull request: the rule in a plain
sentence, an example, and for a change the input where the old and new rule
differ. **That part isn't built yet.** Today CI reports the error, and you
review the rule in VS Code or in the text that `vox check --review` prints.

## Why not just write more tests?

Keep your tests. They run the real program with its real compiler, files and
network, which a proof doesn't. A proof covers every input its rule allows,
which tests can't. Vox connects the two: it gives you a counterexample as a
call that you can paste into a test.

An agent that writes both the code and its tests can make the same mistake
twice. It can do that with a rule as well. That's why a person approves the
rule.

## What do I have to trust?

The OxCaml compiler, Vox's translation from typed code into its model, the
proof kernels and the runtime. Two AnTT kernels check each proof, and Vox
accepts no extra axioms. The translation is the part we would ask a skeptic to
look at first. Everything we assume is in [the architecture
notes](ARCHITECTURE.md#vox).

A proof covers the model of the functions in its scope. It says nothing about
speed, the operating system or the code outside.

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
it works. We owe you these numbers, for popular packages and with the failures
included:

- How many functions does Vox prove safe with no help? How many can't it read?
- How many real bugs does it find?
- How many lines of rules does a person read for 1,000 lines of code?
- How many proofs survive a rewrite without repair?

We haven't measured this yet. If the numbers are bad, the skeptics are right
about today's Vox, and we'll know what to work on.

