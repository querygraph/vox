# Vox 0.7.1, Verified OxCaml in VS Code

![Aurox leaps over the Golden Gate as three friends look on](../../../cover/vox-headboard.png)

Vox now lives in VS Code. Open an OxCaml file, click **Verify** above a function, and see which rule it keeps or which input breaks it.

I recorded the whole thing, starting from a new Mac.

<iframe width="560" height="315" src="https://www.youtube.com/embed/Qob4Z0yWqVM" title="Vox 0.7.1, Verified OxCaml in VS Code from Scratch" frameborder="0" allow="accelerometer; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe>

[Watch it on YouTube](https://youtu.be/Qob4Z0yWqVM). It takes less than six minutes, with captions.

My last post here was about 0.6.0. The extension first shipped in 0.7.0. [Vox 0.7.1](https://github.com/querygraph/vox/releases/tag/v0.7.1) adds a way to notice when somebody changes the rule itself. This post covers both.

## One file to install

[Download the VSIX](https://querygraph.github.io/vox/). It carries the Vox command, a private Python and the AnTT checker image. AnTT is the proof assistant from Rattle, and you don't have to build either one.

You bring an OxCaml 5.4.0+ox switch and a running Docker. It works on Intel Macs, on Apple Silicon with Docker's x86-64 emulation, and on Linux x86-64 with glibc. The [download page](https://querygraph.github.io/vox/#mac) has the commands for a new Mac.

In VS Code choose **Extensions: Install from VSIX…**, open a folder you trust and run **Vox: Check Setup**. Vox compiles a small object on your machine, and both AnTT kernels check a sample. Then you know the tools work before you wonder about your own code.

## Click Verify

Three notes mention espresso. The newest one is private. A public reader asks for the first match. What should the search give back?

Choose **Vox: Open TypeSec Policy** and you get an editable copy of this file.

```ocaml
type answer = Suppress | Redact | Reveal

let disclosure within report =
  if within then Reveal
  else if report then Redact
  else Suppress

let correct within answer =
  match within, answer with
  | true, Reveal -> true
  | false, Suppress -> true
  | _ -> false

let search within =
  disclosure within false
[@@vox.ensures correct]
```

`within` says whether the reader has permission. `correct` is the rule I want. Without permission, the only good answer is `Suppress`. Even a redacted stub tells the reader that a hidden note matched.

Click **Verify search**. The Vox view says that `search` ensures `correct` and lists the functions it checked. It also names the code outside the proof, so a green result can't quietly stand for the whole file.

Now change the last `false` to `true` and verify again. You don't have to save. Vox checks the text in the editor.

![Vox marks search in VS Code and reports V302 in the Problems panel](../../book/screens/search-failure.png)

The program still compiles. The contract fails, and the Problems panel points at the case called `search false`. A reader without permission would get the stub.

## What else can it do?

- **Read the proof.** **Vox: Open Generated AnTT** opens it beside your code. You wrote OxCaml. Vox wrote the proof, and two kernels checked it.
- **Find a bad input.** Run **Vox: Open Volume Example** and change its last 100 to 99. Vox reports input 101, where the answer should have been 100.
- **Skip work you've already done.** Change only the code that calls a verified function. Vox compiles the file again and reuses the proof if the generated AnTT is identical.
- **Run a larger program.** **Vox: Run TypeSec Demo** builds eleven native examples, checks 82 claims about the policy and search, and shows two broken edits that Vox rejects.
- **Leave the editor.** The same download [installs the command line](https://querygraph.github.io/vox/#cli).

Verification never runs your program. It works on local tools, and the checker runs in a container with no network.

## What if somebody changes the rule?

This is the new part in 0.7.1, and it starts with an uncomfortable experiment.

Take the broken version, the one that returns a stub. Leave it broken. Instead, change the `Suppress` line in `correct` to this one.

```ocaml
  | false, Redact -> true
```

Verify. **It passes.** The program leaks the existence of a hidden note, the proof is valid, and the rule is still called `correct`. Vox proved exactly what the file asks for.

A proof can't tell you that the question changed. So write down which question you approved. [Install the command](https://querygraph.github.io/vox/#cli) from the same download, save the original file as `privacy.ml` and run

```sh
vox check privacy.ml --only search --summary --review Privacy.search
```

Vox lists the predicates and types behind the promise and prints a digest of their definitions. Read them. If that's the rule you want, keep the digest in your build script.

```sh
vox check privacy.ml --only search --summary \
  --review Privacy.search=e00d6885b1d1c9a4f92177ccb12413a2ef04cdda492bbdf16eeae0725194d98d
```

Run that on the version that leaks.

```text
privacy.ml:14:1: V306 changed contract for Privacy.search.
Inspect the predicates with --review Privacy.search
```

You can rewrite the algorithm, move a definition or edit a comment, and the digest stays the same. Change what the rule says and somebody has to look at it again. If you rewrite a rule as a different expression with the same meaning, Vox asks for a review too. It compares definitions. It doesn't decide whether they are equivalent, or whether they are wise.

For now `--review` is a command. The extension includes it but has no button for it yet.

0.7.1 also fixes a small annoyance. When a Vox attribute is in the wrong place in an `.mli` file, the error now points to that file.

## What does the proof leave out?

Vox checks [a subset of OxCaml](https://github.com/querygraph/vox/blob/v0.7.1/vox/README.md#supported-programs). We trust its translation to AnTT, the OxCaml compiler and the runtime. In the TypeSec demo, the vault still supplies the ranking, the clearance and the facts about each note. Vox shows what the search does with them.

## Try it

[Download Vox 0.7.1](https://querygraph.github.io/vox/), then follow [TypeSec from scratch](https://firstpair.org/read/vox/#typesec-from-scratch) in The Vox Guide. The Guide also shows [the same trick with a ticket price](https://firstpair.org/read/vox/#has-the-promise-itself-changed), where an adult rides for free and the proof stays green.

Then try it on a rule of your own. Who would notice if it changed?
