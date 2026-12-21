# Vox 0.6.0 and the pixel that jumped a row

![Aurox leaps over the Golden Gate as three friends look on](../../../cover/vox-headboard.png)

The last pixel on the first line of my image thinks it lives on the second line.

I know exactly which pixel it is. I also have a proof about every pixel in every image with a positive width. How can both of those things be true?

[Vox 0.6.0](https://github.com/querygraph/vox/releases/tag/v0.6.0) checks OxCaml programs with AnTT, the proof assistant from Rattle. For this one I want to see how far I can get writing the kind of OxCaml I'd write anyway, including an ordinary `assert`.

## Eight pixels, three per row

Number the rows from zero. Leave the last one short.

```text
position   0 1 2 | 3 4 5 | 6 7
wanted     0 0 0 | 1 1 1 | 2 2
mine       0 0 1 | 1 1 2 | 2 2
```

Here is my `rows.ml`.

```ocaml
let positive width (_ : int iarray) = width > 0

let number_rows width (image : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length image)
    (fun i ->
       let row = (i + 1) / width in
       assert (0 <= row);
       row)
```

`Iarray` is an immutable array. The worker gets a position and returns a row number. The library decides who does the work. I asked for up to eight domains, including the caller, taking 256 positions at a time. The eight pixels above would fit in the first piece, so I can already reproduce my bug on one domain.

There's a division. Whose job is it to keep the width positive? I want the caller to do it. Here is the entire interface, `rows.mli`.

```ocaml
val positive : int -> int iarray -> bool

val number_rows : int -> int iarray -> int iarray
  [@@vox.requires positive]
```

With [Vox and AnTT installed](https://firstpair.org/read/vox/#build-and-run-vox), put those files in an empty directory and run

```sh
vox check rows.ml
```

It passes. The assertion holds. Under the caller's promise we can divide, we can add one to a valid position in this array, and we always get a nonnegative row number.

**Row 1 is nonnegative.** It just happens to be the wrong row for pixel 2.

## Ask about the answer

Insert a function between `positive` and `number_rows` in `rows.ml`.

```ocaml
let numbered width (image : int iarray) i row =
  0 < width && 0 <= i && i < Iarray.length image &&
  row = i / width
```

The last two arguments are the position and the answer at that position. I want the rule to hold for every answer, including the last one in a short row. Here's the new `rows.mli`.

```ocaml
val positive : int -> int iarray -> bool
val numbered : int -> int iarray -> int -> int -> bool

val number_rows : int -> int iarray -> int iarray
  [@@vox.requires positive]
  [@@vox.ensures_each numbered]
```

Run the same check. This time it fails. The diagnostic gives me a smaller picture than mine. One pixel wide. Two pixels tall.

```text
width = 1
image = [: 0; 0 :]
position = 1
```

Vox found that input from the model. To try it on the real program, I can explicitly ask Vox to compile and run my code. Only do this with code you trust.

```sh
vox diagnose --module rows.ml --run
```

The worker returns 2. The predicate returns `false`. The second pixel of a two-pixel image has managed to start a third row.

I had counted the pixels up to and including this one. I needed the number before it. Replace the line that computes `row`.

```ocaml
       let row = i / width in
```

```sh
vox check rows.ml
vox model rows.ml --goal number_rows
```

The first command reports three claims about my module and twelve about the scheduler. Two AnTT kernels checked them without axioms. The second command lets me read the obligation I just met.

## Didn't I write the division twice?

I did. If I put the same mistake in both places, a proof can faithfully preserve it.

So we wrote [a separate test](https://github.com/querygraph/vox/blob/v0.6.0/examples/rows/tests/native.ml). It computes the expected row without division. Walk along the image, counting columns. Each time the count reaches the width, reset the column and go down a line. Compare every row number with the answer from the workers.

That small test is easy to read. It checks what we meant on real examples. The proof tells us that the worker meets our stated rule at every valid position, including positions we never tested.

## A Rust program and an OxCaml program

I borrowed the problem from [Rattle's parallel chunks example](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/examples/chunks/src/lib.rt#L54-L64). That program splits a mutable slice at row boundaries. It fills a whole row with a number. Its contract asks for the quotient at every position.

Our worker knows nothing about row boundaries. A piece of work can start in the middle of a row. We use the length of an immutable input and produce a fresh immutable array. For the inputs these programs share, both contracts ask for the same row numbers. Rattle also accounts for changing the caller's storage in place. Each proof covers its own program.

[The full example](https://github.com/querygraph/vox/tree/v0.6.0/examples/rows) uses the row number to look up a color. Now an off-by-one error can turn into an invalid read. The worker takes the scheduling arguments from its caller and runs on a pool we can use again for the next image.

## Would I run this on eight domains?

For [262,144 pixels at width 641](https://github.com/querygraph/vox/blob/v0.6.0/benchmarks/programs/ROWS.md), a direct loop took 4.807 ms on our Mac. Starting a fresh group of eight domains, including the caller, took 9.969 ms. Both times are medians and include checking every answer. The parallel version allocated about 6 MiB extra to keep the results in order and report the earliest error. Each pixel only needs one division. I would run this loop directly.

What if we give each worker more to do? In [another exercise](https://github.com/querygraph/vox/blob/v0.6.0/benchmarks/programs/GUARDS.md) a worker searches a queue until it finds the first job ready to run. Across 1,024 queues, eight domains on the same Mac ran the search 3.82 times as fast as the direct loop. In a busy Linux guest, the direct loop won. I want to be able to choose the schedule on the machine that will run the code and keep the same rule about the answer.

## Who wrote the proofs?

I wrote the assertion, the caller's promise and the rule for a pixel, all in OxCaml. Vox read the typed program, wrote down the obligations in AnTT and constructed proofs. If I want a different argument, I can [take over a proof](https://firstpair.org/read/vox/#ask-vox-for-the-individual-cases) in a companion `.antt` file.

These commands use no Lean. The full repository check also uses Lean for three scheduler facts. Neither prover runs in the native program. Vox checks [a subset of OxCaml](https://github.com/querygraph/vox/blob/v0.6.0/vox/README.md#supported-programs). We trust the translation, compiler and runtime. Ordinary callers outside Vox still have to honor the precondition.

## What did we prove in the rest of the project?

Run `vox check . --summary` on the [workbook](https://firstpair.org/read/vox/#which-functions-have-proofs). Across 44 modules, 161 of 201 functions had a claim of their own. Vox lists the other 40 by name. Some are helpers that a proof already uses. The interesting question is whether a caller relies on something about one of those helpers that nobody has written down.

We counted something else. To check those 44 modules, our first version built the program that reads OxCaml’s typed trees 44 times. Now it builds it once. The two AnTT kernels still check all 44 modules. In [four paired trials](https://github.com/querygraph/vox/blob/v0.6.0/benchmarks/programs/PREPARATION.md), sharing that setup cut the time for a fresh check by 17% on a Mac and 13% on a Linux VM at the median.

## Try it

With [the tools configured](https://firstpair.org/read/vox/#configure-antt-once), start in a fresh directory.

```sh
git clone --branch v0.6.0 https://github.com/querygraph/vox.git
cd vox
export PATH="$PWD/aurox:$PATH"
vox check examples/rows/rows.ml
```

[The Vox Guide](https://firstpair.org/read/vox/) starts with [a two-line counter](https://firstpair.org/read/vox/#getting-started-from-a-blank-directory). You can [follow the row numbers into the color table](https://firstpair.org/read/vox/#which-row-contains-this-pixel), [check a TypeSec query](https://firstpair.org/read/vox/#run-the-two-agents) or [take the EPUB with you](https://firstpair.org/vox/epub/).

One last experiment. In the little example we built, keep the corrected division and change `width > 0` to `width >= 0`. A picture with no pixels has no divisions to perform. How many pixels does Vox need to show you the problem?
