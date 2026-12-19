# Vox 0.3.0 and the error after the second match

![Aurox leaps over the Golden Gate as three friends look on](../../../cover/vox-headboard.png)

You ask for two matches. A worker finds both. Can it stop?

Try the [nine-record search](https://github.com/querygraph/vox/blob/v0.3.0/examples/vox/prefix.ml) in Vox. Imagine three workers each taking one line.

```text
A  B  B  C
D  E  F  G
H
```

A is hidden. Both occurrences of B count. The first worker has your answer before it reaches C.

Now damage C and D. The second worker sees D immediately. The first has to get past three good records to find C. Which failure should you hear about?

[Vox 0.3.0](https://github.com/querygraph/vox/releases/tag/v0.3.0) reports C. It has the smaller input position. You can make the first worker as slow as you like. You can even ask for zero results. The program still reports C.

Here is what the example prints when you ask twice and then repair the records and reuse the same workers.

```text
limit 2 failed on C
limit 0 failed on C
B, B
```

## What the worker can forget

We want a parallel search to give the same answer as reading the records in order and taking the first two matches. That leaves room for a useful distinction. After the second match, a worker can **stop saving matches**. It still has to **look for errors**.

Suppose C turns out to be a perfectly good match. It already has two matches ahead of it in its own range. Whatever happened in earlier ranges can only push C further down the list. C can never occupy one of the two places.

That argument works for any limit. Each worker keeps up to that many matches per range and records its first failure. Once the workers have joined, the coordinator visits the ranges in input order. There is no race to claim the last place.

In OxCaml the call looks like this.

```ocaml
Aurox.Ordered.filter_map ~pool ~jobs:3 ~grain:4 ~limit:2 read rows
```

The contract asks for a deterministic reader with no observable side effects beyond its result or exception. Sending an email each time you see a match would be a different program.

## What that bought us

In a [paired experiment](https://github.com/querygraph/vox/blob/v0.3.0/VOX_BENCHMARKS.md#v6-ordered-search), we asked eight workers for the first eight hits in a sparse ranking of 131,072 rows. We gave them 512 rows at a time. That makes 256 ranges. Even if every range fills up, there are only 2,048 hits to retain.

Allocation per search fell from **4,134.5 KiB to 64.7 KiB** on both machines. We timed batches of 16 searches against the 0.2.0 implementation, including starting and stopping the pool. The median paired elapsed time was 8.6% of the old time on the Mac and 17.3% in the Linux VM.

Try making each range one row long. There is nothing left to share. In a repeat with 24 pairs the new search took 3.0% longer on the Mac and 2.4% longer on Linux. Some dense searches also used more peak memory. The shape of the question matters.

## A secret in a cup of espresso

The [TypeSec agent](https://firstpair.org/read/typesec/#does-a-hidden-match-take-a-place) remembers two public notes about espresso, B and C. B is newer. Ask for the most recent match and you get B.

Now someone adds a newer internal note, A. Ask again as a public reader.

If we take one result and *then* apply the access rule, we return an empty list. You have just learned something about A. A redacted stub would tell you even more. You know which word you searched for.

TypeSec can show a stub in a general listing. In a text search it suppresses the hidden match before counting places. You still get B. An internal reader gets A.

The vault gives the workers a frozen ranking of identifiers, labels and eligibility facts. The text stays in the vault. The vault checks the selected occurrences again before releasing their contents. That second check can catch a request for A. How could it tell that a worker quietly dropped B?

[Two proofs](https://github.com/querygraph/vox/blob/v0.3.0/vox/proofs/SourceRecall.antt) answer slightly different questions. `source_recall` says the search returns exactly the first eligible occurrences up to the limit. That rules out quietly dropping B. `source_hidden` says you can insert any number of inaccessible occurrences, keeping the original records in order, and get the same answer for every limit. The two searches can even run on different schedules.

The second proof goes through a sequential search. First connect the parallel answer on the old ranking to its sequential answer. Show that the insertions leave the sequential answer alone. Then follow the same connection backwards on the new ranking. The vault still owns the ranking, permissions, clock and audit log. The theorem says nothing about timing.

## A mistake you can try

With the [OxCaml tools installed](https://firstpair.org/read/vox/#build-and-run-vox), try this in a fresh checkout.

```sh
git clone --branch v0.3.0 https://github.com/querygraph/vox.git
cd vox
export PATH="$PWD/aurox:$PATH"
vox explain source_hidden
```

Now change one argument on the way into the checker. Your files stay untouched.

```sh
file=examples/typesec/recall.ml
sed 's/disclosure within false/disclosure within true/' "$file" |
  vox diagnose "$file" --stdin
```

Vox points to line 20 and reports `V104`. With an internal record and a public reader it expected `Suppress` and saw `Redact`. Both branches currently discard the record. A test that compares only the returned IDs would pass.

[Vermod](https://firstpair.org/read/vermod/#one-rule-in-two-programs) gives us two ways to check the policy. On the Lean path, slean and LeanOx check the definitions used to generate Rust and OxCaml. On the other path, Rattle and Vox check native code against a common specification written in AnTT. Vox also inspects the arguments and branches in the OxCaml caller. Both paths agree on all 52 policy cases.

## Who writes the proof?

In the [first project in the Vox Guide](https://firstpair.org/read/vox/#getting-started-from-a-blank-directory), there is one seat left in a class. You write the admission decision in OxCaml. In `Spec.antt` you independently state that an invitation must exist and must still be valid. In `Law.antt` you prove that a person without an invitation can never take the seat.

```antt
law : (expired : Bool) → keep false expired ≡ false
law expired = agrees false expired
```

Where did `agrees` come from? Vox reads the typed match from the compiler, writes the four cases that connect it to your rule and assembles `Lib.antt`. You supply the last line above. Two AnTT kernels check the proof. Change one entry in the OxCaml decision and see which case fails.

That exercise and the TypeSec AnTT proof run without Lean. A full check of the Vox repository also uses Lean for three scheduler arithmetic facts. The native agent needs no prover.

[Start with the empty directory](https://firstpair.org/read/vox/#getting-started-from-a-blank-directory), or [run the two agents](https://firstpair.org/read/vox/#run-the-two-agents). When you get to the example with C and D, change the number of workers. Change the range size. Predict all three lines before you run it again.
