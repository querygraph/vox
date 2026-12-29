# Vox 0.8.0, Prove a Sort

![Aurox leaps over the Golden Gate as three friends look on](../../../cover/vox-headboard.png)

Here is a merge sort. It sorts letters by house number, and it has a mistake.

```ocaml
type letter = { house : int; urgent : bool }

(* Deal the letters into two piles. *)
let rec deal = function
  | [] -> [], []
  | letter :: rest -> let left, right = deal rest in letter :: right, left

let rec merge a b =
  match a, b with
  | [], letters | letters, [] -> letters
  | x :: more, y :: others ->
    if x.house <= y.house then x :: merge more b else y :: merge a others

let rec sort letters =
  match letters with
  | [] | [ _ ] -> letters
  | _ -> let left, right = deal letters in merge (sort left) right
```

It compiles, and it sorts any three letters correctly. Do you see it?

Vox 0.8.0 does. Add what you expect from a sort, in ordinary OxCaml.

```ocaml
let rec in_order = function
  | first :: (next :: _ as rest) -> first.house <= next.house && in_order rest
  | _ -> true

let sort_puts_in_order letters = in_order (sort letters) [@@vox.check]
```

Then ask.

```text
$ vox check route.ml
route.ml:23:34: V110 sort_puts_in_order with letters =
[{ house = 0; urgent = false }; { house = 0; urgent = false };
 { house = 0; urgent = false }; { house = -1; urgent = false }]
fails because the checked property returns false.
```

Four letters are the fewest that show it. Nobody sorted the right pile. Two letters there can be in the wrong order, and they stay that way.

## Repair it, and it's proved

Write `merge (sort left) (sort right)`. [The Guide](https://firstpair.org/read/vox/#prove-a-merge-sort) adds four short properties, for example that merging two sorted piles gives a sorted pile, and that no letter gets lost.

```text
Both AnTT kernels checked 12 claims without axioms.
```

That isn't a test with many lists. It holds for every list of letters. You write no proof and no hint about how the properties follow from each other. Vox finds that out and writes the proof in AnTT, the proof assistant from Rattle. Two kernels check it.

## Does it ever stop?

Take the case `[ _ ]` out of `sort`. One letter then goes into the left pile, and `sort` calls itself with that pile.

```text
route.ml:14:1: V110 sort with letters = [{ house = 0; urgent = false }]
never ends, because it calls itself with the same arguments again.
```

A merge sort is a good test here, because it calls itself on lists that are no part of the one it got. Vox has to discover that both piles are shorter. It does, and it does the same for [a quicksort](https://firstpair.org/read/vox/#prove-a-quicksort).

## What else is new?

- **Lists and trees.** Functions can call themselves or each other on lists, trees and integers, with the arithmetic inside checked for overflow.
- **More of the standard library.** `List.sort`, `List.find`, `List.assoc` and many others work directly. Vox knows that `List.sort` loses nothing.
- **More of OxCaml.** Loops with references, strings, characters and submodules work now.
- **Whole projects.** Vox proves each library once, then checks its callers against its interface.
- **Your team sees the rules you approved.** In 0.7.2 an approval stayed in your editor. Now you can export them to a file, and `vox check . --approved vox-approvals.json` holds a build to them.
- **It's faster.** A first check of eight examples took 8 to 11 seconds each with 0.7.2 on an Intel Mac. It takes 4 to 6.5 now.

Vox itself is one OxCaml program now. The private Python that came with 0.7.2 is gone, and the download is a third smaller.

## What does the proof leave out?

A sort that is in order and keeps the number of letters could still swap one letter for another. The properties above don't rule that out. You read what was promised, and decide if it's enough. The quicksort in the Guide says more: a number is in the result exactly when it was in the list.

Vox still checks a subset of OxCaml. Functors and floating-point numbers aren't in it, and neither is joining strings with `^`. We trust its translation to AnTT, the OxCaml compiler and the runtime.

## Try it

[Download Vox 0.8.0](https://querygraph.github.io/vox/). There is one package each for Apple silicon, Intel Macs and Linux, with the VS Code extension, the command and the checker inside. You bring an OxCaml 5.4.0+ox switch and a running Docker. The command was tested on all three. The extension was tried in VS Code on an Intel Mac only. [Tell us](https://github.com/querygraph/vox/issues) if something is off on yours.

New to Vox? [This video](https://youtu.be/Qob4Z0yWqVM) shows the setup and a first proof in under six minutes. It was recorded with 0.7.1, and the steps are the same.

Then try a function of yours that calls itself. Which input would you have forgotten?
