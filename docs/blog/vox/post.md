# Vox 0.4.0 and the verified counter that stood still

![Aurox leaps over the Golden Gate as three friends look on](../../../cover/vox-headboard.png)

My counter has two proofs. The display says 41. I press the button.

**41.**

One more time.

**41.**

Here is the whole of `counter.ml`.

```ocaml
let advance i = if i < max_int then i else i
let forward i = i <= advance i [@@vox.check]
```

[Vox 0.4.0 is out](https://github.com/querygraph/vox/releases/tag/v0.4.0). You can now use AnTT, the proof assistant from Rattle, to verify your own OxCaml files. I can open an empty directory, write those two lines and ask for a proof.

```sh
vox check counter.ml
```

Vox checks that `advance` can't overflow. Easy. There's no arithmetic left to do. The little `[@@vox.check]` asks it to prove that `forward` is true for every machine integer. The number on the display can never go backwards. That's true too.

## What should happen on a button press?

Below the largest machine integer, one press should add exactly one. Append this to the file.

```ocaml
let moves i = i = max_int || advance i = i + 1
[@@vox.check]
```

```sh
vox check counter.ml
vox diagnose --module counter.ml --run
```

Now we get `V110`. Vox has found a counterexample. Start at zero, press the button and expect one. We get zero. The second command compiles our code and tries it. The property returns `false`. Use `--run` only with code you trust.

Replace the first line.

```ocaml
let advance i = if i < max_int then i + 1 else i
```

Run `vox check counter.ml` again. This time all three proofs go through. At `max_int`, the left side of `||` is true. OxCaml skips the addition on the right. The old proof earns its keep right here. If you can't go backwards and you're already at the largest number, what else can the display show?

## Who writes the proofs?

I wrote the program and two questions in OxCaml. The compiler resolved the names and supplied the types. Vox translated the relevant parts into AnTT, stated the obligations and wrote the proofs. Two AnTT kernels checked them.

To see the question Vox answered about `advance`, run

```sh
vox model counter.ml --goal advance
```

You can take that exact goal and supply a proof in `counter.antt`. Here's another reason to open a second file. What if I want to prove that an optimization is safe?

## Can I throw away a whole list?

I have a list of sensor readings. Some are missing. Function `f` fills the gaps. Function `g` turns each reading into a score.

Here are two ways of doing the job, from [the pipeline example](https://github.com/querygraph/vox/tree/v0.4.0/examples/pipeline).

```ocaml
let rec map f = function
  | [] -> []
  | x :: xs -> f x :: map f xs

let twice f g xs = map g (map f xs)

let once f g xs = map (fun x -> g (f x)) xs
```

In `twice` I allocate a list of the readings with all the gaps filled. Each reading goes into that list just to be taken out again. In `once` I can score each reading as soon as I have it.

The [interface](https://github.com/querygraph/vox/blob/v0.4.0/examples/pipeline/pipeline.mli) asks Vox to prove by induction that `map` preserves length. Suppose I exchange the first two readings before scoring them in `once`. I still have the right number of scores. The first one belongs to the second sensor.

What I want is the **same score at every position**. I put `[@@vox.law]` on `once` in the interface. Here is the whole of [`pipeline.antt`](https://github.com/querygraph/vox/blob/v0.4.0/examples/pipeline/pipeline.antt).

```antt
from Code use twice, once
from std.List use List, [], ◌∷◌
from std.Path use ◌≡◌, refl, ap

mod _ {A B C : Type 0} where
  law_once : (f : A → B) (g : B → C) (xs : List A) →
    once f g xs ≡ twice f g xs
  law_once f g [] = refl
  law_once f g (x ∷ xs) =
    ap (λ ys. g (f x) ∷ ys) (law_once f g xs)
```

Read the last three lines. On the empty list the two answers are the same by definition. That's `refl`. On a nonempty list, suppose we already have equal answers for the tail. Put the same score, `g (f x)`, in front of each answer. They are still equal. That's what `ap` does for us.

Look back up at `A B C`. Where did we say that a reading was a number? We didn't. We get the same law for a list of photographs, a decoder and a thumbnail maker.

There is a catch. The functions you pass in have to be pure, total and deterministic. Imagine that the decoder and the thumbnail maker each append a line to a log. With two passes every photo is decoded before the first thumbnail is made. The log can tell the programs apart. The caller is responsible for those conditions. Vox lists them in the report.

We [tried swapping those two readings](https://github.com/querygraph/vox/blob/v0.4.0/examples/pipeline/check.py). The length proof went through. AnTT rejected `law_once`.

## What was that list costing us?

We [measured both programs](https://github.com/querygraph/vox/blob/v0.4.0/benchmarks/programs/FUSION.md) on 1,024 lists of 256 readings each. Every fifth reading was missing. We used the same Aurox worker pool implementation for both programs and checked all 262,144 scores in each batch.

Removing the intermediate lists saved **6,250,496 bytes of allocation per batch** on both macOS and Linux. At eight domains on the Mac, median batch time fell from 0.929 to 0.732 milliseconds. In the busy Linux guest, either version usually finished sooner with a direct call than with eight domains.

The proof covers one list of any length. The parallel driver that distributes the lists and checks the scores is ordinary OxCaml. We also compiled the module directly. The native objects matched byte for byte.

## Try a module of your own

With [OxCaml and AnTT set up](https://firstpair.org/read/vox/#build-and-run-vox), you can run the example from the release.

```sh
git clone --branch v0.4.0 https://github.com/querygraph/vox.git
cd vox
export PATH="$PWD/aurox:$PATH"
vox check examples/pipeline/pipeline.ml
```

For a different kind of induction, [open the photo album](https://firstpair.org/read/vox/#ask-vox-for-the-individual-cases). Ask Vox to start a hand proof with one hole for each case.

```sh
vox model examples/album/album.ml --goal filled --split
```

Use an ordinary `.ml` file. Put a public contract in an optional `.mli`. Add an `.antt` file when you want to write a proof. With [a project file](https://firstpair.org/read/vox/#which-proofs-survive-an-edit), `vox check .` tells you which functions have proofs and what each one says.

These commands use no Lean. Checking the entire Vox repository also runs Lean on three scheduler facts. Neither prover travels with the native program. Vox supports [a subset of OxCaml](https://github.com/querygraph/vox/blob/v0.4.0/vox/README.md#supported-programs). We trust the compiler, the translation into AnTT and the runtime.

[The Vox Guide](https://firstpair.org/read/vox/) starts in a blank directory. You can [follow a parallel worker](https://firstpair.org/read/vox/#put-the-parallel-call-in-your-module), [run the TypeSec agents](https://firstpair.org/read/vox/#run-the-two-agents) or [take the book with you](https://firstpair.org/vox/epub/).

One last experiment with [the counter](https://firstpair.org/read/vox/#a-counter-that-stays-at-41). Start with the repaired version. Delete `forward`, keep `moves` and change `else i` to `else 0`. Run the check. Now put `forward` back.

Which input does Vox hand you this time?
