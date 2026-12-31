# The Vox Guide

## Which failure wins?

Twelve messages arrived in a queue. Message 5 is malformed. So is
message 11. On your laptop the importer always points to 5. On the
server, where several workers share the queue, a worker can reach 11
while another is still decoding 4.

Which message should the customer see?

If you answer “5”, you have specified something stronger than “the
program finds an error”. The result depends on the order of the input.
It must stay the same when you change the number of workers, their
speed or the size of the piece each worker takes.

Here four workers take three messages each. Each `x` marks a failure.

```diagram
0 1 2 | 3 4 5 | 6 7 8 | 9 10 11
. . . | . . x | . . . | .  .  x
            ^                 ^
         report 5      fails first
```

This is the promise behind `Aurox.Parallel.init`. On success it gives
you an immutable array in index order. On failure it raises the
exception at the least failing index, after the workers finish. It can
make that promise because each callback has its own place to put its
answer. There is no race to decide who gets to announce the error.

**Vox** checks parallel OxCaml programs with AnTT.
This edition follows [Vox 0.8.1](https://github.com/querygraph/vox/releases/tag/v0.8.1).
[Set up a new Mac](GUIDE.md#getting-started-on-a-mac) and
choose [VS Code](GUIDE.md#start-with-vs-code) or
[the command line](GUIDE.md#start-with-the-command-line).
Check a function, then [run the TypeSec vault](GUIDE.md#typesec-from-scratch).
To see why a correct proof can still leave a bug, try the
[lookup exercise](GUIDE.md#did-i-read-the-right-item).

**Aurox** is the name of our aurochs and of the ecosystem around Vox.
Install the package `aurox`, open the module `Aurox` and run the command
`vox`. The library works in an ordinary native executable.

### Choose your first project

**New Mac?** [Install the compiler and Docker](GUIDE.md#getting-started-on-a-mac)
once. Choose [VS Code](GUIDE.md#start-with-vs-code) or
[the command line](GUIDE.md#start-with-the-command-line). Use either
path to [run TypeSec from scratch](GUIDE.md#typesec-from-scratch)
and check what a public reader can learn from a search.

**Know your way around VS Code?** [Verify a volume control](GUIDE.md#verify-a-function-in-vs-code)
with the release extension. Start with a file you can type yourself
and break its contract with a single unsaved edit.

**Only have the OxCaml tools?** Follow
[the setup through the first command](GUIDE.md#run-before-installing),
then [reproduce the wrong lookup](GUIDE.md#did-i-read-the-right-item)
with `vox diagnose`. That part works without AnTT or a Linux
host. Install the proof tools when you want to establish
the repaired rule for every input.

**Ready for a proof?** Start with [a counter in two lines](GUIDE.md#getting-started-from-a-blank-directory).
Then choose the question closest to your program. Each chapter
builds its own small project.

#### Start with a function

| Your question | Project |
| --- | --- |
| Can I use an ordinary assertion? | [Brightness levels](GUIDE.md#can-vox-check-my-assertions) |
| Is a safe lookup enough? | [A wrong product ID](GUIDE.md#did-i-read-the-right-item) |
| Can an absolute value be negative? | [Adjacent readings](GUIDE.md#where-is-the-previous-reading) |
| Can a default fail with a present value? | [A configuration file](GUIDE.md#can-a-default-fail-when-the-value-is-present) |
| Can I check a loop before parallelizing it? | [A window on the last few readings](GUIDE.md#can-i-check-the-loop-i-already-have) |
| Did I preserve every answer when adding workers? | [An audio limiter](GUIDE.md#can-i-use-my-old-loop-as-the-specification) |
| Is the sum safe at every step? | [A running total](GUIDE.md#how-do-i-prove-a-running-total) |
| Can a bounded count still be wrong? | [A private counter](GUIDE.md#can-a-turnstile-count-one-person-twice) |
| Can I fold into a record or an option? | [Summarize a day](GUIDE.md#can-i-summarize-a-day-in-one-pass) |
| Did every slot get its value? | [A private array](GUIDE.md#can-i-fill-a-private-array-safely) |
| Can I reuse this predicate? | [Different array types](GUIDE.md#can-i-write-one-guard-for-different-arrays) |
| Can I remove a copy? | [A photo negative](GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel) |
| Can two workers write the same array? | [Mark the words](GUIDE.md#can-two-workers-fill-the-same-array) |
| Which error comes first? | [Check the settings](GUIDE.md#what-if-both-settings-are-wrong) |
| Does each range give the original answer? | [Check the rise at a boundary](GUIDE.md#can-i-split-a-loop-without-changing-the-answer) |
| Did I find the first match? | [Find the first slow request](GUIDE.md#which-request-was-slow-first) |
| Do I need a position or a value? | [Accept an offer](GUIDE.md#which-offer-should-i-take) |
| Does the whole batch pass? | [Validate individual sizes](GUIDE.md#can-i-accept-this-whole-batch) |
| Is one validation enough? | [Protect every counter](GUIDE.md#can-one-check-protect-every-worker) |
| Can callers forget the check? | [Hide the precondition](GUIDE.md#can-i-hide-the-precondition) |
| What about a parallel call? | [Validate before parallel work](GUIDE.md#can-a-parallel-call-hide-the-precondition) |
| Can my caller reuse workers? | [Check a sequence of frames](GUIDE.md#can-a-checked-caller-reuse-my-pool) |
| Which error gets reported? | [Follow the order of checks](GUIDE.md#which-error-comes-first) |
| Can I start with one function? | [Keep the whole program](GUIDE.md#can-i-check-one-function-in-an-existing-file) |
| Which exports can I rely on? | [Check a library and its caller](GUIDE.md#can-i-check-part-of-a-library) |
| Did we lose a guarantee? | [Require the public rule in CI](GUIDE.md#can-ci-catch-a-deleted-contract) |
| Did we weaken the rule itself? | [Review the predicate](GUIDE.md#has-the-promise-itself-changed) |
| Which array cell did I get? | [An optional lookup](GUIDE.md#which-reading-did-we-get) |
| Can the guard itself overflow? | [A signed window](GUIDE.md#how-far-does-a-window-reach) |
| Can I prove a multiplication safe? | [Finding a color channel](GUIDE.md#which-channel-did-we-read) |

#### Follow a branch or a call

| Your question | Project |
| --- | --- |
| Who checks a precondition? | [A counter service](GUIDE.md#who-has-to-check-the-input) |
| Was every call allowed? | [Checking an inbox](GUIDE.md#when-is-a-call-allowed) |
| Which pattern wins if both match? | [Two addresses](GUIDE.md#which-address-wins) |
| Does a false guard need permission? | [A vacant slot](GUIDE.md#when-does-the-guard-run) |
| Can a guard overflow? | [A missing reading](GUIDE.md#can-the-test-itself-overflow) |

#### Prove a property of data

| Your question | Project |
| --- | --- |
| Can I prove a rule for every state of my own type? | [A signal controller](GUIDE.md#a-module-of-your-own) |
| Is the property strong enough to keep every value? | [A list of readings](GUIDE.md#how-can-a-correct-proof-lose-all-the-readings) |
| What can I promise about the result? | [Splitting columns](GUIDE.md#what-belongs-in-the-result) |
| Can Vox do structural induction? | [A photo album](GUIDE.md#can-vox-do-induction-for-me) |
| Can I combine two higher-order calls? | [One pass or two](GUIDE.md#can-one-pass-replace-two) |
| How do I finish a goal the checker leaves open? | [A cursor at a boundary](GUIDE.md#finish-an-open-goal) |

#### Update an immutable record

| Your question | Project |
| --- | --- |
| Which fields changed? | [An immutable badge](GUIDE.md#two-flags-with-the-same-type) |
| Will it keep the correct signed value? | [Station reports](GUIDE.md#which-readings-should-we-keep) |
| Can an endpoint justify an addition? | [A shared band](GUIDE.md#where-must-an-increment-stop) |
| Can I return a new record? | [Reserving a slot](GUIDE.md#what-should-a-reservation-change) |
| Can I rely on repeated reads from an array of records? | [An immutable inventory](GUIDE.md#do-two-reads-agree) |

#### Build a library or a project

| Your question | Project |
| --- | --- |
| Can I mix integers and variants in one file? | [A job timer](GUIDE.md#can-these-functions-share-a-file) |
| Can another implementation satisfy the same proof? | [Two circuits](GUIDE.md#a-proof-that-survives-a-change-of-library) |
| Can a worker call another team's library? | [A stock reservation](GUIDE.md#what-if-another-team-owns-the-library) |
| Can I import a record and its proofs? | [A library for teams](GUIDE.md#how-does-a-worker-use-another-library) |
| Which proofs survive a library edit? | [A greenhouse controller](GUIDE.md#which-proofs-survive-an-edit) |
| Where are the proofs for a complete project? | [The Guide workbook](GUIDE.md#which-functions-have-proofs) |

#### Specify what each worker returns

| Your question | Project |
| --- | --- |
| Do I get the same answer under every scheduler? | [A parallel worker](GUIDE.md#put-the-parallel-call-in-your-module) |
| Did the right value reach every cell? | [A panel of counters](GUIDE.md#what-did-each-worker-return) |
| Does image width matter to a proof? | [Numbering rows](GUIDE.md#which-row-contains-this-pixel) |
| Can the next batch reuse its workers? | [A pool and two proofs](GUIDE.md#what-happens-in-the-next-batch) |
| How can a worker call my recursive function? | [A batch of communication plans](GUIDE.md#can-one-proof-cover-a-whole-batch) |
| Can I change the grain without proving again? | [A configurable decoder](GUIDE.md#can-the-caller-choose-a-schedule) |

Your program stays in `.ml`. An optional `.mli` says what another
module can use and which proofs it requires. A companion `.antt`
lets you give an argument by hand. Vox generates the AnTT equations
from the same typed program that produced the native objects.
You can inspect them at any time with `vox model`.

You can also follow the parallel library down to the bounds on
a single addition. We'll see how a search can use much less memory
and still report the right error. The second half of the book is
the design document and build plan we use to develop Vox.

### What you’re getting

You can use the array initializer on your own data today. To rely on
its result, give each callback a deterministic job that terminates.
Read shared immutable input. Keep mutable scratch private. Return the
result or raise an exception. Index 11 may execute even if 5 fails, so
a callback that sends an email is a poor fit.

Vox accepts a growing subset of ordinary OxCaml. The following
chapters use new modules with their own data types, functions and
laws. For the array scheduler, streaming reader, histogram and
ordered search, Vox also checks specific library implementations.
A program can rely on a library's contract when it meets its
conditions. Its callback and its use of the answer still need
review. We’ll see where that distinction matters.

## Getting started on a Mac

Start on a Mac with no developer tools. We’ll install a compiler
and a local Docker engine, then choose an editor or a terminal.
Both paths end with the same question. If you turn the volume
up to 101, does the control give you exactly 100?

[Download Vox](https://querygraph.github.io/vox/) for either path.
There is one file for each kind of computer: `vox-0.8.1-darwin-arm64.vsix`
for Apple silicon, `vox-0.8.1-darwin-x64.vsix` for an Intel Mac and
`vox-0.8.1-linux-x64.vsix`. It contains the complete VS Code extension,
the command, and an image with both AnTT kernels and their standard library. You can
use the command without installing VS Code. You won’t need to
install Python, Node, Lean, Rust or Rattle, or build AnTT.

The host compiler builds your code. Only the proof checker runs
inside Docker. Use a native terminal on Apple Silicon. The compiler
and the Vox command run as Arm programs there. Docker runs the
Linux x86-64 checker through emulation. An Intel Mac uses the same
image. The first setup takes time because opam builds OxCaml once.

### Install the Mac tools

Press Command and Space, type Terminal and press Return. Run

```sh
uname -m
xcode-select --install
```

`arm64` means Apple Silicon. An Intel Mac reports `x86_64`. If About
This Mac shows an Apple chip but Terminal says `x86_64`, turn off
**Open using Rosetta** in Terminal’s Get Info window and reopen it.
Accept the [Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools)
installation and let it finish. If macOS says the tools are already
installed, continue.

Install [Homebrew](https://brew.sh/). Its home page links to the
macOS `.pkg` installer. Open that file, finish the installation and
follow Homebrew’s shell instructions. For the current Terminal
window you can load Homebrew and install the build tools with

```sh
if [ "$(uname -m)" = arm64 ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
else
  eval "$(/usr/local/bin/brew shellenv)"
fi
xcrun --find clang
brew install opam autoconf rsync pkgconf gmp
opam --version
```

### Install OxCaml

An opam *switch* is a named compiler and its own set of libraries.
Download the [installer](https://querygraph.github.io/vox/0.8.1/mac-oxcaml.sh)
to a new folder. You can [read the script](docs/start/mac-oxcaml.sh)
before you run it. Leave Terminal open while it works.
If you want to try the vault demo, use the [TypeSec
setup](GUIDE.md#typesec-from-scratch) to include its libraries.

```sh
mkdir -p "$HOME/vox-start"
cd "$HOME/vox-start"
curl -fL https://querygraph.github.io/vox/0.8.1/mac-oxcaml.sh \
  -o mac-oxcaml.sh
sh mac-oxcaml.sh
eval "$(opam env --switch=5.4.0+ox --set-switch)"
ocamlopt.opt -version
```

Expect `5.4.0+ox`. The installer initializes opam when necessary
and uses the OxCaml repository revision for this edition. It
leaves other switches and shell startup files alone. It checks
an existing `5.4.0+ox` switch before reusing it. If that switch is
incomplete, inspect `opam switch list` before changing it.

On Intel the installer checks the exact source of ox9 and
[guards one assembly directive](docs/intel-mac.md) for the Mac
assembler. It checks the result as well. Keep the source under
`~/.opam/vox-sources` while this compiler is installed. Apple
Silicon uses the unmodified release.

### Start Docker

Download [Docker Desktop for Mac](https://docs.docker.com/desktop/setup/install/mac-install/)
for your chip. Drag Docker to Applications, open it and finish setup.
On Apple Silicon allow x86-64 Linux emulation. Once the engine is
running, open a new Terminal window and check the server.

```sh
docker version
```

Look for both **Client** and **Server**. If you see only the client,
start Docker and wait for it to finish starting. Vox uses a local
Docker socket. The first check loads the compressed image itself.
There’s no registry login, SSH host or long-running checker to set up.

### Choose your path

- [Start with VS Code](GUIDE.md#start-with-vs-code) to edit a
  function and see a failed contract in Problems.
- [Start with the command line](GUIDE.md#start-with-the-command-line)
  to check the same function from Terminal. This path downloads the
  archive itself or accepts the one you already have.
- After either path, [run TypeSec](GUIDE.md#run-typesec-inside-vs-code)
  to see how a vault returns the first note a reader is allowed to see.

On Linux x86-64 with glibc, use [the switch instructions](GUIDE.md#set-up-the-switch)
and a local Docker engine. The CLI installer also uses `curl`,
`unzip`, `tar`, `diff` and either `sha256sum` or `shasum`. The two
paths below use the same download on Linux and macOS.

## Start with VS Code

Install [Visual Studio Code for Mac](https://code.visualstudio.com/docs/setup/mac)
1.93 or later. Open the downloaded file, drag **Visual Studio Code**
to Applications and launch it. You can do everything in this chapter
without installing a `code` command.

1. Download Vox for VS Code, for [Apple silicon](https://querygraph.github.io/vox/vox-0.8.1-darwin-arm64.vsix)
   or [Intel](https://querygraph.github.io/vox/vox-0.8.1-darwin-x64.vsix).
   Leave the `.vsix` file intact. If a browser adds `.zip`, remove
   that extra suffix. The [download page](https://querygraph.github.io/vox/#downloads)
   has the checksum and the corresponding sources.
2. Press Command, Shift and P to open the Command Palette. Choose
   **Extensions: Install from VSIX…** and select the `vox-0.8.1` file
   in Downloads. Review the publisher **querygraph** and reload the
   window if VS Code asks.

   ![Choose Extensions: Install from VSIX… in the Command Palette to install the downloaded file.](docs/book/screens/install.png)

3. In Finder make an empty folder called **First Vox**. In VS Code
   choose **File**, **Open Folder…** and select that folder. Trust the
   empty folder you created. Vox calls a native compiler and requires
   a trusted local workspace.
4. Open the Command Palette again and run **Vox: Check Setup**.
   Look for **Vox is ready**. Vox compiles a tiny native object
   and asks both kernels to check a sample declaration. **Show
   Details** opens the diagnostic if either step fails.

![Expand the Vox is ready notification to see which checker ran. Here both kernels used the bundled Docker image.](docs/book/screens/setup.png)

### Color the OCaml code

Vox works without this step. VS Code shows OCaml as plain text until
you add an extension that knows the language. The screenshots in this
Guide use OCaml Platform. Open the Extensions view, search for
**OCaml Platform** by **ocamllabs** and choose **Install**.

When you open your first `.ml` file, OCaml Platform may say that
`ocaml-lsp-server` is not installed. You can close that message.
Colors and Vox both work without the language server. OCaml Platform
does not color the AnTT files that Vox generates.

### Verify a function in VS Code

A volume control should accept any machine integer. Negative input
means silence. Anything over 100 should play at full volume. A setting
between those limits should come through unchanged.

Leave **Vox: Checker** on **automatic** for a first install.
If you already configured a checker and want to try the packaged
image, choose **bundled**. To build the extension from source,
see [the development instructions](editors/vscode/README.md).

Now choose **Vox: Open Volume Example**. Or make a new file
called `volume.ml` and enter this program.

```ocaml
(* Choose Verify above limit. Try changing the last 100 to 99. *)
let display volume = Printf.printf "Volume %d\n" volume

let nonnegative n = if n < 0 then 0 else n

let correct n volume =
  if n < 0 then volume = 0
  else if n > 100 then volume = 100
  else volume = n

let limit n =
  let level = nonnegative n in
  if level > 100 then 100 else level
[@@vox.ensures correct]

let () = display (limit 101)
```

Read `correct` first. It gives you a question to ask about any proposed
answer. For example, `correct 101 99` is false even though 99 would be
a perfectly playable volume. The predicate describes what you want.
The code in `limit` decides how to achieve it.

![Click Verify limit above line 11. The rule named on line 14 says which result the function owes its caller.](docs/book/screens/verify-limit.png)

Click **Verify limit** above the definition. You can also put the cursor
inside it and run **Vox: Verify Function**. If you don’t know which
functions are available, **Vox: Select Function to Verify…** lists them.
If needed, Vox loads the local image on first use.
Wait for **Ensures correct** in
the Vox section of Explorer.

The compiler saw all of `volume.ml`. Vox followed the chosen function
to `nonnegative` and the predicate `correct`. It proved the contract
on `limit` and safety of the two helpers. The print function and the
initializer at the end are outside the proof. Verification never plays
audio, prints the volume or runs the initializer.

![The Vox view lists three functions in scope. The display function and the initializer stay outside the proof.](docs/book/screens/scope.png)

Choose **Vox: Open Generated AnTT**. In `Code.antt`, find
`contract_limit`. Vox wrote the model, statement and proof from the
typed code and your condition. Both AnTT kernels checked the result
without axioms. You wrote OxCaml only. For an example where you also
write one law in AnTT, see [the inactive band](examples/bands/band.antt).
Lean has no role in either file check.

Now edit just the last `then 100` to read `then 99`. Leave the file
unsaved. Verify again. The old result disappears and the Problems panel
points to a counterexample at 101. That one input is enough to disprove
the claim. If Problems is closed, press Command, Shift and M.
Choose **View as Table** in the panel to see the diagnostic code.

![V110 in Problems shows why 99 is wrong for input 101. The blue selection marks the implementation Vox checked.](docs/book/screens/counterexample.png)

Restore 100 and verify. With the same inputs and tools,
Vox can reuse the checked proof. Watch the notification or open the
Vox output channel. The fresh run includes compilation and AnTT.
The repeat checks the source, tools and proof record.

### What if I only change the caller?

Replace `display (limit 101)` at the bottom with
`display (limit 37)`. Verify `limit` again in the same session.
The compiled program would print a different number. The proof
about `limit` is still exactly the one that both kernels checked.

| What you see | What Vox did |
| --- | --- |
| Fresh check | Compiled the module, generated AnTT and ran both kernels. |
| Reused proof | Checked the local record for the same source, selection and tools. |
| Recompiled · identical AnTT proof | Compiled the changed module, matched all generated proof files and claims with the last successful run, then audited the new build. |

Now change `level > 100` to `level >= 100`. At exactly 100
both branches give the same answer. The implementation of
`limit` has changed, so Vox checks the new proof. It never
offers to accept the old one just because the rule is still
called `correct`.

How much did that save? In [eight paired rounds per host](benchmarks/programs/EDITOR.md),
updating just the caller took a median of 2.31 seconds
on an Intel Mac and 2.51 on Linux. The previous editor
took 4.26 and 4.12 seconds. These are measurements of
the editor worker. The compiler, Docker setup and your
program all affect the wait on your machine.

Only one successful kernel run stays in memory for this
purpose. After cancellation or a restart, an edit needs
another run. The proof still covers just the selected code,
its helpers and its contract.

The extension runs a private driver on your machine. Its image contains
`antt`, `antt-core` and the exact standard library they need. The same
Linux x86-64 checker runs on Intel Macs, on Apple Silicon through Docker
emulation and on Linux x86-64. Your native code stays on the host.
Each new proof gets an isolated container with no network access or
mount of your project. A repeat can check local evidence without
starting a container.

If the compiler is missing, check that `ocamlopt.opt -version` reports
`5.4.0+ox` and follow [the switch instructions](GUIDE.md#set-up-the-switch).
If the checker cannot start, check that Docker is running and its
current context points to a local socket. On Apple Silicon, enable
x86-64 Linux emulation. Already using a different AnTT installation?
Choose **Vox: Checker** and **bundled** to try the included image
without changing your terminal settings.

## Start with the command line

Use this path with or without VS Code. Finish the [Mac setup](GUIDE.md#getting-started-on-a-mac)
first. In Terminal, download the [CLI installer](https://querygraph.github.io/vox/0.8.1/install-cli.sh)
and choose **one** of the next two ways to run it.

```sh
mkdir -p "$HOME/vox-start"
cd "$HOME/vox-start"
curl -fL https://querygraph.github.io/vox/0.8.1/install-cli.sh \
  -o install-cli.sh
```

**Starting in Terminal?** This downloads the complete archive for you.

```sh
sh install-cli.sh
```

**Already downloaded the extension?** Give the installer that file to
skip the second download.

```sh
sh install-cli.sh "$HOME"/Downloads/vox-0.8.1-*.vsix
```

The installer checks the archive’s SHA-256 before unpacking the Vox
command, the examples and the very same
Docker image. Everything lives under `~/.local/share/vox`. You can
inspect [the installer](docs/start/install-cli.sh.in) in the repository.
It never edits your shell settings.

### Put Vox on the path

```sh
eval "$(opam env --switch=5.4.0+ox --set-switch)"
export PATH="$HOME/.local/share/vox/bin:$PATH"
command -v vox
vox --version
vox doctor --editor
```

The path should end in `.local/share/vox/bin/vox`. Expect
`vox 0.8.1`, then `ok` beside OxCaml and AnTT. The command
`vox doctor --editor` checks the tools you need for a file.
The longer repository check needs extra development tools.

For a new Terminal window, repeat the first two lines or put
them at the end of `~/.zshrc` if you use the default Mac shell.
Keep the PATH line **after** the opam setup. If you already
installed the Aurox library, the switch may contain another
command named `vox`. Check `command -v vox` if the version differs.

### Check the volume control

Create a fresh directory for the example. You can copy the program
below or type [the whole file](GUIDE.md#verify-a-function-in-vs-code)
yourself. The editor and CLI ship identical examples.

```sh
mkdir "$HOME/first-vox-cli"
cd "$HOME/first-vox-cli"
cp "$HOME/.local/share/vox/volume.ml" .
cat volume.ml
vox check volume.ml --only limit
```

Look for `limit ensures correct`. Vox includes the helper
`nonnegative` and the predicate `correct`. It tells you that
`display` and the initializer are outside the proof. Open the
printed proof directory to read `Code.antt`. You wrote the rule
in OxCaml. Vox wrote the AnTT definitions and proof.

Try a version that returns 99 instead of 100. This makes a new
file and leaves the good program intact.

```sh
sed 's/then 100 else level/then 99 else level/' volume.ml > bad.ml
vox check bad.ml --only limit
```

This check **should fail**. Read `V110` and `n = 101`.
A range check would let 99 through. Your contract asks for
the exact answer. Repair the implementation and check it again.

```sh
sed 's/then 99 else level/then 100 else level/' bad.ml > fixed.ml
vox check fixed.ml --only limit
```

Next, [write a counter from scratch](GUIDE.md#getting-started-from-a-blank-directory)
or [run the TypeSec agent](GUIDE.md#run-typesec-inside-vs-code).
The installed command selects its own copy of the image. You can
skip the source build and the separate AnTT installation.

## Run TypeSec inside VS Code

A public user asks an assistant for the first note about espresso.
Three notes match. The newest is internal. Should the assistant
say that a hidden note matches the word?

A listing can show a redacted item. A text search that shows the
same stub would reveal that the reader guessed a word in the
hidden note. In this example a search hides even that match.

### TypeSec from scratch

Start with an empty folder. The download at
[querygraph.github.io/vox/#typesec](https://querygraph.github.io/vox/#typesec)
describes the setup. The extension includes the examples, local data,
the policy and the two AnTT checkers.

**Prepare your Mac.** [Install the Mac tools](GUIDE.md#install-the-mac-tools).
Use the same Terminal window to install OxCaml and the four extra
packages for TypeSec. This command also works if you already have
the compiler.

```sh
mkdir -p "$HOME/vox-start"
cd "$HOME/vox-start"
curl -fL https://querygraph.github.io/vox/0.8.1/mac-oxcaml.sh \
  -o mac-oxcaml.sh
sh mac-oxcaml.sh --typesec
eval "$(opam env --switch=5.4.0+ox --set-switch)"
ocamlopt.opt -version
```

Check for `5.4.0+ox`. [Start Docker](GUIDE.md#start-docker) and check
that `docker version` shows a server.

[Install the extension](GUIDE.md#start-with-vs-code).
Open a new empty folder you trust. Press Command, Shift and P.
Run **Vox: Check Setup**, then **Vox: Run TypeSec Demo**.
You can go straight to the demo without creating a source file.
To color the programs you open, [add OCaml Platform](GUIDE.md#color-the-ocaml-code).

![Choose Run TypeSec Demo for the full check. Run TypeSec Example… lets you test one program.](docs/book/screens/run-typesec.png)

Let it finish. The **Who can see the note?** panel shows eleven
programs with the expected output, four rules that both AnTT
kernels checked and two edits that Vox refused.
Then [write and break the search rule](GUIDE.md#write-the-search-rule-yourself).
You only need OxCaml and Docker for that smaller exercise.

### Run the whole demo

If you already have Vox and skipped `--typesec`, add the libraries
once. Open Terminal or choose **Terminal**, **New Terminal** in
VS Code and run

```sh
opam install --switch=5.4.0+ox 'dune>=3.22' re yojson zarith
```

The programs use the system curl library. The Mac developer tools
supply the headers. On Linux, install the development headers for
libcurl and GMP with your distribution’s package manager. Keep Docker
running for the proof. The examples use in-memory records, local
messages and simulated service responses. They need no credentials,
external accounts, model server, database or Marciana installation.

Open the Command Palette and run **Vox: Run TypeSec Demo**. Vox
builds [TypeSec 1.1.0](https://github.com/querygraph/typesec/tree/v1.1.0/oxcaml/examples)
from the sources in the VSIX and uses the Aurox library in this
edition of Vox. It uses a temporary directory. Your open project
is untouched. Give it time to compile the programs and check
the proofs. Follow the progress in the editor.

The page **Who can see the note?** shows what the vault did.
Open the vault agent and look for the call to `remember`.
The keeper adds notes in order C, B, A. Search visits them
in the opposite order.

| Note | Level | Text |
| --- | --- | --- |
| A | Internal | Espresso preference |
| B | Public | Espresso beans |
| C | Public | Espresso roast |

Try to predict what happens if the store applies a limit of one
before deciding who can read each note. It takes A. A public
reader can’t read A, so the answer is empty. Removing A would
change the public answer. The real agent keeps looking until
it finds B. An internal reader gets A.

![The public search returns B with or without A. The internal search returns A. A listing can show a redacted stub.](docs/book/screens/vault.png)

### Follow the proof

The programs decide with the policy tables of TypeSec 1.1.0. The
page opens the same tables in `policy.ml`, with four rules that are
true for every input.

| Rule | What it says |
| --- | --- |
| `labels_agree` | The table that compares a label with a clearance agrees with the order of the levels |
| `verdict_agrees` | A verdict names the first thing that is wrong, and allows only what has nothing wrong |
| `disclosure_agrees` | Hidden content is never revealed, and a stub appears only where the caller asks for it |
| `finds_what_is_allowed` | A search returns a note exactly when its reader may see it |

1. Open **policy.ml** from the page and read the rules. They are
   ordinary Boolean functions marked `[@@vox.check]`.
2. Compare each refused edit with the policy. One lets hidden
   content through. The other asks for a stub in a search. The
   programs compile with either edit. The proof fails.
3. Open the generated AnTT and find the claim for each rule.

The proof is about the tables and the decision on one note. That
a whole search keeps the order and the limit is tested here. The
[library proof](GUIDE.md#read-an-application-proof) covers it for
Aurox. TypeSec still supplies the authority behind the facts, the
store, the clocks and the audit.

### Run one example

Expand the eleven programs under **Native execution** to see
each source and its actual output. Those comparisons are tests.
Only the policy described above has the additional AnTT proof.

| Try | Programs |
| --- | --- |
| Permissions | A capability, a role-based agent and an ODRL policy |
| Memory | Guarded tool calls, the Vox vault and consolidation |
| Integrations | Offline provider fixtures, a company graph and its schema |
| Messages | Local DID and TypeDID exchanges |

Choose **Vox: Run TypeSec Example…** and pick **Return the first
visible match** to run just the vault. That shorter run checks
the reply without invoking the prover. Choose **Run full demo**
to check the original proof again.

To build these examples from the upstream repositories,
follow [the two agents](GUIDE.md#run-the-two-agents).

### Write the search rule yourself

A hidden note may have a place in a listing. A search for a word
must conceal even its existence. You can study this distinction
in one small function without changing the packaged vault.

Create a new file named `privacy.ml` in an empty folder and type
the following program. In VS Code you can also choose **Vox: Open
TypeSec Policy** to get an editable copy. The full demo has a link
called **Open the editable policy**. Either action preserves your
previous edits.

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

In `disclosure within report`, `within` says whether the reader
can see the note. The `report` flag lets a listing show a stub
for a hidden note. A search always passes `false` for that flag.

The last line is your contract. It requires
`correct within (search within)` for both inputs.

| Input | Required result | Why |
| --- | --- | --- |
| `true` | `Reveal` | The reader has access |
| `false` | `Suppress` | A stub would reveal a match |

Save your file. Click **Verify search** or run the command below
from its directory. If you want the ready-made file in Terminal,
first copy it from `$HOME/.local/share/vox/privacy.ml` to a new
directory.

```sh
vox check privacy.ml --only search
```

Look for **Ensures correct** in the editor or
`search ensures correct` in Terminal. Vox includes `disclosure`
and `correct` in this check. It writes a proof for each input.
Use **Vox: Open Generated AnTT** and find `contract_search`.
You supplied the policy and the intended answers in OxCaml.
There is no handwritten proof in this exercise.

![On the left you write the search and its contract in OxCaml. On the right Vox generates a proof for each Boolean input in Code.antt.](docs/book/screens/search-proof.png)

Read the two lines below `contract_search`. Both end in `refl`.
For each possible input, evaluating the policy and its contract
reduces the claim to the equality of a value with itself.

Change just `disclosure within false` to `disclosure within true`.
Verify again. The code still compiles. The case `search false`
now returns `Redact`, which the contract forbids. The checker
reports `V302` at the unproved obligation. In VS Code, open
**Problems** and look for `correct false (search false)`. Trace the
call by hand. The first flag is false because the reader lacks
access. The second is now true, so the second branch of
`disclosure` returns a stub.

![After the change to true, V302 points to the failed claim for search false. The contract still requires Suppress.](docs/book/screens/search-failure.png)

To see the concrete failure in Terminal, save this version and
run the following with the CLI on the file you wrote.

```sh
vox diagnose --module privacy.ml --run
```

This compiles and runs your file. You should see `V110` and
`Privacy.correct false (Privacy.search false)` returning
`false`. Restore the original call with `false` and verify
again. You have checked the decision given a clearance flag.
The full TypeSec example also checks how that decision acts
on a ranked sequence of notes. The application still has to
supply the right clearance.

If someone changes both the program and the policy, a
proof can succeed while a hidden note leaks. You can
[try that change and catch it in review](GUIDE.md#what-if-someone-changes-the-privacy-rule-too).

## Build and run Vox

The [downloaded command](GUIDE.md#start-with-the-command-line)
and [VS Code extension](GUIDE.md#start-with-vs-code) can check
a function without this chapter. Use these instructions when
you want to link the Aurox library, work on Vox itself or run
the examples that use a checkout.

### Build the library and CLI

You need a 64-bit OxCaml switch. For the library examples, start with
Git, Make, opam, a working native C toolchain
and the system development libraries requested by opam. The proof
tools can wait until you want to check proofs yourself.

### Set up the switch

If you have the `5.4.0+ox` switch already, skip the creation step.
On Intel macOS, read [the assembly note](docs/intel-mac.md) first.
For a fresh opam installation, initialize opam first. In a POSIX
shell, these commands select the OxCaml repository revision used for
this edition.

```sh
repo=git+https://github.com/oxcaml/opam-repository.git
rev=5ff118a6d20fc726ca45ec51f8b2d72428c096dd
opam switch create 5.4.0+ox \
  --repositories="vox-ox=$repo#$rev,default" \
  --packages=ocaml-variants.5.4.0+ox,oxcaml-compiler.5.4.0-ox9
```

For the editor, the switch itself is enough. For building the
library or the whole repository, select the switch and install
the following development tools and libraries.

```sh
eval "$(opam env --switch=5.4.0+ox --set-switch)"
opam install dune ocamlfind yojson zarith
ocamlopt -version
dune --version
ocamlfind query compiler-libs.frontend
```

Look for `5.4.0+ox` and Dune 3.20 or newer. We used Dune 3.22.2+ox
on the Mac and 3.25.0 on Linux. Vox reads compiler data structures.
A different compiler with familiar source syntax can have a different
typed tree.

### Run before installing

Start in a directory outside any existing Dune project.
The next command creates `vox` there. The TypeSec chapter
will put `typesec` beside it. If Dune enters another project
and can’t find the examples, check the parent directories
for a `dune-project` file.

```sh
git clone --branch main https://github.com/querygraph/vox.git
cd vox
dune build --root . --profile release vox/command/vox.exe
export PATH="$PWD/_build/install/default/bin:$PATH"
vox --version
vox explain count
```

Dune builds the command `vox` from the sources of the checkout.
The path above is absolute and lasts for this shell. The VS Code
extension and the CLI from its download each have their own copy.
Check `command -v vox` and `vox --version` before comparing two
releases.

Next, run the native byte counter.

```sh
(
  cd aurox
  dune build --root . --profile release @runtest frequencies.exe
  printf 'zoo\n' | _build/default/frequencies.exe -j 2 -g 1 --pooled
)
```

The parentheses keep the rest of the session in the repository root.
The output is sorted by byte value. The first column is hexadecimal
and the second is decimal.

```text
0a	1
6f	2
7a	1
```

The first row comes from the newline. There are two letters `o`
and one `z`. Change the text and predict what happens before you
run it again. A multibyte character contributes more than one byte.

### Install the library and the command

The example programs link against the installed library.
The default destination is the selected opam switch. If you already
use a command named `vox`, inspect `type -a vox` before installing.

```sh
make vox-install
ocamlfind query aurox
vox --version
vox explain Aurox.Parallel.init
```

The installer builds and tests the package, then installs the OCaml
library and the command together. A new shell with this opam
switch active can now run `vox` without the checkout path. Use
`command -v vox` to see which copy your shell selects.
The explanation comes from
the reviewed contract. To check that the code in this checkout meets it,
you’ll run the verifiers later in this guide.

All subsequent commands start at the Vox repository root unless a
step says otherwise. For the exact edition in your hands, check out
the full source commit printed on the information page after the cover.

## Getting started from a blank directory

A counter displays 41. Pressing the button should change it to 42.
At the largest number the machine can store, the display should
stay put. How do we know the button can never take the counter
backwards?

If this is your first exercise, [install the CLI](GUIDE.md#start-with-the-command-line).
If you have already checked the volume control, you have all
the tools you need. [Go to the counter](GUIDE.md#ask-for-one-proof-and-get-two).

Start with **one ordinary OxCaml file**. Use Vox 0.4.0 or
later for this exercise. Run `vox --version` in your shell.

| File | What you write |
| --- | --- |
| `counter.ml` | Executable functions. You can also mark a Boolean function as a property for Vox to prove. |
| `counter.mli` | Optional public declarations and proof requests. Skip it for now. |
| `counter.antt` | Optional proofs. We can prove everything in this first example automatically. |

Vox reads the compiler’s typed version of your program, generates
AnTT definitions and tries to construct proof terms. AnTT checks
those terms with two kernels. You can inspect what they checked,
then link the native object from that same compilation.

**Does Lean run in the background?** No Lean process runs in this
exercise. Checking a file with `vox check counter.ml`, inspecting
its model, proving, building and verifying the saved result all
work without Lean. Neither prover runs in your native application.

In the full Vox repository, `make vox-check` also
calls Lean and `leanchecker` on three scheduler facts. We’ll revisit
that distinction in the replay chapter.

### Configure AnTT once

If you only want to run native clients, you can skip ahead to
*Ten squares*. To write and check your own proof, keep the switch
and the installed package from the previous chapter.

If you installed the CLI from the [VSIX](GUIDE.md#start-with-the-command-line),
you already have both checkers. Keep Docker open and continue to
[the first proof](GUIDE.md#ask-for-one-proof-and-get-two).

If you installed the standalone Aurox package or are working from
a source checkout, you can download **just the same image**.
This command keeps the compressed file in place and checks it
against the image digest for this edition.

```sh
mkdir -p "$HOME/.local/share/vox"
export VOX_ANTT_IMAGE="$HOME/.local/share/vox/antt-0.8.1.tar.gz"
url=https://github.com/querygraph/vox/releases/download/v0.8.1
curl -fL "$url/vox-antt-linux-amd64.tar.gz" -o "$VOX_ANTT_IMAGE"
sha=9eed10cb494f9a5b7b0c7551765ea4f341ee1efc4f582ee9faee5582cc852dc3
echo "$sha  $VOX_ANTT_IMAGE" | shasum -a 256 -c -
vox doctor --editor
```

Look for `ok` beside OxCaml and AnTT. The [release checksums](https://github.com/querygraph/vox/releases/download/v0.8.1/SHA256SUMS)
cover every download. On Linux you can use `sha256sum -c -` in
place of `shasum -a 256 -c -`. Repeat the export in a new shell
for the standalone command. You can [start proving](GUIDE.md#ask-for-one-proof-and-get-two)
without building AnTT.

The next two sections are optional. If you want your own
checker, unset `VOX_ANTT_IMAGE` and specify its executables.
The bundled CLI selects the embedded image by default when
there’s no explicit AnTT configuration.

### Use a separate AnTT installation

AnTT lives in [Rattle](https://github.com/anthropics/rattle). Vox uses
its proof assistant and standalone checker. Keep a Git clone of that
repository on the machine driving Vox. If you already have a clone,
point `RATTLE` at it and check that it has the revision below. You
can leave its current branch alone.

```sh
export RATTLE="$HOME/src/rattle"
rev=3237c1496bb7566637d2bacf51c67d8c984d4e56
# Only if this directory does not yet exist
test -d "$RATTLE" || git clone \
  https://github.com/anthropics/rattle.git "$RATTLE"
git -C "$RATTLE" rev-parse --verify "$rev^{commit}"
```

Vox archives the standard library directly from that commit.
It needs executables called `antt` and `antt-core` on x86-64 Linux.
You can reuse existing builds. If the binaries are missing, use a
clean checkout of the specified revision on Linux with the Rust
toolchain named by the upstream project.

```sh
(
  set -eu
  cd "$RATTLE/antt"
  test "$(git rev-parse HEAD)" = "$rev"
  cargo build --locked --release -p antt -p antt-core
)
```

### Choose a Linux host

For a local Linux build at the default paths, run

```sh
export ANTT="$RATTLE/antt/target/release/antt"
export ANTT_CORE="$RATTLE/antt/target/release/antt-core"
```

On a Mac, use a running Linux container instead. Set the following
values to match your container and the two paths **inside** it.
Keep the host path in `RATTLE`.

```sh
export ANTT_CONTAINER=my-linux-container
export ANTT=/opt/antt/bin/antt
export ANTT_CORE=/opt/antt/bin/antt-core
```

A compiler bootstrap is unnecessary. The build sends the generated
module and archived library over standard input. Each proof run gets
a private directory. If one binary is already available, build only
the missing package. Check paths first when a tool fails to start.

### Ask for one proof and get two

Create a working directory. You can use whichever editor you
already use for OxCaml.

```sh
lab=$(mktemp -d "${TMPDIR:-/tmp}/vox-counter.XXXXXXXX")
cd "$lab"
```

Save these two lines as `counter.ml`.

```ocaml
let advance i = if i < max_int then i + 1 else i
let forward i = i <= advance i [@@vox.check]
```

Read the first line as a program. With room to spare, add one.
Otherwise return the input. The second line is also a program.
`forward 41` returns a Boolean. The attribute `[@@vox.check]`
asks a much larger question. Can we prove that `forward i`
returns true **for every machine integer**?

Start with the short report. It lists each function and
the claims that bear its name.

```sh
vox check counter.ml
```

Expect two claims. Vox checked the safety of `advance`
and the truth of `forward`. No Lean process runs here.
If you add a proof in `counter.antt`, the report points
to the line where that proof begins. A helper with no
direct claim can still participate in someone else's proof.

For a second exercise entirely in OxCaml, try
[catching the wrong product ID](GUIDE.md#did-i-read-the-right-item).
If you want to see what Vox generated for the counter, inspect
the AnTT and replay the proof in a separate directory.

```sh
vox model counter.ml
vox prove counter.ml --out counted
vox verify --module counter.ml counted
```

The first command prints the translation without asking for
a proof. The second compiles, proves and saves the result in a
new directory. If Vox has checked this file before, it takes that
result, and its first line says `Reused local evidence`.
The third checks the saved files against the sources offline. A
fresh proof needs another output directory.

Look for two names in the output of `vox prove`.

* **`Code.safe_advance`** is the proof Vox asked for. The addition
  has to fit in a signed integer every time it executes. The guard
  supplies the upper bound. At `max_int` execution skips the addition.
* **`Code.check_forward`** is the proof you asked for. On one branch
  the result is larger. On the other it is equal. The proof covers
  negative inputs too.

Open `counted/Code.antt`. Find `advance` and the proof of
`safe_advance`. The definition describes how a caller's desired
result turns into obligations on the input. The proof supplies
those obligations on both branches. In `counted/Code/Machine.antt`,
`inc` requires the mathematical successor to fit between the
two signed limits. `counted/result.json` records the target,
the checked statements and the exact files. Leave the generated
files alone. The next check will regenerate them.

### Run the checked code

Write `launch.ml` in the same directory.

```ocaml
let () =
  Printf.printf "41 becomes %d\n" (Counter.advance 41);
  Printf.printf "stays at the limit = %b\n"
    (Counter.advance max_int = max_int)
```

```sh
ocamlopt -I counted counted/counter.cmx launch.ml -o counter
./counter
```

```text
41 becomes 42
stays at the limit = true
```

This links the object Vox saved. The launcher is ordinary client
code. No prover runs when you press the button.

### A counter that stays at 41

Try a mistake that still passes both checks. In the first line
of `counter.ml`, replace `then i + 1` with `then i`. Leave the
second line alone. Run `vox check counter.ml` again. The addition
can no longer overflow. Returning the input always satisfies
`i <= advance i`. The counter can stay at 41 forever.

Ask for the missing property. Append these lines to the file.

```ocaml
let moves i = i = max_int || advance i = i + 1
[@@vox.check]
```

```sh
vox check counter.ml
vox diagnose --module counter.ml --run
```

Both commands should fail with `V110`. At input zero the
counter returns zero. The new property requires one. The
second command also calls the compiled function on that
input. Use `--run` only on code you trust.

Restore `then i + 1` and run `vox check counter.ml` again.
Vox now proves all three claims. The order of the two tests
in `moves` matters. At the largest integer, `||` skips the
addition on the right. For every smaller integer the result
must be exactly one greater. The original `forward` property
rules out a jump backwards at the limit.

The executable you built earlier still contains its original
object code. To link the current version, run

```sh
dir=$(vox build counter.ml) &&
ocamlopt -I "$dir" "$dir/counter.cmx" launch.ml -o counter &&
./counter
```

### See what an error looks like

Suppose someone removes the guard and subtracts one after
incrementing. Send this buffer to Vox without saving it.

```sh
printf '%s\n' 'let bad i = i + 1 - 1 = i [@@vox.check]' |
  vox diagnose --module bad.ml --stdin --run
```

Expect status 1 and `V110`. At `max_int` the first addition
wraps to `min_int`. The subtraction wraps back. The native
function actually returns true. The check on the first step
still fails. An equality at the end cannot justify an earlier
overflow.

By default `vox diagnose` validates a proposed counterexample
against the typed program. `--run` also calls the compiled function
and checks the operands of the overflowing operation separately.
The optimizer can remove the intermediate computation. Only ask
for execution on code you trust. An editor running `vox lsp`
in this directory can show the witness without executing the
application.

If Vox can't prove one function, `--run` still tries your properties
on small inputs. A property that fails tells you more than the missing
proof, so you see that one first.

```sh
cd -
```

Next, [write a rule independently](GUIDE.md#a-decision-with-an-independent-rule),
[work with trees](GUIDE.md#a-module-of-your-own), or
[finish an open goal yourself](GUIDE.md#finish-an-open-goal).

## Did I read the right item?

You have an immutable array of product IDs. A request for the
second one returns the first. The server stays up. Every array
access is in bounds.

A bounds check can tell us whether a read is safe. To find the
bug we need to ask **which item did the caller get?** We can
state that rule in the same language we used for the lookup.

Use this checkout's `vox` with [AnTT configured](GUIDE.md#configure-antt-once).
Start in an empty directory.

**Still setting up AnTT?** Once you have the
[OxCaml switch](GUIDE.md#set-up-the-switch) and `vox` on your
path, try `vox diagnose --module lookup.ml` in place of each
check below. You can find and replay this bug locally without
AnTT or a Linux host. A clean diagnostic means only that Vox
found no problem. Run `vox check lookup.ml` with AnTT to get
the proof.

```sh
mkdir lookup-demo
cd lookup-demo
```

### Run a check before writing a specification

Save this deliberately faulty function as `lookup.ml`.

```ocaml
let read (a : int iarray) i =
  if 0 <= i && i < Iarray.length a then Some (Iarray.get a 0)
  else None
```

```sh
vox check lookup.ml
```

The check passes. Vox says `safety by Vox` and `Safety only.`
The guard proves the array has at least one element when we
read it. Zero is a valid index. Nothing so far says which
element to choose.

### Put the promise in the signature

Save the public interface as `lookup.mli`.

```ocaml
val right :
  int iarray -> int ->
  int option -> bool

val read :
  int iarray -> int -> int option
  [@@vox.ensures right]
```

The predicate `right` takes the same arguments as `read`,
then the answer. Its last argument comes from the implementation.
Vox has to prove that `right a i (read a i)` returns true whenever
you can call `read`.

Put this predicate **above** the faulty function in `lookup.ml`.
Keep the mistake in place.

```ocaml
let right (a : int iarray) i answer =
  match answer with
  | None -> i < 0 || Iarray.length a <= i
  | Some v -> 0 <= i && i < Iarray.length a && v = Iarray.get a i
```

If there is no answer, the index must be out of range. If there is
an answer, the index has to exist and the answer has to equal the
value there. We check that the index exists before reading even
in the specification. Vox checks that code too.

```sh
vox check lookup.ml
```

This time `V110` points at `read`. In the counterexample
`a = [: 0; 1 :]` and `i = 1`. The implementation returns
`Some 0`. You can evaluate `right` in your head. It compares
zero with the one stored at index one.

The check found this input in the model. To run the compiled
function on that input, use the command in the diagnostic.
Only run code you trust.

```sh
vox diagnose --module lookup.ml --run
```

Look for `Native test right returned false` and `Native call produced Some 0`.
The exit status is still 1. Reproducing a bug is a useful failure.

### Fix the code and keep the test

Change the zero to `i` in the implementation. Here is the complete
corrected `lookup.ml`.

```ocaml
let right (a : int iarray) i answer =
  match answer with
  | None -> i < 0 || Iarray.length a <= i
  | Some v -> 0 <= i && i < Iarray.length a && v = Iarray.get a i

let read (a : int iarray) i =
  if 0 <= i && i < Iarray.length a then Some (Iarray.get a i)
  else None
```

```sh
vox check lookup.ml
vox check lookup.ml
```

Expect two claims and `read ensures right`. Both AnTT kernels
checked the generated proofs. The second run can reuse that
evidence. Keep the two source files and put the same check in CI.
This covers empty arrays, negative indices, both ends of the
machine integer range, repeated IDs and all other inputs to the
model. It leaves the compiler, the translation and the runtime
in the [trusted base](VERIFIED_OXCAML.md#provers-and-trust).

If you get `V302` instead of `V110`, Vox has an open obligation.
An open obligation alone cannot tell you that the program is
wrong. Start by checking the condition, then try a smaller
function or an explicit guard. You can ask for
[a proof obligation](GUIDE.md#finish-an-open-goal) when needed.

If `V501` names a generated file such as `Code/Parallel.antt`,
AnTT could not check code supplied by Vox itself. Your
proof may never have been reached. Keep the failing input
and the diagnostic with its file name, line and column
when reporting the problem.

### If you are coming from Rattle

[Rattle's vector accessor](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/tests/programs/vec/vec/src/lib.rt)
requires a valid index. It returns a reference and reasons about
the storage behind it. Our `read` accepts any integer and returns
an option. The difference is a choice you also get to make in
OxCaml. To let the caller establish the bound and return an
integer directly, try [the version with a precondition](examples/contracts/counts.mli).

The recurring question is who can establish a fact most easily.
If a caller already has the array length, ask the caller. If
the index comes from an untrusted input, return an option and
specify when it may be empty.

## A decision with an independent rule

A training site has one free seat. Ada's invitation has expired.
Ben has no invitation. Cleo and Dana both qualify. We want the
first eligible person in the queue, even if Dana's worker finishes
first. Write the admission rule, prove it, then give it to the
parallel library.

| Who | What goes in the project |
| --- | --- |
| You, in OxCaml | The decision and an independent rule in `decision.ml`, and the parallel caller in `main.ml` |
| You, in AnTT | An extra law and its proof in `decision.antt` |
| Vox | A model read from the compiler, four proof cases and a report |
| AnTT | An elaborated proof checked by two kernels |

### Start with the decision

Make a new folder and save this as `decision.ml`.

```sh
mkdir first-vox
cd first-vox
```

```ocaml
let wanted granted expired = granted && not expired

let keep granted expired =
  match granted, expired with
  | false, false -> false
  | false, true -> false
  | true, false -> true
  | true, true -> false

let agrees granted expired =
  keep granted expired = wanted granted expired
[@@vox.check]
```

`keep` lists the four cases, so that we can inspect every answer.
An invitation is necessary. An expired invitation is useless.

### State the rule independently

`wanted` says the same in one formula. It describes what you want
without copying the table. Writing the same mistake in both would
still leave you with a valid proof of the wrong rule. `agrees`
compares the two, and `[@@vox.check]` asks for a proof that it
is always true.

```sh
vox check decision.ml
```

Expect one claim, `agrees  property by Vox`. The two helpers have
no claim of their own.

### Add a law of your own

A person without an invitation is turned away, whatever the
expiration flag says. Write that in `decision.antt`. The name
is `law_` and the function. The first line is a promise to the caller and
the other two are your proof.

```antt
from std.Bool use Bool, false, true
from std.Path use ◌≡◌, refl

law_keep : (expired : Bool) → Code.keep false expired ≡ false
law_keep false = refl
law_keep true = refl
```

Read `→` from left to right. The symbol `≡` asks for equality.
`refl` proves it when both sides compute to the same value, so each
line looks at one row of the decision. Now `vox check decision.ml`
reports two claims, without axioms.

### Inspect what Vox wrote

```sh
vox model decision.ml
```

Vox reads the typed match that the compiler turned into the object
file. Find `keep` in the output, then the proof of your property.

```antt
pub check_agrees : (p₀ : Bool) → (p₁ : Bool) → agrees p₀ p₁ ≡ true
check_agrees false false = refl
check_agrees false true = refl
check_agrees true false = refl
check_agrees true true = refl
```

Look at the last line. `keep` gives the last branch of your
program, and `wanted` computes `true && not true`. Both are
`false`, so `agrees` is `true`. If the branch returned `true`,
`refl` would fail there.

### Run the checked decision in parallel

Save this as `main.ml`.

```ocaml
let () =
  let requests = [: ("Ada", true, true); ("Ben", false, false);
                   ("Cleo", true, false); ("Dana", true, false) :] in
  let names = Aurox.Ordered.filter_map ~jobs:2 ~grain:2 ~limit:1
      (fun (name, granted, expired) ->
         if Decision.keep granted expired then Some name else None)
      requests in
  List.iter print_endline names
```

The array between `[:` and `:]` is immutable. The callback returns
one name or none. Two workers can process two rows each. The library
takes the first result in input order. `vox build` prints the folder
with the object that was checked. With [the library
installed](GUIDE.md#install-the-library-and-the-command), link it.

```sh
dir=$(vox build decision.ml) &&
ocamlfind ocamlopt -package aurox -linkpkg \
  -I "$dir" "$dir/decision.cmx" main.ml -o first &&
./first
```

You should see `Cleo`. AnTT proved the decision. The library supplies
the order guarantee. You still have to read the few lines of
`main.ml` that connect them. For instance, silently swapping the two
arguments at the call site could invalidate the application while
the theorem about `keep` remained true.

### Make a mistake on purpose

Edit the last case of `keep` to return `true`, and leave the rule
alone.

```sh
vox diagnose decision.ml --run
```

Vox answers with `V110` and the case that you broke,
`Decision.agrees true true returned false`. Restore the decision
and change `≡ false` in `decision.antt` to `≡ true`. `vox check`
now accepts the four generated cases and refuses your proof of the
law with `V302`. A failed check leaves no object to link.

The [complete example](examples/first/) and [its test](examples/first/test.t)
have both mistakes.

## A module of your own

A signal cycles through Stop, Wait and Go. No matter which state
we start in, three steps should take us back to it. A hold should
block a step even if the signal is enabled. Can we check both rules
without writing any AnTT?

Use Vox 0.4.0 or later. Follow the
[installation](GUIDE.md#install-the-library-and-the-command) and
[AnTT setup](GUIDE.md#configure-antt-once) above. You can try
`vox model` with just the OxCaml tools. Start in a new directory.

```sh
lab=$(mktemp -d "${TMPDIR:-/tmp}/my-vox.XXXXXXXX")
cd "$lab"
```

### Ask for a proof in OxCaml

Create `signals.ml`. Give `drive` a starting state and a list of
commands. Each command has two flags, enabled and held. The last
two functions express properties we want checked for every input.

```ocaml
type aspect = Stop | Wait | Go

let next a =
  match a with
  | Stop -> Wait
  | Wait -> Go
  | Go -> Stop

let advance enabled held current =
  let ready = enabled && not held in
  if ready then next current else current

let rec drive start = function
  | [] -> start
  | (enabled, held) :: rest ->
      let later = advance enabled held start in
      drive later rest

let cycles a = next (next (next a)) = a [@@vox.check]

let hold_blocks enabled a = advance enabled true a = a [@@vox.check]
```

The file is ordinary OxCaml. You can call `cycles Go` at runtime.
The attribute `[@@vox.check]` also asks Vox to prove that this
Boolean function always returns true. Here every input is a
Boolean or a variant with just three constant constructors.
[Later we’ll let the constructors carry values](GUIDE.md#which-readings-can-we-use).

```sh
vox model signals.ml
vox prove signals.ml --out automatic
cat automatic/Code.antt
```

Vox compiles the file once in a temporary directory. From that
compilation it gets a native object and a typed tree. The tree
distinguishes names that happen to have the same spelling.
In the generated file find `next` and then `check_cycles`. The
first describes what the code does. The second asks a question
about it. The three cases come from the constructors of
`aspect`. The expected answer comes from the word **true** in
the meaning of the attribute. Both AnTT kernels check the result.
The second property has six cases. Check two claims, nine cases
in all, without writing a proof file.

Change `enabled && not held` to `enabled || not held` and run
`vox prove signals.ml --out mistake`. Think about an enabled
signal that is on hold. The new `advance` takes a step. The proof
of `hold_blocks` fails. Look at the failed case, undo the change
and use a fresh output directory for the next check.

### Prove a law about a list of any length

There are infinitely many possible command lists. We can still
prove that inserting a held command at the front has no effect.
Create `signals.antt` beside `signals.ml`.

```antt
from vox.Code use aspect, drive
from std.Bool use Bool, true
from std.List use List, ◌∷◌
from std.Path use ◌≡◌, refl

law_drive : (a : aspect) (commands : List (Bool × Bool)) →
  drive a ((true, true) ∷ commands) ≡ drive a commands
law_drive a commands = refl
```

`vox.Code` contains your translated definitions. The letter `a`
stands for an arbitrary state. The argument `commands` stands for
an arbitrary finite list. On the left, `drive` takes one step,
`advance` leaves the state alone and the remaining call is exactly
the expression on the right. This is why `refl` works. No sampling
of lists and no induction are needed here.

```sh
vox prove signals.ml --out mixed
cat mixed/Lib.antt
```

The two automatic properties still run. The third claim is your
law. A function can have a proof even when you cannot enumerate
its inputs. If you wrote `law_drive` about some unrelated
function, Vox would refuse the result. It requires the conclusion
to mention the compiled `drive`. It cannot tell you whether that
conclusion is useful. For instance, an equation repeating the same
expression on both sides can be true and tell us very little.

### Put a proof request on the public interface

Someone using the signal need only know the states, how to run a
list of commands and the two properties. Save this as `signals.mli`
beside the other two files.

```ocaml
type aspect = Stop | Wait | Go

val drive : aspect -> (bool * bool) list -> aspect [@@vox.law]
val cycles : aspect -> bool [@@vox.check]
val hold_blocks : bool -> aspect -> bool [@@vox.check]
```

Remove the two `[@@vox.check]` attributes from `signals.ml`.
Leave the Boolean functions in place. The interface now asks
Vox to prove them. If the same check appears on both the
implementation and the signature, Vox checks it once.

```sh
vox model signals.ml
vox prove signals.ml --out public
vox verify --module signals.ml public
```

Find `advance` and `drive` in `public/Code.antt`. Both functions
still do their work. Only `drive` has `pub`. The handwritten proof
can import it and compute with it. Trying to import `advance`
from the same file now fails.

The `[@@vox.law]` on `drive` requires a checked `law_drive` in
`signals.antt`. Temporarily rename that file and try a fresh
proof. The two automatic checks would pass by themselves. Vox
points to the interface and refuses to publish a result without
the requested theorem. Restore the file before continuing.

This marker fixes the name of the law. Read the actual statement
in `signals.antt` to decide whether it says what you need. The
published interface to a client and the computational steps a
proof uses to establish a law have different jobs.

### When we need induction

A file browser stores its panes in a tree. Split a pane and a
leaf becomes a branch with two children. A mirror exchanges left
and right at **every** split. The leaf could hold a filename,
a number or even another tree. Its type stays a parameter.
Write `shapes.ml` in the same directory.

```ocaml
type 'a tree =
  | Leaf of 'a
  | Branch of 'a tree * 'a tree

let rec mirror t =
  match t with
  | Leaf x -> Leaf x
  | Branch (left, right) -> Branch (mirror right, mirror left)

let rec leftmost = function
  | Leaf x -> x
  | Branch (left, _) -> leftmost left

let rightmost t = leftmost (mirror t)
```

Run `vox model shapes.ml`. Each recursive call of `mirror` uses
one of the two children. This gives us the shape of the proof.
Mirroring a leaf twice leaves it alone. Mirroring a branch twice
puts the two children back in the original positions, each still
mirrored twice. Apply the same law to the smaller left tree and
then to the smaller right tree. Write `shapes.antt`.

```antt
from vox.Code use tree, Leaf, Branch, mirror, leftmost, rightmost
from std.Path use ◌≡◌, refl, ap, ◌∙◌

mod _ {A : Type 0} where
  law_mirror : (t : tree A) → mirror (mirror t) ≡ t
  law_mirror (Leaf x) = refl
  law_mirror (Branch l r) =
    ap (λ x. Branch x (mirror (mirror r))) (law_mirror l) ∙
    ap (Branch l) (law_mirror r)

  law_rightmost : (t : tree A) → rightmost (mirror t) ≡ leftmost t
  law_rightmost t = ap leftmost (law_mirror t)
```

`ap` carries an equality through a function. First vary the left
child while fixing the right child. Then fix the restored left
child and vary the right. The middle dot joins the two equalities.
This proves the result for trees of every finite depth. The second
law reuses the first by applying `leftmost` to its two sides.

```sh
vox prove shapes.ml --out checked
vox verify --module shapes.ml checked
```

The second command compares the saved report with your local files
without running a prover. It detects edits after a successful run.
For a result supplied by someone else, run the proof yourself.

Try substituting `mirror right` for `mirror left` in the branch.
The program still has the same type, yet a branch with different
children loses one child. Check again with `--out lost`. The same
proof fails. Restore the source. A failed attempt keeps diagnostics
and publishes no linkable object.

### Use the result on several domains

Save this caller as `main.ml`.

```ocaml
let () =
  let open Shapes in
  let tree = Branch (Leaf "a", Branch (Leaf "b", Leaf "c")) in
  let trees = [: tree; mirror tree; Leaf "d" :] in
  let ends = Aurox.Parallel.init ~jobs:3 ~grain:1 (Iarray.length trees)
    (fun i -> rightmost (Iarray.get trees i)) in
  Iarray.iter print_endline ends
```

```sh
ocamlfind ocamlopt -package aurox -linkpkg -I checked \
  checked/shapes.cmx main.ml -o forest
./forest
cd -
```

Expect three lines, `c`, `a` and `d`. The compiler links the exact
object whose typed tree was checked. The proof of `mirror` holds for
the mathematical tree. The library supplies the order of results.
You still owe the argument that the caller provided the right
trees, length and indices, and that each call has enough stack
and memory. Each of those three responsibilities can go wrong
independently.

The file path accepts a growing subset of OxCaml. For example,
it refuses a `try`, a mutable array, an unrecognized call and a
match with a missing arm. Where the code raises an exception,
Vox proves that no input gets there. A function may call itself
where Vox can see that the calls end. The compiler,
the translation and the representation of finite immutable data
remain trusted. Neither a Lean process nor an AnTT process runs
in the resulting executable. Run `make vox-programs JOBS=4` at
the root to exercise the [complete projects](examples/programs/)
with the standalone command.

## A proof that survives a change of library

A wire carries one bit. An adapter can invert the bit or leave it
alone. A signal passes a series of adapters on the way out, then
passes the same ones in reverse order on the way back. Can we
guarantee that the signal returns unchanged?

The answer depends on one law. Applying the adapter twice must
restore the original bit. A circuit designer can use that law
without knowing how the adapter works.

Use Vox and the AnTT setup from the previous
chapter. Start in a fresh directory. You choose the module names. Keep each
implementation, interface and proof together under one stem.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/circuit.XXXXXXXX")
cd "$work"
```

### Start with an automatic proof

First try a simpler problem. A library offers three Boolean
operations. The client uses two. Save the public operations as
`bits.mli`.

```ocaml
val mask : bool -> bool -> bool
val untouched : bool -> bool
val invert : bool -> bool
```

Save the implementation as `bits.ml`. The definitions appear
in a different order.

```ocaml
let invert x = not x
let mask a b = a && b
let untouched (b : bool) = b
```

In `wave.ml`, decide whether an output can be high. A high output
requires the switch to be on and the inverted input to be high.
The last line states both implications.

```ocaml
type state = On | Off
let has = function On -> true | Off -> false
let correct s b =
  let a = Bits.invert b in
  let both = Bits.mask (has s) a in
  (not both || a) && (not both || has s) [@@vox.check]
```

```sh
vox model wave.ml --using bits.ml
vox prove wave.ml --using bits.ml --out wave
cat wave/Link.antt
```

Find the two parameters of the generated model. The first
stands for `mask`, the second for `invert`. Signature order
determines their order. The compiler tells Vox precisely which
operation each call uses, even though `invert` is called first.
There is no parameter for `untouched`. The theorem in
`Link.antt` applies the client to the two compiled operations.
AnTT computes the four combinations of switch state and input.
You wrote only OxCaml.

### Check the adapter

Now give the circuit its library. Save this one-line interface
as `polarity.mli`. The marker requires a named theorem.

```ocaml
val convert : bool -> bool [@@vox.law]
```

Save the inverting adapter as `polarity.ml`.

```ocaml
let convert b = not b
```

The theorem in `polarity.antt` specifies that two conversions
cancel. The two equations prove it for the two possible inputs.

```antt
from Code use convert
from std.Bool use Bool, true, false
from std.Path use ◌≡◌, refl

pub law_convert : (b : Bool) → convert (convert b) ≡ b
law_convert true = refl
law_convert false = refl
```

```sh
vox prove polarity.ml --out adapter
```

This library can be verified independently. The relative import
`from Code` finds its own generated definitions when the library
is used inside a larger project. The `pub` on the theorem allows
the code that joins the two proofs to use it.

### Prove the circuit once

In `circuit.mli`, expose the round trip and a Boolean test of
its result.

```ocaml
val trip : bool -> bool list -> bool
val restored : bool -> bool list -> bool [@@vox.law]
```

Save the implementation as `circuit.ml`. Each entry in the list
describes a position on the route. A true entry means there is
an adapter. A false entry is a plain wire. The inner conversion
happens on the way out. The outer conversion happens on the way
back.

```ocaml
let rec trip level = function
  | [] -> level
  | true :: rest ->
      Polarity.convert (trip (Polarity.convert level) rest)
  | false :: rest -> trip level rest

let restored level path =
  if level then trip level path else not (trip level path)
```

A finite list can have any length. This time there is no last
test case. Use induction in `circuit.antt`.

```antt
from std.Bool use Bool, true, false, not
from std.List use List, [], ◌∷◌
from std.Path use ◌≡◌, ap, ◌∙◌, refl
from vox.Client use trip, restored

mod _ (convert : Bool → Bool)
      (cancel : (b : Bool) → convert (convert b) ≡ b) where
  back : (b : Bool) (path : List Bool) → trip convert b path ≡ b
  back b [] = refl
  back b (false ∷ rest) = back b rest
  back b (true ∷ rest) =
    ap convert (back (convert b) rest) ∙ cancel b

  pub law_restored :
    (b : Bool) (path : List Bool) → restored convert b path ≡ true
  law_restored true path = back true path
  law_restored false path = ap not (back false path)
```

The `mod _` line asks us to assume an arbitrary operation and
a proof that using it twice cancels. The name `cancel` is local
to this proof. There is no reference to `Polarity` here.

An empty route leaves the bit alone. A plain wire lets us use
the proof for the shorter route. For an adapter, start the
shorter route with the converted bit. By induction we get that
same converted bit back. Apply the outside conversion to both
sides with `ap`. The middle dot joins this equality to the
adapter law. We have recovered the original bit.

The last two lines translate this result back into the Boolean
test in OxCaml. In particular, when the original bit is false,
the test negates the returned bit.

```sh
vox model circuit.ml --using polarity.ml
vox prove circuit.ml --using polarity.ml --out inverted
vox verify --module circuit.ml --using polarity.ml inverted
cat inverted/Link.antt
```

Read the three statements reported by Vox.

| Statement | What it establishes |
| --- | --- |
| `Link.Provider.law_convert` | Two applications of this adapter cancel. |
| `Proof.law_restored` | For every operation satisfying that law, the test holds for every bit and every finite route. |
| `Link.linked_restored` | The test holds for these two compiled modules. |

Vox generated the last proof by supplying the first theorem and
its operation to the second. The adapter lives in a private
module. The client proof cannot inspect its body. If the adapter
offers only the true statement that `convert b` equals itself,
AnTT cannot use it to prove that two conversions cancel.

### Run both versions

Save the following driver as `main.ml`. The path function reads
successive bits until it reaches the leading one. The integers
from 1 through 4,095 enumerate every route of length zero through
eleven once. Each route runs at both initial levels.

```ocaml
let rec path n =
  if n = 1 then []
  else (n land 1 = 1) :: path (n lsr 1)

let () =
  let paths = (1 lsl 12) - 1 in
  let results = Aurox.Parallel.init ~jobs:8 ~grain:64 (2 * paths)
      (fun i ->
        let level = i land 1 = 1 in
        let wires = path (1 + i / 2) in
        Circuit.trip level wires = level && Circuit.restored level wires) in
  Iarray.iter (fun ok -> if not ok then failwith "lost signal") results;
  Printf.printf "false becomes %b, %d round trips passed\n"
    (Polarity.convert false) (Iarray.length results)
```

```sh
run_circuit() {
  checked="$1"
  ocamlfind ocamlopt -O3 -package aurox -linkpkg -I "$checked" \
    "$checked/polarity.cmx" "$checked/circuit.cmx" main.ml -o run
  ./run
}
run_circuit inverted
```

Expect `false becomes true, 8190 round trips passed`. Replace
only the implementation, leaving both proof files untouched.

```sh
printf '%s\n' 'let convert (b : bool) = b' > polarity.ml
vox prove circuit.ml --using polarity.ml --out straight
cmp inverted/Proof.antt straight/Proof.antt
cmp inverted/Client.antt straight/Client.antt
run_circuit straight
```

Now false stays false. All 8,190 round trips still pass. The two
comparisons are silent because the client equations and proof
are identical. Each build checked its own objects.

Try a third adapter that always returns false. Its OxCaml type
is correct. Its proof fails for true. A failed build supplies
no objects to link.

The proof covers the pure circuit for every finite route. The
native driver exercises the boundary with the parallel library.
It still needs enough stack and memory, and it is responsible
for enumerating the right inputs and inspecting the results.
Run `make vox-circuit JOBS=4` at the repository root to exercise
[the full project](examples/circuit/), including the faulty
versions.

### Build the checked client after an edit

During development, ask for the directory containing the checked
objects. In the directory with `circuit.ml` and `polarity.ml`,
run the following. Restore a working adapter first if you tried
the faulty one.

```sh
set -eu
checked=$(vox build circuit.ml --using polarity.ml)
ocamlfind ocamlopt -O3 -package aurox -linkpkg -I "$checked" \
  "$checked/polarity.cmx" "$checked/circuit.cmx" main.ml -o run
./run
vox build circuit.ml --using polarity.ml --json
```

On the first run Vox checks the project and creates a directory
in `_build/vox`. Use the returned path in your build rule. The
second run checks the same inputs, the current tools and the saved
evidence. Look for `"reused": true`. An edit to the code, interface
or proof selects a different directory. A failed check stops the
shell before the link command. With the supplied [Makefile](examples/circuit/Makefile)
you can simply run `make run`.

Keep this store local and trusted. `vox check` and `vox prove`
take a result from it too, and their first line then says
`Reused local evidence`. For someone else's work, delete
`_build/vox` first. Vox then compiles and checks everything
again. When you want to inspect your own saved result offline,
use `vox verify --module` with the same `--using` argument. It
checks consistency against the local sources and saved evidence
without probing the current compilers or running a prover.

How much time does the second build save? With the inverting
adapter, the median first build took 9.44 seconds on our Mac.
The repeat took 0.96 seconds with four workers. In a Linux VM
on the same machine those times were 9.84 and 1.25 seconds.
Changing the adapter requires a full check again.

The application has a different cost. We ran every route of
length fourteen starting at both levels, a batch of 32,768
calls. The median fell from 4.10 ms in the serial loop to
1.67 ms on eight domains on the Mac. In the VM the best median
was 2.93 ms on four domains, down from 4.44 ms. The faster
batches used more CPU time and memory. [Try it on your machine](benchmarks/programs/INTERFACES.md)
with either adapter. The experiment checks that the object
files match a direct OxCaml build byte for byte.

```sh
cd -
```

## Follow a cursor to the boundary

You are reading an immutable array. The caller gives you a
position and asks for the **next** element. A position can be
negative, the last one in the array, or even `max_int`. You
want a fallback value whenever there is no current element
or no next one.

Use `vox` and the [AnTT setup](GUIDE.md#configure-antt-once)
from the first chapter. Start with a fresh directory.

```sh
lab=$(mktemp -d "${TMPDIR:-/tmp}/vox-cursor.XXXXXXXX")
cd "$lab"
```

Here is `cursor.ml`. The first three functions let you move one
step or test a step. The next reads a neighbor. The last three
describe movement on a ring.

```ocaml
let advance i =
  if i < max_int then i + 1 else i

let retreat i =
  if i > min_int then i - 1 else i

let forward i = advance i >= i

let next items i fallback =
  let n = Iarray.length items in
  if 0 <= i && i < n - 1 then Iarray.get items (i + 1)
  else fallback

let cycle i = (i + 1 [@vox.wrap])
let previous i = (i - 1 [@vox.wrap])
let reversible i = previous (cycle i) = i
```

### Check the guard on the array you read

Take an array of length three. At position one, read position two.
At position two, return the fallback. If the array is empty,
`n - 1` is −1 and the read is unreachable. All those cases get
the right answer with the same guard.

Why bother with `i < n - 1`? Writing `i + 1 < n` would perform
the addition **before** we have a reason to believe it fits.
At `max_int` that comparison can send us into the body with a
negative index. Vox asks about the operations in the guard as well
as those in the selected branch.

The function `cycle` makes a different promise. Its `[@vox.wrap]`
attribute asks for ordinary signed wraparound at that particular
addition. At the largest integer `cycle` returns the smallest one.
The subtraction in `previous` has its own marker. Without it, the
step back from the smallest integer would fail. Each marker is
visible in the proof report.

Save the following interface as `cursor.mli`.

```ocaml
val advance : int -> int [@@vox.law]
val retreat : int -> int
val forward : int -> bool [@@vox.check]
val next : 'a iarray -> int -> 'a -> 'a
val cycle : int -> int
val reversible : int -> bool [@@vox.check]
```

The interface asks for two properties written in OxCaml and
a separate law for `advance`. It keeps `previous` private. Run
`vox model cursor.ml` before writing the law. Look for `advance`
and `Machine.inc`. The model can be read even though the
companion is still missing.

### Ask for more than safety

Our first counter could stand still and meet its specification.
This next law also limits the distance the counter can travel.
It says that, given an input between `lo` and `hi`, the output
`y` is at least `i`, at most its mathematical successor and
at most `hi`. A jump of two can no longer pass unnoticed.
Write `cursor.antt`.

```antt
from std.Int use ℤ, suc_ℤ
from Code.Machine use Le, before, step, same
from Code use advance

law_advance : (lo hi i : ℤ) → Le lo i → Le i hi →
  advance lo hi i (λ y. Le i y × Le y (suc_ℤ i) × Le y hi)
law_advance lo hi i lower upper =
  (λ room. ((before lower (step i), room),
            (step i, same (suc_ℤ i), room)),
   λ full. (same i, step i, upper))
```

There are two parts to the proof term. Read the first with
`room`, the fact that there is room for the next integer. Use
the lower input bound and the step from `i` to its successor
to prove that the addition stays in range. Use the same facts
to show the three inequalities about the result. When the
counter is full, `advance` returns `i`, so equality with itself,
the one-step inequality and the old upper bound suffice.

This still allows a stationary counter. To rule it out, ask
for exactly the movement you intend. To try it in a separate file, save the first
line of `counter.ml` and these two more lines in `moves.ml`.

```ocaml
let moves i = i = max_int || advance i = i + 1
[@@vox.check]
```

Short-circuit evaluation matters. At the largest integer the
left side is true, so the addition on the right never runs.
Run `vox prove moves.ml`. Then replace `then i + 1` with
`then i` and run it again. Expect a counterexample at `i = 0`.
Now check the original cursor and its separate law.

```sh
vox prove cursor.ml --out checked
vox verify --module cursor.ml checked
```

Expect eight claims. Vox wrote seven proofs. One checks the
private helper. Two prove the marked Boolean properties. You
supplied the eighth, `law_advance`. Compare `checked/Code.antt`
and `checked/Lib.antt`. The first file comes from the compiler
and proof search. The second imports that code and contains
your proof.

### Run at both ends of the signed range

Save this native test as `main.ml`. It computes expected values
with 64-bit arithmetic, wide enough to hold the successor and
predecessor of any signed OxCaml `int` on this target.

```ocaml
(* The client is an independent native test. Use wider arithmetic
   for the reference so the boundary belongs to the data. *)
let arrays =
  Iarray.init 128 (fun n -> Iarray.init n (fun k -> 1000 * n + k))

let index n = function
  | 0 -> min_int
  | 1 -> min_int + 1
  | 2 -> max_int - 1
  | 3 -> max_int
  | 4 -> n - 1
  | 5 -> n
  | 6 -> n + 1
  | 7 -> n - 2
  | k -> k - 260

let check slot =
  let n = slot mod 128 in
  let i = index n (slot / 128) in
  let next = Int64.succ (Int64.of_int i) in
  let prev = Int64.pred (Int64.of_int i) in
  let after = Int64.min (Int64.of_int max_int) next in
  let before = Int64.max (Int64.of_int min_int) prev in
  let neighbor =
    if next > 0L && next < Int64.of_int n then 1000 * n + Int64.to_int next
    else -1 in
  Cursor.advance i = Int64.to_int after &&
  Cursor.retreat i = Int64.to_int before &&
  Cursor.forward i && Cursor.reversible i &&
  Cursor.cycle i = Int64.to_int next &&
  Cursor.next (Iarray.get arrays n) i (-1) = neighbor

let () =
  let results = Aurox.Parallel.init ~jobs:8 ~grain:128 65_536 check in
  if not (Iarray.for_all Fun.id results) then failwith "bad cursor";
  Printf.printf "%d cursor checks passed\n" (Iarray.length results)
```

```sh
ocamlfind ocamlopt -O3 -package aurox -linkpkg -I checked \
  checked/cursor.cmx main.ml -o run
./run
```

Expect `65536 cursor checks passed`. This client exercises the
checked functions on several domains. The proof is about the
functions in `cursor.ml`. The caller still owns the choice of
test inputs and comparison with the independent calculation.

**How much work should one result represent?** In this example
we only need to know whether every check passed. We can keep one
Boolean per position, or test a group and return one Boolean for
the whole group. With 262,144 positions on the development Mac,
publishing a Boolean per position took 6.06 ms serially and
9.42 ms on eight domains. Combining 256 checks per Boolean took
2.57 ms serially and 0.45 ms on eight domains. These are medians
with a pool for the parallel runs. Grouping helps because this
caller can discard the individual answers. A caller that needs
every answer has a different contract. See the
[measurements and code](benchmarks/programs/BOUNDS.md).

### Can the second read disagree?

Write `arrays.ml` beside the cursor. This module is independent
and needs no proof file.

```ocaml
let lookup table i =
  if 0 <= i && i < Iarray.length table then Iarray.get table i
  else -1

let follow table i = lookup table (lookup table i)

let same_slot table i j =
  i <> j || lookup table i = lookup table j
[@@vox.check]

let same_tag (flags : bool iarray) i j =
  let n = Iarray.length flags in
  if 0 <= i && i < n && 0 <= j && j < n then
    let a = Iarray.get flags i in
    let b = Iarray.get flags j in
    a = b || i <> j
  else true
[@@vox.check]

let with_sentinel items = Iarray.length items + 1
```

```sh
vox prove arrays.ml --out reads
vox verify --module arrays.ml reads
```

In `follow`, the result of the first read becomes the next index.
Even a valid cell can contain a negative integer. The second
lookup must check its own bounds.

Read `same_tag` carefully. It looks at the two cells *before*
it compares the indices. If the flags disagree, the indices must
differ. Vox uses the fact that any two valid reads of one immutable
array at equal indices agree. The theorem would fail for two
arbitrary arrays.

In `reads/Code.antt`, find `safe_with_sentinel`. The proof needs
one extra assumption. The maximum array length plus one must still
fit in a signed integer. Vox records this in the checked statement
and compares it to the limits captured from the target.

### Finish an open goal

We have two switches on the front panel. We want to prove that
if the selected switch is on, at least one of the two is on.
Use `choice.ml` to write that implication. The tests at the
top check that both switches exist and the index selects one
of them.

```ocaml
let covered flags i =
  if 0 <= i && i <= 1 && 1 < Iarray.length flags then
    if Iarray.get flags i then
      Iarray.get flags 0 || Iarray.get flags 1
    else true
  else true
[@@vox.check]
```

```sh
vox prove choice.ml --out first-attempt
```

Expect `V302`. Vox knows the bounds on `i`. It can read each
cell safely. Its automatic search leaves the question of which
of two switches was selected open. That is different from the
overflow with a reproducible input. Now supply the missing
argument without changing the program or weakening the question.

```sh
vox model choice.ml --goal covered >choice.antt
cat choice.antt
vox prove choice.ml --out unfinished
```

This second deliberate failure prints the AnTT context at the
`?`. Both attempts exit with status 1 and neither publishes a
linkable object. The comments in the template show what Vox
requires. The last two lines give a declaration and a place
to write the proof. Keep the type `Code.Goal_covered` intact.
We can rename the local arguments to make the reasoning easier
to read. Replace the contents of `choice.antt` with this proof.

```antt
from std.Int use ℤ, pos, suc_ℤ
from std.Nat use zero
from std.Path use refl
from Code.Machine use step, same, before, raise, total, split,
  conflict, sameCell, transportBit

abbrev z : ℤ
z = pos zero
abbrev one : ℤ
one = suc_ℤ z

proof_covered : Code.Goal_covered
proof_covered lo hi _ _ cap _ _ a _ _ i _ _ =
  (λ low. (λ high. (λ room.
    ((low, before (raise high) room), λ at_i.
      split (a.1 i at_i)
        (λ hit.
          ((same z, before (step one) room), λ at_z.
            split (a.1 z at_z) (λ _. refl) (λ miss.
              ((step z, room), λ at_one.
                total i z
                  (λ left. conflict miss
                    (transportBit (sameCell a i z at_i at_z left low) hit))
                  (λ right. transportBit
                    (sameCell a i one at_i at_one high right) hit)))))
        (λ _. refl)),
    λ _. refl), λ _. refl), λ _. refl)
```

Follow just the interesting path. We have `low` and `high`
showing that `i` lies between zero and one and `room` showing
that both indices exist. The selected cell is true, witnessed by
`hit`. Reading the first switch gives false, witnessed by `miss`.
We must now show the second switch is on.

`total i z` separates two cases. If `i` is at most zero, it is
zero by `low`. The observation `hit` contradicts `miss`. Otherwise
`i` is at least one and therefore one by `high`. The observation
`hit` belongs to the second switch. In each case `sameCell`
proves the two reads agree and `transportBit` carries an observed
value across that equality.

```sh
vox prove choice.ml --out complete
vox verify --module choice.ml complete
```

Look for `proof_covered`. Vox wrote the entire proposition.
You wrote the argument that proves it. If you try assuming
the proposition and giving it back unchanged, you have proved
an implication with an extra hypothesis. Vox rejects that
type even when AnTT accepts the implication.

| You want to… | Write… |
| --- | --- |
| Protect every executed arithmetic step and array read | The guarded program in `.ml` |
| State a Boolean property | A function marked `[@@vox.check]` in the implementation or signature |
| Finish the generated goal for `f` | `proof_f : Code.Goal_f` in the companion |
| Add a theorem with a different statement | `law_f` in the companion |

The editor marks a supplied term with the informational code
`V303`. A fresh `vox check FILE.ml`, `vox build FILE.ml` or
`vox prove FILE.ml` runs both AnTT kernels on the term.
All three can reuse checked evidence. Ordinary files,
hand proofs and native execution here need no Lean.

```sh
cd -
make vox-bounds JOBS=4
```

The installed package test also tries an axiom, a weakened proof,
a changed lookup, a guard on a different array and edits to the
saved target. You can inspect [the examples](examples/bounds/)
and [the assumptions](ARCHITECTURE.md#signed-arithmetic-and-immutable-reads).

This arithmetic fragment accepts one module with an optional
signature. It supports signed addition, subtraction, negation,
comparisons, local calls, conditionals and immutable array reads.
[Check a window](GUIDE.md#how-far-does-a-window-reach) to see
larger expressions. [Pixel offsets](GUIDE.md#which-channel-did-we-read)
use multiplication by a signed integer literal. Later chapters
have products of two values, division, and arithmetic in a
function that calls itself. Mutable arrays still need
translation rules. An unsupported construct
produces `V201`. Do not infer anything about it from another
function that happens to pass.

## Put the parallel call in your module

A weather station sends a batch of signed readings. An adjustment
moves each reading up by one and saturates at the machine limit.
A separate check rejects a negative reading or the missing value
`max_int`. Two bad readings can land on different workers.
Which one will the caller hear about?

In the cursor exercise the test harness called the scheduler.
This time **the file you give to Vox contains the parallel call**.
Use the Vox checkout, with the [compiler and command on
your path](GUIDE.md#build-and-run-vox) and [AnTT configured](GUIDE.md#configure-antt-once).

```sh
lab=$(mktemp -d "${TMPDIR:-/tmp}/vox-samples.XXXXXXXX")
cd "$lab"
```

### Give the worker an index

Save this as `samples.ml`. Start by reading just `adjust`. The
arguments to `init` give a ceiling of eight domains, groups of
64 positions, a result length and a function from one position
to one value. The scheduler supplies an index `i` in the range
from zero up to the length, excluding the length itself.

```ocaml
let raise_one x = if x < max_int then x + 1 else x

let adjust readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i -> raise_one (Iarray.get readings i))

let monotone readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      x <= raise_one x)

let peaks (left : int iarray) right =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length left)
    (fun i ->
      let x = Iarray.get left i in
      if i < Iarray.length right then
        let y = Iarray.get right i in
        if x < y then y else x
      else x)

let accept readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      if x < 0 then invalid_arg "negative reading"
      else if x = max_int then invalid_arg "missing reading"
      else x)

let copy readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i -> Iarray.get readings i)
```

Vox gets the worker's bounds from the length argument. In `peaks` they
justify the read of `left`. They say nothing about the
length of `right`, so we test that separately. Both names can
refer to the same immutable array. The annotation on `left`
makes the comparison an integer comparison in the implementation.
With no annotation, OxCaml infers a more general comparison.

Try the program before adding any other file.

```sh
vox model samples.ml
vox prove samples.ml --out initial
```

Find `Code.safe_adjust` in the result. Vox generates an AnTT
description of the computation and checks every read and
arithmetic step. The statement also says that for every
permitted schedule the returned values are in sequential order.
The automatic safety proof of `monotone` still permits either
Boolean result. We have yet to ask for every answer to be true.

### Ask for an array of true answers

Save this public interface as `samples.mli`. The helper
`raise_one` stays private. Its own safety still matters.

```ocaml
val adjust : int iarray -> int iarray
val monotone : int iarray -> bool iarray [@@vox.check]
val peaks : int iarray -> int iarray -> int iarray
val accept : int iarray -> int iarray
val copy : 'a iarray -> 'a iarray [@@vox.law]
```

The marker on `monotone` requires a true result at **every**
position, with no exception. The marker on `copy` asks the author
for a theorem. Run `vox model samples.ml` again to see what
Vox generated. We want to say that, for any element type and
each input index, the value at that output index is precisely the
input element.

Save the following as `samples.antt`.

```antt
from std.Int use ℤ, pos
from std.Nat use zero, zero-le, suc-le-suc
from std.Path use ◌≡◌
use Code.Machine
use Code.Parallel

abbrev copied :
  {A : Type 0} → Machine.Buffer A → ℤ → Parallel.Reply A → Type 0
copied a i = Parallel.ensures
  (λ x. (p : Machine.Index a.0 i) → x ≡ a.1 i p) ⊥

law_copy : (A : Type 0) (lo hi : ℤ) (a : Machine.Buffer A) →
  Machine.Le (pos zero) a.0 →
  Parallel.Verified (Code.copy lo hi a) (copied a)
law_copy A lo hi a n =
  Parallel.verify (Code.copy lo hi a) (copied a) n
    (suc-le-suc zero-le) (suc-le-suc zero-le)
    (λ i live. (live, λ p q.
      Machine.sameCell a i i p q (Machine.same i) (Machine.same i)))
```

`copied` is our relation between an index and its result. A
success must equal the input read at that index. The empty type
`⊥` rules out an error. `law_copy` names the compiled function
and supplies this stronger relation. We pass the length bound
and the two proofs that the worker count and grain are positive.
At the last line, `live` lets us read the cell. `sameCell` proves
that the value is independent of which proof of the bounds we
use. No assumption about a particular worker or execution order
appears in our proof.

```sh
vox prove samples.ml --out checked
vox verify --module samples.ml checked
```

Expect 19 claims. Six come from the functions in the module,
including `Code.check_monotone`, one is `law_copy`, and twelve
are scheduler theorems. Inspect `checked/Code.antt` for the
generated program and automatic proofs and `checked/Lib.antt`
for the companion. The `parallel` entry in `checked/result.json`
shows the captured parameters, failure sites and assumptions.
Parameter numbering starts at zero. Both AnTT kernels check
the project. Neither Lean nor a theorem prover is needed to run it.

### Which reading wins?

Write this caller in `main.ml`.

```ocaml
let failure early late =
  let readings = Iarray.init 1_024 (fun i ->
    if i = 70 then early else if i = 513 then late else 42) in
  match Samples.accept readings with
  | _ -> failwith "expected an invalid reading"
  | exception Invalid_argument message -> message

let () =
  let readings = Iarray.of_list [41; max_int] in
  let values = Samples.adjust readings in
  Printf.printf "first %d, last at limit %b\n"
    (Iarray.get values 0) (Iarray.get values 1 = max_int);
  Printf.printf "%s\n" (failure (-1) max_int);
  Printf.printf "%s\n" (failure max_int (-1))
```

The check produced the two matching runtime units beside the
client object. Link those units once, in the order Vox printed.

```sh
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/samples.cmx main.ml -o run
LEANOX_MAX_DOMAINS=1 ./run
LEANOX_MAX_DOMAINS=8 ./run
```

Each run prints

```text
first 42, last at limit true
negative reading
missing reading
```

Index 70 is in the second chunk and 513 is in the ninth.
The earlier index wins even if the ninth chunk finishes first.
Exchanging the two bad readings exchanges which error the caller
sees. The contract covers the error message. It makes no promise
about the order in which workers finish or what a backtrace shows.

### Supply a proof about one position

Return to the two switches from [the cursor chapter](GUIDE.md#finish-an-open-goal).
This time the scheduler supplies the index. Every worker that
observes a true switch at position zero or one must be able
to establish that at least one of those switches is on.
Write `pair.ml`.

```ocaml
let covered flags =
  Aurox.Parallel.init ~jobs:4 ~grain:1 (Iarray.length flags)
    (fun i ->
      if i <= 1 && 1 < Iarray.length flags then
        if Iarray.get flags i then
          Iarray.get flags 0 || Iarray.get flags 1
        else true
      else true)
[@@vox.check]
```

```sh
vox prove pair.ml --out open
vox model pair.ml --goal covered >pair.antt
cat pair.antt
```

The first command deliberately fails with `V302`. The template
ends with `λ i live. ?`. Here `i` names an arbitrary position.
`live.0` proves the lower bound and `live.1` the upper bound.
Vox supplies `Code.finish_covered` to lift a proof for that one
position into a theorem about the entire array. Replace the
template with the following `pair.antt`.

```antt
from std.Int use ℤ, pos, suc_ℤ
from std.Nat use zero
from std.Path use refl
from Code.Machine use step, same, before, total, split,
  conflict, sameCell, transportBit

abbrev z : ℤ
z = pos zero
abbrev one : ℤ
one = suc_ℤ z

proof_covered : Code.Goal_covered
proof_covered lo hi l h cap u v a start stop =
  Code.finish_covered lo hi l h cap u v a start stop (λ i live.
    (λ high. (λ room.
      (live, λ at_i.
        split (a.1 i at_i)
          (λ hit.
            ((same z, before (step one) room), λ at_z.
              split (a.1 z at_z) (λ _. refl) (λ miss.
                ((step z, room), λ at_one.
                  total i z
                    (λ left. conflict miss
                      (transportBit
                        (sameCell a i z at_i at_z left live.0) hit))
                    (λ right. transportBit
                      (sameCell a i one at_i at_one high right) hit)))))
          (λ _. refl)),
      λ _. refl), λ _. refl))
```

```sh
vox prove pair.ml --out pairs
vox verify --module pair.ml pairs
```

This argument uses the same case split as before. We can give
`live` directly as the proof of a valid read and `live.0` as
the proof of a nonnegative index. The scheduler handles the
rest. Here we completed an existing goal with `proof_covered`.
In the readings example we chose a new goal with `law_copy`.

### When the caller never sees an overflow

Save this deliberately unsafe module as `limits.ml`.

```ocaml
let broken readings =
  Aurox.Parallel.init ~jobs:4 ~grain:1 (Iarray.length readings)
    (fun i ->
      if i = 0 then invalid_arg "first"
      else Iarray.get readings i + 1)
```

```sh
vox diagnose --module limits.ml --run
```

Expect exit status 1 and `V110`. An input of length two with
`max_int` in cell one suffices. Position zero raises
`Invalid_argument "first"`. Position one can still run and
overflow. The diagnostic gives the failing position, the
operands and the position where a sequential traversal would
stop. The native probe calls the unchanged function. It also
runs the overflowing addition separately. This establishes what
the addition does on those inputs, without claiming a particular
schedule executed it.

Static diagnostics use a sparse input. Native replay has to
allocate real arrays. By default it can materialize up to
1,048,576 input and result elements in total. Use
`--max-elements N` to choose another replay budget. The proof
and the static witness do not depend on this setting.

### What the worker may do

This example returns `Aurox.Parallel.init` directly with
positive integer literals for `jobs` and `grain`, the length
of an immutable array parameter and a one-argument function.
[The decoder](GUIDE.md#can-the-caller-choose-a-schedule)
lets the caller supply the two scheduling choices. The function may read immutable inputs,
call pure local helpers, return a scalar or opaque element, and
raise `invalid_arg` with a literal message as a final outcome.
A checked Boolean property must rule out that last possibility.

The caller supplies stable inputs, enough resources and a
runtime that starts and joins workers correctly. The proof
assumes a linearizable cursor and visibility of writes at join.
It excludes asynchronous cancellation. The reader rejects
mutation, unmodeled effects and nested scheduling. This example
starts fresh workers. [The next batch](GUIDE.md#what-happens-in-the-next-batch)
shows how to supply a pool and what the coordinator owes.

From the checkout, run all the [examples and rejection tests](examples/parallel/)
with the installed command.

```sh
cd -
make vox-parallel JOBS=4
```

### Is it worth starting workers?

We [measured the program](benchmarks/programs/CALLBACKS.md)
on 262,144 readings. Computing the larger reading and checking
every answer took a median 4.27 ms inline on the Mac and
4.12 ms in its Linux guest. Even the fastest fresh parallel
run by median took 12.77 ms on the Mac and 14.46 ms in Linux.
Each worker does very little per position. The extra work to
start workers, share the input and gather answers outweighs
the savings here. Use one domain for this job.

The caller compiled to identical objects with and without
proof checking. The wait for proofs happens during development.
A fresh proof took about nine seconds on each host. Reusing a
previous build with four workers took less than two seconds.

## How far does a window reach?

Suppose I send you the start and length of a window into an
array. You want to fetch an element within that window. What
can go wrong before you even read the first element?

Start at the root of the Vox checkout with the command on
your path and [AnTT configured](GUIDE.md#configure-antt-once).

```sh
project=$(mktemp -d "${TMPDIR:-/tmp}/vox-window.XXXXXXXX")
cd "$project"
```

Write the obvious test in `guard.ml`.

```ocaml
let fits a start len =
  0 <= start && 0 <= len && start + len <= Iarray.length a
```

Ask Vox to find a failing input and run the function on it.

```sh
vox diagnose --module guard.ml --run
```

Expect `V110` and exit status 1. Try to predict the answer on
the empty array with `start = 1` and `len = max_int`. Both inputs
are nonnegative. Their sum wraps to `min_int`, which is less
than zero. **The compiled function returns true.** The check
itself let an impossible window through.

### Get the order of the tests right

Write `window.ml`. The first function returns a value supplied
by the caller if the window or the offset is invalid.

```ocaml
let get a start len i absent =
  let n = Iarray.length a in
  if 0 <= start && start <= n &&
     0 <= len && len <= n - start && 0 <= i && i < len
  then Iarray.get a (start + i)
  else absent

let clamp x = if x < 0 then 0 else if x > 255 then 255 else x

let byte x =
  let y = clamp x in
  y >= 0 && y < 256
[@@vox.check]
```

First establish that `start` lies between zero and `n`. That
makes `n - start` safe. Next compare `len` with that much
space. Finally, `i < len` gives us `start + i < n`. All three
steps depend on short-circuit evaluation. For a window of
length zero the last pair of tests can never succeed.

```sh
vox model window.ml
vox prove window.ml --out window -j 4
vox verify --module window.ml window
```

Read `window/Code.antt`. Vox wrote the definitions and three
proofs. `safe_get` covers the arithmetic and the read for any
element type. `safe_clamp` says the result fits in an integer.
Only `check_byte` requires the narrower range we wanted.
Remove `[@@vox.check]` and Vox will still check that running
`byte` is safe, even if the comparison returns false.

### Choose what happens at a limit

For a reading, you might want to stop at the last representable
value. For a reversible change you might want to wrap. Both
policies fit in the same file. Write `adjust.ml`.

```ocaml
let add x delta =
  if delta > 0 then
    if x > max_int - delta then max_int else x + delta
  else
    if x < min_int - delta then min_int else x + delta

let reverse x =
  if x = min_int then max_int else -x

let plus x y = (x + y [@vox.wrap])
let minus x y = (x - y [@vox.wrap])
let undo x y = minus (plus x y) y = x

let shift readings deltas =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      if i < Iarray.length deltas then add x (Iarray.get deltas i)
      else x)

let monotone readings delta =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      delta < 0 || add x delta >= x)
```

In `add`, the sign of the adjustment determines which end can
overflow. That test also keeps the subtraction in the guard
safe. In `reverse`, one integer has no positive counterpart
that fits. We give that input a separate answer.

On each marked operation in `plus` and `minus` Vox models
the native wrap. The attribute changes the proof obligation.
It adds no runtime branch. In `shift`, a missing adjustment
leaves the old reading in place. We can check that all reads
and arithmetic are safe just from this file.

Ask for two more properties in `adjust.mli`.

```ocaml
val add : int -> int -> int
val reverse : int -> int
val plus : int -> int -> int
val minus : int -> int -> int
val undo : int -> int -> bool [@@vox.check]
val shift : int iarray -> int iarray -> int iarray
val monotone : int iarray -> int -> bool iarray [@@vox.check]
```

```sh
vox prove adjust.ml --out adjust -j 4
vox verify --module adjust.ml adjust
```

Look for `check_undo` and `check_monotone` among the seven
claims on this module. The first says that adding and then
subtracting the same value recovers the original for **every**
pair of machine integers. The second says every output bit is
true. For a negative adjustment the first half of the
disjunction suffices. Otherwise, even a reading at the upper
limit cannot decrease.

The same run checks twelve scheduler claims. The schedule
guarantee for `shift` relates the output to running its worker
in index order. A worker that always returned zero would still
be safe. To rule that out you would have to state what each
output should be, as we did for the copying worker.

### An integer is never half of one

For a final example put this property in `share.ml`.

```ocaml
let indivisible x =
  if 0 <= x && x <= 1 then x <> 1 - x else true
[@@vox.check]
```

```sh
vox prove share.ml --out open
```

Expect `V302` and exit status 1. To make the comparison false,
`x` would have to equal `1 - x`. Vox tries to combine the
inequalities on this path into a contradiction. Those same
inequalities have a perfectly good solution over the rationals,
namely one half. There is no machine integer to run as a
counterexample. Here is where you can help.

```sh
vox model share.ml --goal indivisible > share.antt
cat share.antt
```

The printed goal gives you the signed limits, enough room for
zero and one, an input between the limits and two equalities
identifying the target. You can ignore the last two equalities.
The argument works for every such pair of limits. Keep
`Code.Goal_indivisible` as the type. Replace the template in
`share.antt` with this proof.

```antt
from std.Bool use cond, true, false
from std.Int use ℤ, pos, suc_ℤ
from std.Nat use zero
from std.Path use ◌≡◌, refl, subst
from Code.Machine use value, equal, sub, step, back,
  before, impossible, total, antisymmetric

abbrev z : ℤ
z = pos zero
abbrev one : ℤ
one = suc_ℤ z

abbrev inside : ℤ → ℤ → ℤ → Type 0
inside lo hi x =
  equal (value x) (sub lo hi (value one) (value x))
    (λ b. cond b (false ≡ true) (true ≡ true))

proof_indivisible : Code.Goal_indivisible
proof_indivisible lo hi low high x _ _ _ _ =
  let lowZero = before low (back z) in
  ((λ a. ((λ b.
    total x z
      (λ c. subst (inside lo hi) (antisymmetric a c)
        ((before lowZero (step z), high),
         ((λ _ bad. impossible {x = z} bad),
          (λ _. refl), λ _. refl)))
      (λ c. subst (inside lo hi) (antisymmetric c b)
        ((lowZero, before (step z) high),
         ((λ bad _. impossible {x = z} bad),
          (λ _. refl), λ _. refl)))),
    λ _. refl)), λ _. refl)
```

Read the argument from `total x z`. The guards gave us
`a`, a proof that zero is at most `x`, and `b`, a proof that
`x` is at most one. Integer order gives two cases.

* If `x ≤ 0`, then `antisymmetric a c` identifies zero with
  `x`. Prove the statement at zero and use `subst` to carry
  it to `x`. The difference is one.
* Otherwise `1 ≤ x`, and `antisymmetric c b` identifies one
  with `x`. This time the difference is zero.

In each case the first pair proves the subtraction fits
and `impossible` rules out equality. The final two `refl`
terms handle the paths that skip the subtraction altogether.
Try reversing the arguments to the first `antisymmetric`.
The equality will point the wrong way for `subst` and the
checker will reject the proof. Restore the order shown here.

```sh
vox prove share.ml --out share -j 4
vox verify --module share.ml share
```

This time look for `proof_indivisible`. The proof is yours.
Vox supplied its type from the compiled definition. Both AnTT
kernels checked the term against that type. You can rebuild
without losing your proof because it lives beside the source.

### Put the three modules together

Use `main.ml` as a small native client. The proofs end at the
three module boundaries. We test the client by running it.

```ocaml
let () =
  let readings = Iarray.of_list [max_int; 20; min_int] in
  let deltas = Iarray.of_list [1; 22; -1] in
  let result = Adjust.shift readings deltas in
  Printf.printf "middle %d, ends saturated %b, no half %b\n"
    (Window.get result 1 2 0 (-1))
    (Iarray.get result 0 = max_int && Iarray.get result 2 = min_int)
    (Share.indivisible 1)
```

```sh
ocamlopt.opt -O3 -I window -I adjust -I share \
  window/window.cmx adjust/aurox.cmx adjust/aurox__Parallel.cmx \
  adjust/adjust.cmx share/share.cmx main.ml -o run
./run
```

```text
middle 42, ends saturated true, no half true
```

All three modules use ordinary OxCaml objects. You need no
Lean installation for any of the steps in this chapter, and
the executable needs neither proof assistant. To repeat the
exercise with an installed command and compare the results
against a wider integer type, run the [complete tests](examples/arithmetic/).

```sh
cd -
make vox-arithmetic JOBS=4
```

### What did the proof cost?

On the Mac a fresh proof of `adjust.ml` took a median of
8.86 seconds. A repeat build with four workers took 1.04 seconds.
The corresponding figures in the Linux guest were 8.57 seconds
and 1.45 seconds. Direct compilation and proof checking produced
identical linkable objects on each system.

The [native runs](benchmarks/programs/ARITHMETIC.md) compared
one batch of 262,144 readings. Using a single domain and checking
the signed adjustments took under four milliseconds by median on
each system. Starting and joining fresh parallel workers for this
batch took over eleven milliseconds even in the fastest parallel
configuration on each system. For these small jobs use one domain.

## Which proofs survive an edit?

There’s a temperature sensor in the greenhouse. One controller
turns the fan on and another lights a warning lamp. Both send
their commands through a wire that carries a low voltage for
“on”. If we switch to a board that uses a high voltage for “on”,
which proofs should we have to do again?

Start at the Vox checkout with the command on your path and
[AnTT configured](GUIDE.md#configure-antt-once). Use the files
in [the station](examples/station/) or follow along from scratch.

```sh
project=$(mktemp -d "${TMPDIR:-/tmp}/vox-station.XXXXXXXX")
cd "$project"
```

### A shared dependency

Write `wire.ml`. We use the same operation to encode a command
and to decode the signal at the other end of the wire.

```ocaml
let level bit = not bit
```

In `wire.mli`, require a law about that operation.

```ocaml
val level : bool -> bool [@@vox.law]
```

The law in `wire.antt` allows either polarity. A round trip
must recover the original bit.

```antt
from Code use level
from std.Bool use Bool, true, false
from std.Path use ◌≡◌, refl

pub law_level : (b : Bool) → level (level b) ≡ b
law_level true = refl
law_level false = refl
```

Write the first client in `fan.ml`. In automatic mode the fan
should follow the temperature decision. In override mode the
fan should always be on.

```ocaml
type mode = Auto | Override

let drive mode hot =
  match mode with
  | Auto -> Wire.level hot
  | Override -> Wire.level true

let cooling mode hot =
  let on = Wire.level (drive mode hot) in
  match mode with
  | Auto -> on = hot
  | Override -> on
[@@vox.check]
```

The second client, `lamp.ml`, lights the lamp if a sensor fails
or the temperature is high.

```ocaml
let drive hot fault = Wire.level (hot || fault)

let visible hot fault =
  let lit = Wire.level (drive hot fault) in
  (not fault || lit) && (not hot || lit)
[@@vox.check]
```

Read `visible` carefully. It says the lamp must be lit on a fault
and it must be lit when the reading is high. A lamp that is
always on meets both conditions. If you also need it to go dark
when everything is fine, include that in the property.

### An independent calculation

Write `sensor.ml`. We need to identify hot readings in a batch.
We also want to know that every reading that reaches a higher
threshold reaches the lower one.

```ocaml
let at_least x (threshold : int) = x >= threshold

let hot readings threshold =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i -> at_least (Iarray.get readings i) threshold)

let ordered readings low high =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      high < low || not (at_least x high) || at_least x low)
[@@vox.check]
```

The type on `threshold` tells OxCaml we want integer order.
The two calls use the same function to decide what counts as
hot. When `high < low` the property is vacuous. In the other
case, either `x` falls short of `high` or it reaches `low`.
The Boolean array in `ordered` makes that implication executable
at every position.

### Choose the modules to check

Save this list as `vox.project.json`.

```json
{
  "modules": [
    {"file": "fan.ml", "using": "wire.ml"},
    {"file": "lamp.ml", "using": "wire.ml"},
    "sensor.ml"
  ]
}
```

Each entry names a proof we could check on its own.
The first two correspond to `--using wire.ml`. Vox checks each
client against the provider's public signature and connects the
proof to the compiled provider. The last entry stands alone.
Write each same-stem interface or proof beside its implementation.
Leave those companions out of the list.

```sh
vox build lamp.ml --using wire.ml -j 4
vox check . -j 4
vox verify --project .
```

Read the report under each target in manifest order. The fan
and the lamp both use the law at `wire.antt:5`. The lamp reuses
the proof from the first command. The fan and sensor are new
and can run concurrently. The display program `main.ml` below
does not appear in the manifest, so this report makes no claim
about it.

Run `vox check . --json` to see `project.built` and
`project.reused`. Each entry in `checks` is the same report
you would get for that file alone, with the provider named by
the manifest. On this second run all three targets should be
reusable. Each of
the first two entries includes `Link.Provider.law_level`.
The sensor includes three claims on our functions and twelve on
the scheduler. Each entry has its own list of checked claims.
Both copies of the wire must have identical native objects to
share one place in the link order.

### Run it

Write `main.ml`. We leave this small launcher outside the list.
It chooses the input and the observation we want to print.

```ocaml
let () =
  let readings = Iarray.of_list [18; 23; 41] in
  let samples = Sensor.hot readings 30 in
  let hot = Iarray.get samples 2 in
  let fan = Wire.level (Fan.drive Fan.Auto hot) in
  let lamp = Wire.level (Lamp.drive hot false) in
  Printf.printf "hot %b, fan %b, lamp %b\n" hot fan lamp
```

```sh
dir=$(vox build . -j 4)
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o station
./station
```

```text
hot true, fan true, lamp true
```

`vox build .` prints one directory when all checks succeed.
It now reuses all three proofs. The `-args0` option reads a list
of arguments separated by zero bytes. It includes the directory
of native interfaces followed by the objects in link order. You
can see that order in the `link` field of `project.json` in the
same directory. The launcher and its wiring are tested by this
run. There is no theorem for the entire executable.

### Change the board

Change the line in `wire.ml` to the following.

```ocaml
let level (bit : bool) = bit
```

```sh
vox verify --project .
```

Expect exit status 1 and `V304`. The previously successful project
uses different source. The editor can give you this warning for
the open clients even before you save the change. Save it and
rebuild.

```sh
vox build . --json -j 4
dir=$(vox build . -j 4)
vox verify --project . "$dir"
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o station
./station
```

This time both the fan and the lamp need fresh proofs. Vox can
reuse the sensor. The signal on the wire has changed, yet the
bit at the other end is the same. The launcher prints the same
three answers.

Try `let level bit = bit && false`. It still has the right
type. `vox build .` should now exit with status 1 and `V302`.
A round trip starting from true loses its value. The last
successful directory remains intact. Always check that a build
succeeds before linking. In a script use `set -e` or join the
build and the link commands with `&&`.

A provider can serve several clients. The wire is pure data
with a law of its own, and a client can use one library of
that kind. Libraries with arithmetic or contracts can form
[several layers](GUIDE.md#which-callers-relied-on-the-price-i-just-changed).
Use [the local store](ARCHITECTURE.md#local-module-builds)
on a machine you trust. Offline verification compares the
saved result with the source and driver. Use a fresh store
to replay the proofs with the installed tools.

```sh
cd -
make vox-station JOBS=4
```

[How much time does this save?](benchmarks/programs/PROJECTS.md)
The lamp edit took a median 7.47 s on the Mac. Editing the
wire's proof took 8.90 s. An unchanged build took 1.05 s.
The measurement checks that the same native objects and proof
statements come out of both kinds of edit.

## How can a correct proof lose all the readings?

Suppose two sensors watch the same tree. One message says “oak”,
the next is missing, and the two sensors disagree about a third.
A fourth message says “oak” again. We should deliver both readings
in order. Can we prove that the delivery list contains no gaps?
Would that be enough?

Start at the repository root with
[AnTT configured](GUIDE.md#configure-antt-once). Take a new
directory. Every executable line in this chapter is OxCaml.
We’ll compare a generated induction with one we write by hand.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-data.XXXXXXXX")
cd "$work"
```

### Which readings can we use?

Write `channel.ml`. A sample has one of three shapes. Its actual
reading could be a name, an integer or a record. We can decide
whether to use a reading without inspecting its contents.

```ocaml
type 'a sample = Missing | Reading of 'a | Conflict of 'a * 'a

let usable = function Reading _ -> true | Missing -> false | Conflict _ -> false

let value = function Reading x -> Some x | Missing -> None | Conflict _ -> None

let present = function None -> false | Some _ -> true

let agrees sample = usable sample = present (value sample)
[@@vox.check]

let prefer x y = match x with None -> y | Some _ -> x

let available x y = present (prefer x y) = (present x || present y)
[@@vox.check]
```

The two functions `usable` and `value` give independent answers.
We ask Vox to prove that a sample is usable exactly when we can
get a value out of it. The second request asks whether we have
a reading after consulting the fallback.

```sh
vox model channel.ml
vox prove channel.ml --out automatic
```

Look at the end of `automatic/Code.antt`. You’ll find these
three equations.

```antt
check_agrees Missing = refl
check_agrees (Reading v₀x₀) = refl
check_agrees (Conflict v₀x₀ v₀x₁) = refl
```

For `Reading v₀x₀` the left side computes to true because
`usable` sees a `Reading`. The right side computes to true because
`value` wraps the same reading in `Some`. The equality reduces to
true, so reflexivity (`refl`) finishes this case. The variables
stand for arbitrary values. Even two equal values in a `Conflict`
produce no reading. We let the sender decide when to report a
conflict.

`available` takes two options. Vox checks four combinations of
`None` and `Some`. The whole file took seven cases. Try
`vox prove channel.ml --cases 6` to see the budget run out at
the second request. This is a resource diagnostic, V402.

Here is another way to fail. Feed an unsaved edit to the native
diagnostic. Use `--run` only on trusted programs.

```sh
sed 's/Reading _ -> true/Reading _ -> false/' channel.ml |
  vox diagnose channel.ml --stdin --run
```

V110 reports that `Channel.agrees (Channel.Reading false)`
returned false. Try it on paper. The edited `usable` refuses the
reading. `value` still returns `Some false`. A reading can be
present and carry the value `false`.

The optional native search tries small inputs, using Booleans
for free type variables. It can miss a failure. Only a successful
proof covers arbitrary inputs.

### Remove the gaps

Write `pack.ml`. `compact` drops each missing entry. `ready`
tests whether any are left. The property `full` runs the
operation and checks the result. For later, `contents` lists
just the payloads, stripping away the `Some` tags.

```ocaml
let rec compact = function
  | [] -> []
  | None :: rest -> compact rest
  | Some x :: rest -> Some x :: compact rest

let rec ready = function
  | [] -> true
  | None :: _ -> false
  | Some _ :: rest -> ready rest

let full xs = ready (compact xs)

let rec contents = function
  | [] -> []
  | None :: rest -> contents rest
  | Some x :: rest -> x :: contents rest
```

Start `pack.mli` with three declarations. Put the proof request
on the public property. `ready` remains private.

```ocaml
val compact : 'a option list -> 'a option list
val full : 'a option list -> bool [@@vox.check]
val contents : 'a option list -> 'a list
```

```sh
vox prove pack.ml
```

Expect both kernels to accept `Code.check_full`. Look at
`vox model pack.ml`. There are three cases. The list can be
empty, start with `None` or start with `Some x`. Each nonempty
case uses the same theorem for the tail. We’ll see how Vox
[chooses an induction](GUIDE.md#can-vox-do-induction-for-me)
on another data type later. First let’s reproduce this one
ourselves and find out what it leaves open.

### Take the goal into AnTT

```sh
vox model pack.ml --goal full --cases 0
```

Vox can print the goal before trying a single case. The first
two lines of the output are comments. The last two are a template
for your file.

```antt
-- abbrev pub Goal_full : Type 1
-- Goal_full = (A₀ : Type 0) → (p₀ : (List (Option A₀))) → full {A₀ = A₀} p₀ ≡ true
proof_full : Code.Goal_full
proof_full A₀ p₀ = ?
```

Read this from left to right. Choose any element type `A₀` and
any list `p₀` of optional elements of that type. Applying `full`
to that list must give `true`.

Copy the last two lines to `pack.antt`. Run `vox diagnose pack.ml`
to see an informational V303. The editor can tell that you’ve
started the proof. Run `vox prove pack.ml` to have AnTT locate
the hole, print the variables in scope and show what remains.

Replace those two lines with the following proof. The symbol `∷`
is AnTT’s list constructor. It plays the role of `::` in OxCaml.

```antt
from std.List use List, [], ◌∷◌
from std.Option use Option, none, some
from std.Path use ◌≡◌, refl, ap
from Code use compact, contents

proof_full : Code.Goal_full
proof_full A [] = refl
proof_full A (none ∷ xs) = proof_full A xs
proof_full A ((some x) ∷ xs) = proof_full A xs
```

The empty list works by computation. On `none ∷ xs`, `compact`
discards the head. On `some x ∷ xs`, `compact` keeps the head
and `ready` steps past it. Both cases need exactly the proof for
`xs`. The recursive call is justified because the tail is smaller.

```sh
vox prove pack.ml --cases 0 --out gapless
vox verify --module pack.ml gapless
```

You supplied the whole proof of the one requested goal. There
were no automatic cases to charge. A theorem of type
`Code.Goal_full → Code.Goal_full` would be easy to write by
returning its argument. Vox compares the type that the kernels
checked with the requested type and rejects that extra premise.

### Try to fool the specification

Run `cp pack.ml pack.saved`. Change **only** the definition of
`compact` in `pack.ml` to this one.

```ocaml
let rec compact (xs : 'a option list) : 'a option list =
  match xs with
  | [] -> []
  | None :: rest -> compact rest
  | Some _ :: rest -> compact rest
```

Run `vox prove pack.ml`. **Both kernels accept the proof.**
This implementation drops every entry, so there is never a gap.
We forgot to ask where the readings went.

Replace `pack.mli` with the complete interface. It now requires
a theorem named `law_compact`. Omit that theorem and Vox reports
V301 at the declaration.

```ocaml
val compact : 'a option list -> 'a option list [@@vox.law]
val full : 'a option list -> bool [@@vox.check]
val contents : 'a option list -> 'a list
```

Here is the complete `pack.antt`. Keep the first proof. Add an
equality of lists that says exactly what to preserve.

```antt
from std.List use List, [], ◌∷◌
from std.Option use Option, none, some
from std.Path use ◌≡◌, refl, ap
from Code use compact, contents

proof_full : Code.Goal_full
proof_full A [] = refl
proof_full A (none ∷ xs) = proof_full A xs
proof_full A ((some x) ∷ xs) = proof_full A xs

mod _ {A : Type 0} where
  law_compact : (xs : List (Option A)) →
    contents (compact xs) ≡ contents xs
  law_compact [] = refl
  law_compact (none ∷ xs) = law_compact xs
  law_compact ((some x) ∷ xs) =
    ap (λ ys. x ∷ ys) (law_compact xs)
```

The new proof handles the empty and missing cases as before.
In the final clause, the inductive hypothesis equates the two
lists of payloads for the tail. `ap` applies the same function
to both sides of that equality. The function `λ ys. x ∷ ys`
puts `x` back at the front. That step preserves both order and
multiplicity.

Run `vox prove pack.ml` again while the bad definition is still
in place. AnTT points to `ap`. The proof put `x` back, but
`compact` discarded it. Restore the original `pack.ml`. Check
both claims.

```sh
cp pack.saved pack.ml
vox prove pack.ml --cases 0 --out complete
vox verify --module pack.ml complete
```

`proof_full` is an answer to the exact question Vox generated.
`law_compact` is a question and answer you supplied yourself.
Review its statement. The `[@@vox.law]` request enforces the
presence of a checked theorem about `compact`. It cannot decide
which facts your customers need.

### Deliver the readings

Write `vox.project.json` to check both modules together.

```json
{
  "modules": ["channel.ml", "pack.ml"]
}
```

Write the ordinary client `main.ml`. Its list traversal, formatting
and output are outside the two checked modules.

```ocaml
open Channel

let () =
  let samples = [Reading "oak"; Missing; Conflict ("ash", "elm"); Reading "oak"] in
  let values = List.map value samples in
  let packed = Pack.compact values in
  Printf.printf "full %b, values %s\n" (Pack.full values)
    (String.concat ", " (Pack.contents packed))
```

```sh
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o readings &&
./readings
```

Expect `full true, values oak, oak`. The duplicate survived.
Change a comment in `pack.antt` and run `vox build . --json`.
Only `pack.ml` needs a new proof. Return to the repository
and run the [test](examples/data/test.t) for the
whole exercise.

```sh
cd -
make vox-data JOBS=4
```

### What did the two proofs cost?

For [the experiment](benchmarks/programs/DATA.md) we checked
`channel.ml` and `pack.ml` separately. A fresh check of `pack`
took a median 7.55 seconds on the Mac and 6.66
seconds in the Linux VM. Each check includes compilation.
Asking for an unchanged local build with four jobs took
1.06 and 1.32 seconds respectively.

We also asked OxCaml to compile the same source directly.
The linkable object files were byte for byte identical on each
host. A native client used a pool of workers to compact 1,024
lists of 256 readings each. The client checked every output
against its input. You can change the proof without putting
an interpreter or a prover in that loop.

## Which reading did we get?

A display asks a sensor for reading `i`. A negative index or
one past the end should give `None`. At a real position we need
the reading **at that position**. If the display asks for a
successor, a reading of `max_int` has no successor on this machine.
The number zero is a perfectly good reading.

Start from the repository root with
[AnTT configured](GUIDE.md#configure-antt-once).

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-optional.XXXXXXXX")
cd "$work"
```

### Two reasons to return None

Write `lookup.ml`. The first function can read an array of any
element type. Only `step`, `advances`, `next` and `safe` need to
know what integers are.

```ocaml
let lookup xs i =
  if i >= 0 && i < Iarray.length xs then Some (Iarray.get xs i) else None

let present = function None -> false | Some _ -> true

let exact xs i =
  present (lookup xs i) = (0 <= i && i < Iarray.length xs)

let step = function
  | None -> None
  | Some x -> if x = max_int then None else Some (x + 1)

let advances x =
  match step (Some x) with
  | None -> x = max_int
  | Some y -> y > x

let next xs i =
  match lookup xs i with
  | None -> None
  | Some x -> step (Some x)

let safe xs i =
  let item = lookup xs i in
  match next xs i with
  | None -> (match item with None -> true | Some x -> x = max_int)
  | Some y -> (match item with None -> false | Some x -> y > x)
```

The two matches inside `safe` compare the result with a second
read of the same array. Why should the two reads agree? The
model gives each array a length and a function from valid
positions to elements. The function is fixed for this call.
Other code must respect immutability.

Write `lookup.mli`. Keep `present` private. Ask for automatic
proofs of three properties and reserve a separate law for
`lookup`. We’ll find out why the first property needs help.

```ocaml
val lookup : 'a iarray -> int -> 'a option [@@vox.law]
val exact : 'a iarray -> int -> bool [@@vox.check]
val step : int option -> int option
val advances : int -> bool [@@vox.check]
val next : int iarray -> int -> int option
val safe : int iarray -> int -> bool [@@vox.check]
```

```sh
vox model lookup.ml --goal step
```

Vox generates a goal even for a function with no marker.
Open the output at `Choice.valid`. A present input has to fit
the target. For `None` there is no integer to bound. A present
result must fit too. The calculation under `Some` has to be
safe even if the next expression discards the entire option.

### Write one proof and one law

Vox can prove the bounds on `step` itself. Here we take over
the same goal to see what the compiler asks. Put both declarations
and their imports in `lookup.antt`.

```antt
from std.Int use ℤ
from std.Option use none, some
from std.Path use ◌≡◌, ap
from Code.Machine use Buffer, Index, before, same, sameCell, impossible, step

proof_step : Code.Goal_step
proof_step lo hi _ _ none _ = tt
proof_step lo hi _ _ (some x) ok =
  ((λ _ _. tt),
   (λ room.
     ((before ok.0 (step x), room),
      (before ok.0 (step x), room))),
   λ past. impossible (before past ok.1))

law_lookup : {A : Type 0} → (lo hi : ℤ) (xs : Buffer A) (i : ℤ) →
  (at : Index xs.0 i) →
  Code.lookup lo hi xs i (λ answer. answer ≡ some (xs.1 i at))
law_lookup lo hi xs i at =
  ((λ low.
    ((λ high. ((low, high), λ w.
       ap (λ x. some x) (sameCell xs i i w at (same i) (same i)))),
      λ past. impossible (before at.1 past))),
   λ negative. impossible (before negative at.0))
```

Read `proof_step` from the left. An absent input needs no
arithmetic. For a present `x`, the comparison with `max_int`
gives us three cases.

1. Equality returns `None`.
2. Below the limit, `room` already bounds the successor above.
   Transitivity gives its lower bound. Supply both facts for
   the addition and again for the returned payload.
3. A value above the limit contradicts the bound `ok.1` on the input.

`law_lookup` has a different job. Give it any element type
`A`, array `xs`, position `i` and evidence `at` that the position
is valid. The answer must be `some (xs.1 i at)`. In the successful
branch the program has its own evidence `w` for the read.
`sameCell` shows the answer is independent of which proof of
validity we used. `ap` lifts that equality through `some`.
The remaining branches contradict the supplied position.

```sh
vox prove lookup.ml --out checked
vox verify --module lookup.ml checked
```

### A wrong program that always finds something

Save `lookup.ml`. In the first line that reads a cell, replace
`Iarray.get xs i` with `Iarray.get xs 0`. Keep the guard and
all the other functions.

```sh
vox prove lookup.ml --out wrong
```

The guard makes position zero safe whenever the function reads.
The Boolean `exact` still gives the right answer. It asks only
whether an element came back. Even `safe` uses the same broken
lookup on both sides. The handwritten law fails because the
initial position and the requested one can differ. Restore
the original `lookup.ml` before going on.

### Learn the indices are equal after reading

Write `cell.ml`. This time the array itself can contain empty
slots. Notice when the program compares `i` and `j`.

```ocaml
let inside (xs : int option iarray) i = i >= 0 && i < Iarray.length xs

let same (xs : int option iarray) i j =
  if inside xs i && inside xs j then
    let a = Iarray.get xs i in
    let b = Iarray.get xs j in
    i <> j ||
    (match a with
     | None -> (match b with None -> true | Some _ -> false)
     | Some x -> (match b with None -> false | Some y -> x = y))
  else true
[@@vox.check]
```

```sh
vox prove cell.ml
```

Only the path with equal indices reaches the matches. Two empty
slots agree. Two occupied slots at the same position must have
the same payload. The mixed cases are impossible. Proving that
fact takes both the index equality and the observed constructors.
A proof about the bounds alone could never rule them out.

### Absence and failure in parallel

Write `readings.ml`. Compare `batch` and `require`. The first
preserves the positions of missing answers. The second rejects
the batch if a reading is missing or too large.

```ocaml
let bump = function
  | None -> None
  | Some x -> if x < max_int then Some (x + 1) else None

let batch readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i -> bump (Iarray.get readings i))

let correct readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      let item = Iarray.get readings i in
      match bump item with
      | None -> (match item with None -> true | Some x -> x = max_int)
      | Some y -> (match item with None -> false | Some x -> y = x + 1))
[@@vox.check]

let require readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      match Iarray.get readings i with
      | None -> invalid_arg "missing"
      | Some x -> if x < max_int then x + 1 else invalid_arg "limit")
```

```sh
vox prove readings.ml
```

`correct` asks for a true result at every position. The proofs
also cover the order of publication under the scheduler
assumptions. If the input contains `None` followed by `Some max_int`,
`batch` returns two absent results. `require` raises
`Invalid_argument "missing"` even if the second worker sees the
limit first.

Try an error in a separate `bad.ml`. This function throws away
the option. Is its calculation safe?

```ocaml
let discard x = let _ = Some (x + 1) in None
```

```sh
vox diagnose bad.ml --run
```

Expect V110 at `max_int`. The result of the native call is
`None`. The optimizer can remove the unused addition. Vox
also runs the operation on the reported operands to check
the wrap. We asked for safety of the source expression.

### Run the display

Write `vox.project.json` and `main.ml`. This unverified display
uses two of the three checked modules.

```json
{
  "modules": ["lookup.ml", "cell.ml", "readings.ml"]
}
```

```ocaml
let show = function None -> "absent" | Some x -> string_of_int x

let () =
  let xs = Iarray.of_list [41; max_int] in
  Printf.printf "%s, %s, %s\n"
    (show (Lookup.next xs 0)) (show (Lookup.next xs 1)) (show (Lookup.next xs 2));
  let data = Iarray.of_list [Some 41; None; Some max_int] in
  let answers = Readings.batch data in
  Iarray.iter (fun item -> print_endline (show item)) answers
```

```sh
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o display &&
./display
```

```text
42, absent, absent
42
absent
absent
```

The first line reads, increments and displays three positions.
The second line starts the batch result. Return to the repository
and run the [test](examples/optional/test.t). It
temporarily removes the value law to check that the weaker
contract admits the bad lookup, then restores the law and
requires rejection.

```sh
cd -
make vox-optional JOBS=4
```

### What does the check cost?

A [fresh proof of this module](benchmarks/programs/OPTIONS.md)
took a median 9.373 seconds on the Mac and 12.038 seconds in
the Linux VM. Reusing the local build with four jobs took
1.109 and 1.942 seconds respectively.

We also timed the compiled program on 262,144 readings. The
two calls used the same input. One returned optional readings.
The other checked each answer. On both hosts the
direct loop won every round against two or more domains. Each parallel batch paid
for starting its workers and waiting for them to finish.

## Who has to check the input?

An event counter should always go up when it accepts an event.
At `max_int` there is no larger value. We can refuse the event,
saturate the counter or require the caller to leave room. Those
are different promises. Which one belongs on each function?

Take a fresh directory after
[configuring AnTT](GUIDE.md#configure-antt-once).

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-contracts.XXXXXXXX")
cd "$work"
```

### A promise in OxCaml

Write `rate.ml`. The predicates `room` and `advanced` are
ordinary functions. The annotations use their names.

```ocaml
let room x = x < max_int
let advanced (x : int) y = y > x

let step (x : int) = x + 1
[@@vox.requires room]
[@@vox.ensures advanced]

let saturate x = if room x then step x else x

let forward x = saturate x >= x [@@vox.check]

let undo x = step x - 1 = x
[@@vox.requires room]
[@@vox.check]
```

```sh
vox model rate.ml --goal step
vox prove rate.ml --out rate-proof
vox verify --module rate.ml rate-proof
```

`room` takes exactly the inputs to `step`. Read `requires`
as a promise from the caller to the function. `advanced` takes
the same arguments with the result added at the end. Read
`ensures` as a promise in the other direction.

At the definition, Vox checks `room` itself. When it returns
true, the calculation must be safe, its result must fit and
`advanced` must return true. This is the meaning of
`Contract.given` and `Contract.returns` in the printed goal.
The result is an integer. We didn't have to turn the function
into a Boolean test to request the second promise.

At a call, Vox has to prove `room` holds. In `saturate`, the
branch test establishes precisely that. The other branch returns
the old value. The proof of `forward` therefore applies to
every input. The proof of `undo` is conditional. It can call
`step` under its own precondition.

A precondition buys no protection for callers outside the
verified code. An ordinary native call to `step max_int` still
wraps. No guard was added to the executable. A precondition
that always returns false makes the definition vacuously safe
and every reachable call unprovable. Check that clients can
actually use the function.

### Two ways to break the promise

Save the original file. Remove the guard in `saturate` so
its whole definition becomes `let saturate x = step x`.

```sh
vox diagnose rate.ml --run
```

V110 should point to the call with `x = max_int`. The
program fails its side of the agreement before we even ask
what the increment does. Restore the file. This time change
the first line of the `step` definition to `let step (x : int) = x`.
Keep the type annotation. Without it the identity function
would be polymorphic and would fail the contract's type check.
Leave both annotations in place.

```sh
vox diagnose rate.ml --run
```

Now the caller has left room. The failure is `advanced(0, 0)`.
With `--run` Vox invokes the compiled function and separately
evaluates the exported predicate on the reported values.
An optimized build may erase a call whose result is ignored.
The model still checks the source obligation. Restore the
original file and run `vox verify --module rate.ml rate-proof`.

### Put the rule on a public signature

The application keeps a separate count for each kind of event.
Some callers know that a position exists. Others have to ask.
Write `index.ml` and `index.mli`.

```ocaml
let valid xs i = 0 <= i && i < Iarray.length xs
let read xs i = Iarray.get xs i
let find xs i = if valid xs i then Some (read xs i) else None
```

```ocaml
val valid : 'a iarray -> int -> bool
val read : 'a iarray -> int -> 'a [@@vox.requires valid]
val find : 'a iarray -> int -> 'a option
```

`read` can use `Iarray.get` directly. Its type is the ordinary
OxCaml type of a read. The interface says the caller must
establish `valid`. `find` promises to handle any integer.
It checks `valid` before making the call.

```sh
vox model index.ml --goal read
```

Vox can discharge this goal, too. To see the precondition at
work, save this proof as `index.antt`.

```antt
proof_read : Code.Goal_read
proof_read A lo hi _ _ cap _ _ xs _ _ i _ _ =
  ((λ low.
    ((λ high. ((low, high), λ _. tt)),
     λ _. tt)),
   λ _. tt)
```

First take the nonnegative branch of the first comparison.
In the branch below the length, `low` and `high` give exactly
the two bounds needed for the read. The element type `A` is
arbitrary, so this safety goal imposes no further constraint
on the value. The other two paths are outside the stated
domain of `read`. That explains the two remaining `tt` terms.

```sh
vox prove index.ml --out index-proof
vox verify --module index.ml index-proof
```

Try deleting the guard in `find`. A precondition on `read`
does not let `find` pass a negative index. Restore the code.
The signature also matters to other developers. If you move
the request out of the public interface and put it only on
the implementation, Vox will reject that hidden restriction.

### Check every worker's call

For an integer count we can ask an executable question about
the result. Does the returned number equal the stored count at
the requested position? Save `counts.ml` and `counts.mli`.

```ocaml
let valid (xs : int iarray) i = 0 <= i && i < Iarray.length xs
let selected xs i x = valid xs i && Iarray.get xs i = x
let read (xs : int iarray) (i : int) = Iarray.get xs i

let batch xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> read xs i)

let correct xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> read xs i = Iarray.get xs i)
```

```ocaml
val valid : int iarray -> int -> bool
val selected : int iarray -> int -> int -> bool
val read : int iarray -> int -> int
  [@@vox.requires valid]
  [@@vox.ensures selected]

val batch : int iarray -> int iarray
val correct : int iarray -> bool iarray [@@vox.check]
```

`selected` checks `valid` because the predicate itself must
be safe, including at an invalid position. Every worker gets
a position in the array that determined the batch length.
That fact proves `valid` at the call to `read`. `correct` also
requires a true Boolean result for each position.

```sh
vox prove counts.ml --out counts-proof
```

Change just `read` to return `Iarray.get xs 0`. Keep `selected`
as it is. The precondition guarantees a nonempty input, so
accessing position zero is safe.

```sh
vox diagnose counts.ml --run
```

One run chose `[0, -1]` and index 1. The compiled function
returned 0. Calling `selected` on the same arguments and 0
returned false. A one-element array cannot expose this bug.
If two reads would require different values at one position,
the diagnostic can try a larger array. It can still miss a bug.

The postcondition on `read` catches the mistake at the definition.
It no longer takes a separate AnTT equality proof to say
which integer the caller should get. The
[earlier proof](GUIDE.md#write-one-proof-and-one-law) works for
any element type, including types with no Boolean equality
operation available to Vox.

Restore `counts.ml`. Check all three units with this
`vox.project.json`.

```json
{
  "modules": ["rate.ml", "index.ml", "counts.ml"]
}
```

Write `main.ml` to copy the counts and increment the second one.
The calls inside each of the three units are part of the proofs.
This client is a plain native program outside their boundary.

```ocaml
let () =
  let values = Iarray.of_list [16; 31; 63] in
  let result = Counts.batch values in
  match Index.find result 1 with
  | Some x -> Printf.printf "%d\n" (Rate.saturate x)
  | None -> print_endline "missing"
```

```sh
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o count &&
./count
```

Expect `32`. The [installed checks](examples/contracts/test.t)
also call a restricted function and discard its result, run a
worker with a missing guard and test signed limits.

```sh
cd -
make vox-contracts JOBS=4
```

### What if a read only takes a few instructions?

[The measurements](benchmarks/programs/CONTRACTS.md) include
both the work to prove the module and the work to run it.
A fresh proof took a median 8.495 seconds on the Mac and 8.560
in the Linux guest. With four workers a repeated build needed
0.993 and 1.417 seconds respectively.

For 262,144 positions the direct read and comparison took
2.524 ms on the Mac and 2.221 ms in Linux. Calling `batch`
with eight domains took 9.121 and 13.498 ms. Each element
does very little. Forming the workers and publishing the
ordered result took more time than parallel reads saved.
The native objects matched direct compilation.

## What if another team owns the library?

Suppose the catalog team can look up a product at a particular
shelf position. The warehouse team can reserve one item there.
They share a stock library. You want one rule for reading a
position and one rule for shipping an item. Who checks those
rules when the library and its clients live in different files?

With [AnTT configured](GUIDE.md#configure-antt-once), take an
empty directory.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-dispatch.XXXXXXXX")
cd "$work"
```

### The warehouse team's part

Write `shelf.ml`. A shelf can hold strings for names or integers
for counts. The operation `take` reads the value at the supplied
index. The separate operation `ship` takes a positive count and
returns the count left after shipping one item.

```ocaml
let within xs i = 0 <= i && i < Iarray.length xs
let take xs i = Iarray.get xs i

let empty stock = stock <= 0
let ready stock = not (empty stock)
let shipped stock left = ready stock && left = stock - 1
let ship stock = stock - 1
```

Put the promises in `shelf.mli`. Keep `empty` private. A name
in a contract must be visible to anyone who can call the function.

```ocaml
val within : 'a iarray -> int -> bool
val take : 'a iarray -> int -> 'a [@@vox.requires within]

val ready : int -> bool
val shipped : int -> int -> bool
val ship : int -> int [@@vox.requires ready] [@@vox.ensures shipped]
```

Inspect the proof request for `take`, then put the following
answer in `shelf.antt`. It uses the same argument as the earlier
[index proof](GUIDE.md#put-the-rule-on-a-public-signature).

```sh
vox model shelf.ml --goal take
```

```antt
proof_take : Code.Goal_take
proof_take A lo hi _ _ cap _ _ xs _ _ i _ _ =
  ((λ low.
      ((λ high. ((low, high), λ _. tt)),
       λ _. tt)),
   λ _. tt)
```

```sh
vox prove shelf.ml --out library
```

There are two kinds of conditions here. The library has to
establish `shipped` on its return value. A caller of `ship` has
to establish `ready` before it can use that result. Nothing in
this proof keeps track of physical goods. The model covers
the count passed to `ship` and the count it returns.

### The catalog team's part

Write `catalog.ml`. It is allowed to ask for a product that
isn't there. It has to perform the test before it can call the
more demanding `Shelf.take`.

```ocaml
let find items i =
  if Shelf.within items i then Some (Shelf.take items i) else None

let available stocks i =
  match find stocks i with
  | Some x -> Shelf.ready x
  | None -> false

let exact stocks i =
  available stocks i =
    (0 <= i && i < Iarray.length stocks && Iarray.get stocks i > 0)
```

In `catalog.mli` ask for both a law on `find` and an automatic
check of the availability test.

```ocaml
val find : 'a iarray -> int -> 'a option [@@vox.law]
val available : int iarray -> int -> bool
val exact : int iarray -> int -> bool [@@vox.check]
```

```sh
vox model catalog.ml --using shelf.ml
```

Find `Of_Shelf.run₀_take`. Look just before that call for
`Checked.require`. That is where Vox checks the library's rule
inside the client. Why twice? One test is the branch you wrote
in OxCaml. The second is the proof that the chosen branch meets
the library's requirement. It adds nothing to the executable.

Write `catalog.antt`. Compare this with
[the first value proof](GUIDE.md#write-one-proof-and-one-law).
There is an extra pair of comparisons to cover the imported
precondition. The `refl` says that the predicate at this call
is true. The remaining argument identifies the item at `i`.
The author of the stock library keeps `proof_take`. The author
of the catalog owns this stronger theorem.

```antt
from std.Int use ℤ
from std.Option use some
from std.Path use ◌≡◌, ap, refl
from Code.Machine use Buffer, Index, before, same, sameCell, impossible

law_find : {A : Type 0} → (lo hi : ℤ) (xs : Buffer A) (i : ℤ) →
  (at : Index xs.0 i) →
  Code.find lo hi xs i (λ answer. answer ≡ some (xs.1 i at))
law_find lo hi xs i at =
  ((λ _.
      ((λ _.
          ((λ low.
              ((λ high. (refl, ((low, high), λ w.
                  ap (λ x. some x) (sameCell xs i i w at (same i) (same i))))),
               λ past. impossible (before at.1 past))),
           λ negative. impossible (before negative at.0))),
       λ past. impossible (before at.1 past))),
   λ negative. impossible (before negative at.0))
```

```sh
vox prove catalog.ml --using shelf.ml --out catalog-proof
vox verify --module catalog.ml --using shelf.ml catalog-proof
```

Find `law_find` in `catalog-proof/result.json`. It says which
element a successful catalog lookup delivers. The library has
its own result in `catalog-proof/libraries/Shelf`. There
`proof_take` certifies that the library reads inside the array.

### A worker is a caller too

Write `dispatch.ml`. Each position is one independent stock
count. `batch` returns the quantity left, or `None` if we
couldn't ship. `correct` checks this interpretation for every
position. `require` rejects the batch on a nonpositive count
and distinguishes an empty shelf from an invalid negative count.

```ocaml
let reserve stock =
  if Shelf.ready stock then Some (Shelf.ship stock) else None

let batch stocks =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length stocks)
    (fun i -> reserve (Shelf.take stocks i))

let correct stocks =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length stocks)
    (fun i ->
      let n = Iarray.get stocks i in
      match reserve (Shelf.take stocks i) with
      | None -> n <= 0
      | Some left -> n > 0 && left = n - 1)
[@@vox.check]

let require stocks =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length stocks)
    (fun i ->
      let n = Shelf.take stocks i in
      if Shelf.ready n then Shelf.ship n
      else if n = 0 then invalid_arg "empty" else invalid_arg "negative")
```

```sh
vox prove dispatch.ml --using shelf.ml --out dispatch-proof
```

The scheduler supplies a valid position for `Shelf.take`.
It says nothing about stock levels. The test `Shelf.ready`
in `reserve` supplies the second fact that `Shelf.ship` needs.

Try a mistake in a separate `wrong.ml`. Here the local test
has the same name as the library's test.

```ocaml
let ready n = n >= 0
let reserve n = if ready n then Some (Shelf.ship n) else None
```

```sh
vox diagnose wrong.ml --using shelf.ml --run
```

For zero stock the local predicate is true. The library's
predicate is false. The executable can return `Some (-1)`.
The failure is at the call site. No overflow was needed.

### One provider, two clients

Write `vox.project.json`. The two clients have separate proofs
and share one proof of the library.

```json
{
  "modules": [
    {"file": "catalog.ml", "using": "shelf.ml"},
    {"file": "dispatch.ml", "using": "shelf.ml"}
  ]
}
```

Write `main.ml`. The decision to show a line of text and the
way the program lines up the names with the counts are outside
the verified client modules.

```ocaml
let () =
  let names = Iarray.of_list ["ink"; "paper"; "clips"] in
  let stocks = Iarray.of_list [4; 0; 1] in
  let orders = Dispatch.batch stocks in
  Iarray.iteri (fun i value ->
    match Catalog.find names i, value with
    | Some item, Some left -> Printf.printf "%s, %d left\n" item left
    | Some item, None -> Printf.printf "%s unavailable\n" item
    | None, _ -> invalid_arg "unknown item")
    orders
```

```sh
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o ship &&
./ship
```

```text
ink, 3 left
paper unavailable
clips, 0 left
```

Vox proved the shelf once, though the list never mentions it.
Both clients rely on that result, and one copy goes into
the link.

Change the last line in `shelf.ml` to the following.

```ocaml
let ship stock = if stock = 1 then 0 else stock - 1
```

Run `vox build . --json`. Vox proves the shelf again. Both
clients are in the list `recompiled`. Their native code can
contain a copy of `ship`, but their proofs know only its rule.
Neither team's source or handwritten proof needed to change.

There is a difference between this and the
[earlier circuit](GUIDE.md#a-proof-that-survives-a-change-of-library).
The circuit theorem can quantify over any operation obeying
the assumed law. The stock proofs do the same with the rule
for `ship`, which Vox reads from the signature. They can still
unfold `take`, since it has no result rule. Change how `take`
works and both clients need a new proof.

```sh
cd -
make vox-dispatch JOBS=4
```

### When would you keep the direct loop?

[Running the two files together](benchmarks/programs/IMPORTS.md)
took a median 8.645 seconds to prove on the Mac and 8.581
seconds in the Linux guest. An unchanged build with four
workers took 0.958 and 1.363 seconds.

The direct loop took 11.617 and 10.932 ms respectively to
reserve stock at 262,144 positions. At eight domains it took
17.576 and 22.850 ms. Starting the workers and publishing
each answer in order left too little useful work to divide
between the domains. Both loops called the same stock library.
Both ran without the prover.

## Two flags with the same type

A badge is current until the end of its term. A separate flag
says someone has frozen it. Freezing a badge must not change
the term's validity flag or change the owner. Suppose a developer
mixes up `current` and `frozen`. Both fields are Booleans. What
will catch the mistake?

Start with [AnTT configured](GUIDE.md#configure-antt-once).

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-records.XXXXXXXX")
cd "$work"
```

### The record in OxCaml

Put the following in `badge.ml`. The four fields in `issue`
appear in a different order from the declaration. Read the
field labels. The result should be the same.

```ocaml
type role = Visitor | Member | Operator

type 'a badge = {
  owner : 'a;
  role : role;
  current : bool;
  frozen : bool;
}

let issue owner role current frozen = { frozen; current; owner; role }

let correct owner role current frozen =
  let b = issue owner role current frozen in
  b.role = role && b.current = current && b.frozen = frozen

let active { frozen; current; _ } = not frozen && current

let admitted b = active b && not (b.role = Visitor)

let suspend b = { b with frozen = true }

let blocked b = not (admitted (suspend b))

let unchanged b =
  let after = suspend b in
  after.current = b.current && after.role = b.role

let owner b = b.owner

let transfer b owner = { b with owner }

let rec suspend_all = function
  | [] -> []
  | b :: rest -> suspend b :: suspend_all rest

let rec owners = function
  | [] -> []
  | b :: rest -> owner b :: owners rest

let rec denied = function
  | [] -> true
  | b :: rest -> not (admitted b) && denied rest

let closed badges = denied (suspend_all badges)
```

The field holding the owner can contain any type. `active`
opens just the two fields it uses. `suspend` builds a new
record with one change. The caller can still read the
original record. `transfer` can even change the type of owner,
for example from a name to a numeric ID.

Write `badge.mli`. Require three checks on individual badges,
a fourth check on a whole list and separate laws about the
values we must keep.

```ocaml
type role = Visitor | Member | Operator

type 'a badge = {
  owner : 'a;
  role : role;
  current : bool;
  frozen : bool;
}

val issue : 'a -> role -> bool -> bool -> 'a badge
val correct : 'a -> role -> bool -> bool -> bool [@@vox.check]
val admitted : 'a badge -> bool
val suspend : 'a badge -> 'a badge [@@vox.law]
val blocked : 'a badge -> bool [@@vox.check]
val unchanged : 'a badge -> bool [@@vox.check]
val owner : 'a badge -> 'a
val transfer : 'a badge -> 'b -> 'b badge [@@vox.law]
val suspend_all : 'a badge list -> 'a badge list [@@vox.law]
val owners : 'a badge list -> 'a list
val closed : 'a badge list -> bool [@@vox.check]
```

### Follow a label through the compiler

```sh
vox model badge.ml
vox model badge.ml --goal closed --cases 0
```

Look for `Make_badge`. The generated constructor takes fields
in declaration order. A projection selects a particular field.
An update opens the input record once and reconstructs it with
the unchanged fields and the new values. In the JSON capture
each declared label has its own compiler identity. A different
record type can use the same spelling.

An owner can take arbitrarily many values. The three roles
and the two flags make twelve combinations. Vox tries each
combination while leaving the owner arbitrary. AnTT checks
the coverage. This gives twelve cases each for `correct`,
`blocked` and `unchanged`. The list in `closed` has no fixed
length. We’ll use induction.

### Which values survived?

Write `badge.antt`. The first proof has exactly the type Vox
gave us. The other three statements are ours.

```antt
from std.List use List, [], ◌∷◌
from std.Path use ◌≡◌, refl, ap
from Code use badge, Make_badge, owner, suspend, transfer, suspend_all, owners

proof_closed : Code.Goal_closed
proof_closed A [] = refl
proof_closed A ((Make_badge _ _ _ _) ∷ xs) = proof_closed A xs

law_suspend : {A : Type 0} → (b : badge A) →
  owner (suspend b) ≡ owner b
law_suspend (Make_badge _ _ _ _) = refl

law_transfer : {A B : Type 0} → (b : badge A) (y : B) →
  owner (transfer b y) ≡ y
law_transfer (Make_badge _ _ _ _) _ = refl

law_suspend_all : {A : Type 0} → (xs : List (badge A)) →
  owners (suspend_all xs) ≡ owners xs
law_suspend_all [] = refl
law_suspend_all ((Make_badge x _ _ _) ∷ xs) =
  ap (λ ys. x ∷ ys) (law_suspend_all xs)
```

For the empty list, `closed` computes to true. For a head badge,
`suspend` sets `frozen` to true. The first test in `active`
therefore fails regardless of the other fields. What remains is
the same question about the tail. Apply `proof_closed` to that
shorter list.

The next two laws open the record and check the owner by
computation. The last law has more to say. The list of owners
must remain equal as a list. In the inductive step `ap` puts
the same owner back at the head on both sides.

### Who proved what?

```sh
vox check badge.ml --cases 36
```

Here are four lines from that report.

```text
    12  correct  property by Vox
    20  suspend  author's law law_suspend in badge.antt:9
    28  owner  no direct claim
    44  closed  exact goal proof_closed in badge.antt:5
```

Read the left column as line numbers in `badge.ml`. For a
handwritten proof the last column takes you to its statement
in `badge.antt`. In the full report, Vox proves three
properties. One theorem in `badge.antt` completes the
generated goal. The other three state their own laws.
`owner` has no direct claim. Its code still matters to
the law about suspension.

A second check reuses the local proof after checking its
inputs and evidence. To ask for an independent replay and
keep its output in a new directory, use the following pair.

```sh
vox prove badge.ml --cases 36 --out checked
vox verify --module badge.ml checked
```

Why exactly 36? Three checks each require twelve cases. Try
changing the limit to 35 and the destination to `small`.
Vox should report V402. This says the automatic proof exceeds
the requested budget. The program can still be correct.

### Make two errors

Change the right side of `issue` to swap just the two flags.

```ocaml
{ frozen = current; current = frozen; owner; role }
```

```sh
vox diagnose badge.ml --run
```

Look for a call to `Badge.correct` with different values for
the two flags. The type checker allows this program. The
property about construction is false. Restore `issue`.

Now replace the entire `suspend_all` definition with this one.

```ocaml
let rec suspend_all (xs : 'a badge list) : 'a badge list =
  match xs with
  | [] -> []
  | _ :: rest -> suspend_all rest
```

```sh
vox prove badge.ml --out missing
```

The result is always empty. Every badge in the result is
indeed blocked. The proof of `closed` still works. AnTT should
reject `law_suspend_all`. We promised to keep the first owner,
and there is no longer a first element to attach. Restore the
original `badge.ml`.

### Try two kinds of owners

Write `main.ml`. Strings and integers work because the proof
never inspects the contents of the owner field.

```ocaml
open Badge

let () =
  let alice = issue "Alice" Member true false in
  let bob = issue "Bob" Visitor true false in
  let before = [alice; bob; alice] in
  let after = suspend_all before in
  Printf.printf "before %b %b, after %b\n"
    (admitted alice) (admitted bob) (List.exists admitted after);
  Printf.printf "%s\n" (String.concat ", " (owners after));
  Printf.printf "new owner %d\n" (owner (transfer alice 42))
```

```sh
dir=$(vox build badge.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/badge.cmx" main.ml -o badges &&
./badges
```

```text
before true false, after false
Alice, Bob, Alice
new owner 42
```

The native client runs outside the proof. It illustrates the
rules we chose for this example. The definitions do not model
identity checks, time or a real access system.

```sh
cd -
make vox-records JOBS=4
```

### What does a second flag cost?

[Compare two clients](benchmarks/programs/RECORDS.md) of
`suspend_all`. Each updates 262,144 badges. One checks every
field against the original. The other asks only whether
anybody can still enter. Both allocate the same amount.

On the Mac the full comparison took a median 3.647 ms in a
direct loop and 0.919 ms in a pool of eight domains. In
the Linux guest it took 4.896 and 1.891 ms. Four domains
were nearly as fast there at 1.909 ms and kept peak
resident memory down to 51.9 MiB from 72.9 MiB.

Vox checked the badge functions. The benchmark supplies
the parallel loop. The executable uses neither proof assistant.

## Can Vox do induction for me?

You have a photo album whose pages can contain other pages.
A missing photo should be filled with a default. Every album
that finishes printing must be complete. Can we prove this
for all possible layouts in an ordinary OxCaml file?

### Start with one file

With [AnTT configured](GUIDE.md#configure-antt-once), make a
directory for this chapter.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-album.XXXXXXXX")
cd "$work"
```

Write `album.ml`. A page is either a single tile or an ordered
pair of pages. For an album in progress, the tile holds an
optional value. The value itself can be anything.

```ocaml
type 'a page = Tile of 'a | Spread of 'a page * 'a page

let rec fill fallback = function
  | Tile None -> Tile (Some fallback)
  | Tile (Some x) -> Tile (Some x)
  | Spread (l, r) -> Spread (fill fallback l, fill fallback r)

let rec complete = function
  | Tile None -> false
  | Tile (Some _) -> true
  | Spread (l, r) -> complete l && complete r

let filled fallback page = complete (fill fallback page)
[@@vox.check]

let rec render fallback = function
  | Tile None -> Tile fallback
  | Tile (Some x) -> Tile x
  | Spread (l, r) -> Spread (render fallback l, render fallback r)
```

Read the two traversals separately. The printer fills holes
with `fill`. The inspector checks for gaps with `complete`.
They come together in `filled`. We wrote this property and
asked Vox to prove it. There is no interface or companion yet.

```sh
vox model album.ml
vox prove album.ml --out automatic --cases 3
vox verify --module album.ml automatic
```

### Why are three cases enough?

Read the equations for `check_filled` in `automatic/Code.antt`.
They cover the entire type.

| Case | Reason |
| --- | --- |
| A tile with no photo | Filling it inserts the fallback. |
| A tile with a photo | The photo stays in place. |
| A spread | Filling the left and right pages gives two complete pages. |

The last row is the induction step. Vox supplies two
recursive calls to AnTT's `simp`, one for each immediate
child. The fallback stays the same. AnTT checks that those
calls are on smaller pages, that every shape is covered and
that the two facts together give the required result. We get
a theorem for every finite page and all possible photo types.

Here the first argument is the fallback. The second drives
the induction. Vox follows the calls in `filled` to see which
argument the program recurses on. For a list the corresponding
smaller value is its tail. This is how Vox can now handle the
[missing readings](GUIDE.md#how-can-a-correct-proof-lose-all-the-readings)
without our hand proof of `full`.

Try `vox prove album.ml --out small --cases 2`. The budget
limits the number of proof cases. It never limits the size of
an album in the theorem. You can still use
`vox model album.ml --goal filled --cases 0` to start
`proof_filled` by hand.

### Ask Vox for the individual cases

Suppose you want to take over just this proof. Start with
the working `album.ml` and no companion or interface yet.

```sh
vox model album.ml --goal filled --split > sketch.antt
cat sketch.antt
```

The declaration is `proof_filled : Code.Goal_filled`.
You get three equations. Each has a `?` where AnTT needs a
proof and a comment with a suggested term. The same case
analysis powers the automatic proof. The draft leaves the
choice of term to you. Vox does no proof checking during
`model`. It leaves your existing files alone.

In the first two equations, replace the hole by `refl`.
The definition of `complete` computes to true after `fill`.
In the last equation try the suggested `Prim.simp` term.
It uses the same fallback and a hypothesis about each
smaller page. Copy the term after `-- Try` into the hole.
Keep the imports at the top.

```sh
cp sketch.antt album.antt
vox prove album.ml --cases 0 --out mine
vox verify --module album.ml mine
mv album.antt finished.antt
```

The case budget can now be zero because you supplied all
the equations. If you leave a hole, the proof fails.
The last command sets your version aside so the next
experiment can try the automatic proof again.

Use `--split` for a case analysis in one data module.
Use plain `--goal` for the unsplit question, including
machine safety and parallel worker goals.

### Skip a page

Save the working file with `cp album.ml album.saved`. Change
the last case of `fill` to return the original right page.

```ocaml
  | Spread (l, r) -> Spread (fill fallback l, r)
```

```sh
vox prove album.ml --out skipped
vox diagnose album.ml --run
```

The first command reports `V110` and a spread that goes wrong.
The second also runs your compiled code. A spread with two
empty tiles suffices. The inspector can still see the empty one on the
right. Only run native examples on code you trust.

### Print the wrong album

Replace that same line again. This time fill both pages
and reverse them.

```ocaml
  | Spread (l, r) -> Spread (fill fallback r, fill fallback l)
```

Run `vox prove album.ml --out swapped`. **The proof passes.**
Each page is complete. The statement never asked whether the
order was correct.

Write `album.mli`. We can require a second property as a
condition of using this interface.

```ocaml
type 'a page = Tile of 'a | Spread of 'a page * 'a page

val fill : 'a -> 'a option page -> 'a option page [@@vox.law]
val complete : 'a option page -> bool
val filled : 'a -> 'a option page -> bool [@@vox.check]
val render : 'a -> 'a option page -> 'a page
```

Try `vox prove album.ml`. It should report a missing `law_fill`.

The function `render` describes the intended printout directly.
It removes the option layer and chooses the default in a single
step. Rendering a filled page should give precisely the same tree
as rendering its input with the same fallback. Write `album.antt`.

```antt
from Code use page, Tile, Spread, fill, render
from std.Option use Option, none, some
from std.Path use ◌≡◌, refl, ap₂

mod _ {A : Type 0} where
  law_fill : (d : A) (p : page (Option A)) →
    render d (fill d p) ≡ render d p
  law_fill d (Tile none) = refl
  law_fill d (Tile (some x)) = refl
  law_fill d (Spread l r) =
    ap₂ Spread (law_fill d l) (law_fill d r)
```

The first two clauses hold by computation. In the third clause
we use `ap₂`. Given a function of two arguments, equal inputs
on the left and equal inputs on the right give equal outputs.
Here the function is the `Spread` constructor.

Run `vox prove album.ml` again. Now AnTT rejects the proof
because we put the right page on the left. Restore the original.

```sh
cp album.saved album.ml
vox prove album.ml --out checked
vox verify --module album.ml checked
```

Read the two claims in the output. Vox supplied the proof of
`Code.check_filled`. We supplied the statement and proof of
`law_fill`. Both refer to the same implementation of `fill`.

### See the printout

Save this program in `main.ml`.

```ocaml
open Album

let rec show = function
  | Tile name -> name
  | Spread (l, r) -> "(" ^ show l ^ ", " ^ show r ^ ")"

let () =
  let album =
    Spread (Tile (Some "oak"), Spread (Tile None, Tile (Some "pine"))) in
  let with_photos = fill "sky" album in
  Printf.printf "complete %b -> %b\n" (complete album) (complete with_photos);
  print_endline (show (render "unused" with_photos))
```

```sh
dir=$(vox build album.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/album.cmx" main.ml -o album &&
./album
```

```text
complete false -> true
(oak, (sky, pine))
```

The placeholder “unused” is deliberately different. If filling
worked, the renderer never needs it.

The [test](examples/album/test.t) uses two defaults
on every layout of up to six tiles holding a Boolean or a gap.
It also checks a deeply nested album, byte equality with direct
compilation and the two mistakes above. Run it from the checkout.

```sh
cd -
make vox-album JOBS=4
```

### Does depth matter?

[Compare two batches](benchmarks/programs/INDUCTION.md) of
1,024 albums each. Both contain the same 262,144 tiles
in the same order. One keeps splitting a page in half.
The other peels off one tile at a time.

At eight domains filling and checking a balanced batch
took a median 0.881 ms on the Mac and 1.656 ms in the
Linux guest. The deeper batch took 0.889 and 1.701 ms.
Workers shared whole albums. Each worker still filled
its own album sequentially.

The induction covers every finite depth. It gives no
guarantee that the machine has enough stack space for
a particular album.

## Can one pass replace two?

Suppose one function reads an optional switch setting and
another turns a setting into a label. You could read the
whole list first and label every result in a separate pass.
Or you could make a label as soon as you read a setting.
Do the answers agree for every list?

### Write a function that takes a function

With [AnTT configured](GUIDE.md#configure-antt-once), work
in a new directory.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-pipeline.XXXXXXXX")
cd "$work"
```

Write `pipeline.ml`. Its `map` is ordinary OxCaml.

```ocaml
let rec map f = function
  | [] -> []
  | x :: xs -> f x :: map f xs

let rec same_length xs ys =
  match xs with
  | [] -> (match ys with [] -> true | _ :: _ -> false)
  | _ :: xs ->
      (match ys with [] -> false | _ :: ys -> same_length xs ys)

let keeps_length f xs = same_length xs (map f xs)

let twice f g xs = map g (map f xs)

let once f g xs = map (fun x -> g (f x)) xs

let invert x = not x

let inverted xs = map invert xs

let defaults d xs = map (function None -> d | Some x -> x) xs
```

The name `f` in the first clause of `map` stands for a
function supplied by the caller. Each occurrence of `f x`
uses that same function. In `once`, the anonymous function
closes over both `f` and `g`. In `inverted` the callback is
a named definition in this file. In `defaults` it is a
pattern match with access to `d`.

Write `pipeline.mli`.

```ocaml
val map : ('a -> 'b) -> 'a list -> 'b list
val keeps_length : ('a -> 'b) -> 'a list -> bool [@@vox.check]
val twice : ('a -> 'b) -> ('b -> 'c) -> 'a list -> 'c list
val once : ('a -> 'b) -> ('b -> 'c) -> 'a list -> 'c list [@@vox.law]
val inverted : bool list -> bool list
val defaults : 'a -> 'a option list -> 'a list
```

In `('a -> 'b) -> 'a list -> 'b list`, the first pair of
parentheses matters. The first argument is itself a function.
We can give it any input type and an entirely different output
type. The result of `f` becomes the input of `g`.

```sh
vox model pipeline.ml
vox model pipeline.ml --goal keeps_length
```

Vox reads the types from this compilation. Look for the check
on an empty list and the step on a head and a tail. The proof
uses the result on the tail **with the same function**. It
works without knowing the value that `f` returns. The second
command prints the exact theorem and a proof template in case
you want to do that induction by hand.

### Which functions can I supply?

The model has a comment about each public function argument.
`once` has two such arguments. Each must be pure, total and
deterministic on its inputs. In particular it must return a
value, have no side effects and give the same answer whenever
given the same input.

Take two elements `x` and `y`. In two passes both calls to
`f` finish before either call to `g`. In one pass the callbacks
are composed at each element. An effect such as appending to
a log could expose the difference. A raised exception could
change which call fails first. OxCaml's function type alone
does not exclude those behaviors.

Vox translates each supported local callback body. A library
cannot inspect every future caller. If you supply a function
from unchecked code, those obligations are yours. We keep
the conditions with the proof, including in a cached build.
Use `--json` and inspect `callbacks` for argument positions,
counting from one.

### Prove that the elements agree

If you replace `f x ::` with `f x :: f x ::` in `map`, even the
one-element list `[false]` with the identity function grows
to two elements. Restore the original program for the proof.
There is a subtler problem. Exchanging the first two results
would preserve length.

The interface asks for `law_once`. Decide what it should say.
We want the complete list from `once` to equal the complete
list from `twice`. Save this as `pipeline.antt`.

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

The letters `A`, `B` and `C` stand for the original, intermediate
and final types. Neither traversal changes an empty list. When
there is a head `x`, both programs produce `g (f x)` at the
front. The recursive proof says the remaining lists agree.
`ap` takes this equality through the function that attaches
the same head to each tail.

```sh
vox prove pipeline.ml --cases 2 --out checked
vox verify --module pipeline.ml checked
```

The two claims are `Code.check_keeps_length` and `law_once`.
Vox supplied the first proof. You supplied the second. Both
kernels checked them.

### Run the native program

Enter `main.ml`. This client supplies the two concrete functions.
The words are intentionally inverted because the label describes
the **next** action for a switch.

```ocaml
let () =
  let readings = [Some true; None; Some false] in
  let use_reading = function None -> false | Some x -> x in
  let label x = if x then "off" else "on" in
  let labels = Pipeline.once use_reading label readings in
  assert (Pipeline.keeps_length use_reading readings);
  assert (Pipeline.twice use_reading label readings = labels);
  assert (Pipeline.inverted (Pipeline.defaults false readings) =
          [false; true; true]);
  print_endline (String.concat ", " labels)
```

```sh
dir=$(vox build pipeline.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/pipeline.cmx" main.ml -o pipeline &&
./pipeline
```

Expect `off, on, on`. The middle setting is missing and the client
supplies `false`. The caller chose the one-pass implementation.
Having a proof of the equality gives you permission to choose.
Vox does not rewrite the native program for you.

From the checkout, run the [installed checks](examples/pipeline/test.t)
for both kinds of induction, a deliberately reordered result,
the one-element counterexample and 29,524 short input lists.

```sh
cd -
make vox-pipeline JOBS=4
```

### What did the second pass cost?

[Run the two versions](benchmarks/programs/FUSION.md) on
1,024 lists with 256 readings each. Turn a missing reading
into −1. Then replace negative readings with zero and add
one to the rest. Check the value at every position.

On the Mac, eight domains took a median 0.929 ms for two
passes and 0.732 ms for one. The single pass allocated
6,250,496 fewer bytes per batch on both the Mac and its
Linux guest. In the busy guest eight domains usually took
longer than a direct call.

The proof lets us choose either version for the same
answer. It takes an experiment to tell which one is faster
for a particular input and machine.

## What belongs in the result?

A table holds a key and a value in every row. A client needs
two columns instead. We want the signature of the operation
to promise that both columns have one entry per row.
That promise is a **postcondition**. It is a statement about
the value a function returns.

### Write a predicate on inputs and output

With [AnTT configured](GUIDE.md#configure-antt-once), start
a new project.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-columns.XXXXXXXX")
cd "$work"
```

Write `columns.ml`.

```ocaml
let rec same_length xs ys =
  match xs with
  | [] -> (match ys with [] -> true | _ :: _ -> false)
  | _ :: xs ->
      (match ys with [] -> false | _ :: ys -> same_length xs ys)

let aligned (rows : ('a * 'b) list) ((keys, values) : 'a list * 'b list) =
  same_length rows keys && same_length rows values

let rec split = function
  | [] -> [], []
  | (key, value) :: rows ->
      let keys, values = split rows in
      key :: keys, value :: values

let rec join keys values =
  match keys with
  | [] -> []
  | key :: keys ->
      (match values with
       | [] -> []
       | value :: values -> (key, value) :: join keys values)
```

The operation is `split`. The function `aligned` takes the
original input, followed by the actual pair of lists that
`split` produces. It checks the length of each column.
Its type annotations tell the compiler that the key type is
the same in the rows and in the first column, and likewise
for the values in the second column.

Write `columns.mli`.

```ocaml
val aligned : ('a * 'b) list -> 'a list * 'b list -> bool
val split : ('a * 'b) list -> 'a list * 'b list
  [@@vox.ensures aligned] [@@vox.law]
val join : 'a list -> 'b list -> ('a * 'b) list
```

The signature asks for two things. The first request,
`[@@vox.ensures aligned]`, names the predicate. The second,
`[@@vox.law]`, asks for another theorem whose statement we
will supply ourselves. A caller needs to see `aligned` to
know what the first promise means. The helper `same_length`
can stay private.

```sh
vox model columns.ml
vox model columns.ml --goal split --cases 0
```

### Understand the generated statement

Look for `contract_split` in the first output. Here is the
mathematical content with the type arguments left implicit.

```antt
(rows : List (A × B)) → aligned rows (split rows) ≡ true
```

The general statement quantifies over both types. It uses
the **actual result** of `split rows`. If we instead asked for
`aligned rows columns` for arbitrary columns, the statement
would be false. If we claimed only that some suitable columns
exist, we could never hold this implementation to account.

The generated proof uses two cases. Two empty lists satisfy
the requirement for an empty table. A row at the front adds
one element to each column. The remaining obligation is
exactly the theorem about the rest of the table.

To do that step yourself, the second command prints the
`Code.Goal_split` template. You can append these three lines
to the companion we write next.

```antt
proof_split : Code.Goal_split
proof_split A B [] = refl
proof_split A B ((k, v) ∷ rows) = proof_split A B rows
```

With those lines, `vox prove columns.ml --cases 0` works.
Leave them out for the first run to try automatic induction.

### Keep the keys with the right values

Two lists of the right length can still describe a different
table. For example, exchanging `oak` and `elm` but keeping both
counts could assign a count to the wrong tree.

A stronger promise is that reconstructing the table always
gives the original list of rows. Save this in `columns.antt`.

```antt
from Code use split, join
from std.List use List, [], ◌∷◌
from std.Path use ◌≡◌, refl, ap

mod _ {A B : Type 0} where
  law_split : (rows : List (A × B)) →
    join (split rows).0 (split rows).1 ≡ rows
  law_split [] = refl
  law_split ((k, v) ∷ rows) =
    ap (λ rest. (k, v) ∷ rest) (law_split rows)
```

`.0` and `.1` select the first and second columns in AnTT.
For each row, the program puts the key on the left and the
value on the right. Joining them puts back the very same pair.
Use `ap` to put it in front of the equality for the remaining
rows. This proves the order and association of the entries
even when a key occurs more than once.

```sh
vox prove columns.ml --out checked --cases 2
vox verify --module columns.ml checked
```

Look for `Code.contract_split` and `law_split`. The
[test](examples/columns/test.t) changes the join
to exchange two keys. The generated length proof still passes.
The law fails. It also removes a value during splitting. The
postcondition catches that mistake on a table with just one row.

### Run it with duplicate keys

Save `main.ml`.

```ocaml
let () =
  let rows = ["oak", 4; "elm", 2; "oak", 7] in
  let keys, values = Columns.split rows in
  assert (Columns.aligned rows (keys, values));
  assert (Columns.join keys values = rows);
  Printf.printf "%s = %s\n" (String.concat ", " keys)
    (String.concat ", " (List.map string_of_int values))
```

```sh
dir=$(vox build columns.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/columns.cmx" main.ml -o table &&
./table
```

The output is `oak, elm, oak = 4, 2, 7`. The first and last
keys are equal. Each retains its own count. The client calls
`aligned` explicitly as an example. The attribute itself adds
no runtime check. Return to the checkout to run the tests.

```sh
cd -
make vox-columns JOBS=4
```

### Do I have to join the lists to know they line up?

The reconstruction law applies even if the client never calls
`join`. A consumer can walk both columns together and avoid
allocating another list of pairs.

[Try the two clients](benchmarks/programs/COLUMNS.md) on a
batch of 1,024 tables with 256 rows each. Both check key,
value and position. Reading the columns together saves 48
bytes per row, or 12 MiB per batch on both hosts. The Mac at
eight domains took a median 1.642 ms this way and 1.959 ms
with reconstruction. Four domains gave the lowest medians
in the Linux guest. The measured work includes reading every
entry of the answer.

## When is a call allowed?

Suppose an inbox can be empty. A client would like to look
at the first message. One part of the system only deals with
nonempty queues. Another has to accept every queue. We will
give them different promises and check the calls between them.

With [AnTT configured](GUIDE.md#configure-antt-once), begin
in a new directory.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-inbox.XXXXXXXX")
cd "$work"
```

### Choose the promise at each boundary

Save the implementation in `inbox.ml`.

```ocaml
let ready = function [] -> false | _ :: _ -> true

let supplied (xs : 'a list) = function
  | None -> false
  | Some (_ : 'a) -> ready xs

let first = function
  | [] -> None
  | x :: _ -> Some x

let peek xs =
  if ready xs then first xs else None

let safe xs =
  not (ready xs) || supplied xs (first xs)

let rec map f = function
  | [] -> []
  | x :: xs -> f x :: map f xs

let heads queues = map peek queues

let rec suffixes = function
  | [] -> []
  | x :: xs -> first (x :: xs) :: suffixes xs

let wrap x = Some x
```

`first` has a value for every list, including `[]`. We only
promise to supply a message when the list has one. `peek`
is the wrapper that accepts every list. Save the promises in
`inbox.mli`.

```ocaml
val ready : 'a list -> bool
val supplied : 'a list -> 'a option -> bool
val first : 'a list -> 'a option
  [@@vox.requires ready] [@@vox.ensures supplied]
val peek : 'a list -> 'a option
val safe : 'a list -> bool [@@vox.check]
val map : ('a -> 'b) -> 'a list -> 'b list
val heads : 'a list list -> 'a option list
val suffixes : 'a list -> 'a option list [@@vox.law]
val wrap : 'a -> 'a option
```

Read the signature of `first` in two directions.

- The caller has to establish `ready xs` before the call.
  This is the **precondition**.
- Under that assumption, the implementation has to establish
  `supplied xs (first xs)`. This is the **postcondition**.

The types keep the message type consistent. The postcondition
says there is a message. It does not yet tell us which one.

### Inspect a proof that nobody requested

```sh
vox model inbox.ml
vox model inbox.ml --goal peek
```

Look for `Code.calls_peek` in the list of claims or
`calls_peek` in the generated AnTT. The declaration of `peek`
carries no attribute. By calling `first` it has taken on a
proof obligation. Vox defines a Boolean `admit₀peek xs` for
the calls the body will make. With type arguments omitted,
the definition reads as follows.

```antt
admit₀peek xs = cond (ready xs) (ready xs) true
```

The outer test is the branch in `peek`. The second `ready xs`
is the precondition at the actual call. The last `true` means
that the empty branch makes no restricted call. In the proof,
an empty list takes the last branch. Every nonempty list
satisfies the precondition. The second command above asks
for exactly that theorem. To supply its proof yourself, append
these lines to the companion we will write below.

```antt
proof_peek : Code.Goal_peek
proof_peek A [] = refl
proof_peek A (x ∷ xs) = refl
```

Try the automatic proof first. The body of `safe` illustrates
a less visible branch. On `[]`, `not (ready xs)` is true, so
`||` skips the right side. Reverse the operands and the same
Boolean comes back, but now `first []` runs. Vox rejects that
version. It also rejects `map first queues`. Use `map peek`
so that even an empty queue is a valid input to the callback.

### Check what the client actually keeps

`suffixes` takes the head of each nonempty suffix. For
`[oak; pine; oak]` those suffixes start with oak, pine and
oak. The constructor in `first (x :: xs)` makes nonemptiness
immediate. Returning a list of missing answers would still
meet the call conditions. State the stronger result in
`inbox.antt`.

```antt
from Code use suffixes, map, wrap
from std.List use List, [], ◌∷◌
from std.Option use some
from std.Path use ◌≡◌, refl, ap

mod _ {A : Type 0} where
  law_suffixes : (xs : List A) → suffixes xs ≡ map wrap xs
  law_suffixes [] = refl
  law_suffixes (x ∷ xs) =
    ap (λ tail. (some x) ∷ tail) (law_suffixes xs)
```

`law_suffixes` says that every input survives, in the same
position, wrapped in `Some`. The AnTT constructor is `some`.
The proof adds the same head to both sides of the equality
for the remaining list.

```sh
vox prove inbox.ml --out checked
vox verify --module inbox.ml checked
```

Both kernels should check five claims. They cover the
promise made by `first`, the calls made by `peek`, the
Boolean and calls of `safe`, the calls of `suffixes` and
the stronger law. Now save the client in `main.ml`.

```ocaml
let show = function None -> "-" | Some x -> x

let () =
  let morning = ["oak"; "pine"; "oak"] in
  let queues = [[]; morning; ["elm"]] in
  assert (List.for_all Inbox.safe queues);
  print_endline (String.concat ", " (List.map show (Inbox.heads queues)));
  print_endline (String.concat ", " (List.map show (Inbox.suffixes morning)))
```

```sh
ocamlopt.opt -O3 -I checked checked/inbox.cmx main.ml -o messages
./messages
```

The two lines are `-, oak, elm` and `oak, pine, oak`.
The first queue was empty. The client links ordinary native
code. Any client outside the checked module must respect
`ready` when calling `first` directly. The attribute adds
no runtime guard.

### Find an invalid call whose result is ignored

After running the client, add a public helper temporarily.

```sh
echo "val touch : 'a list -> bool" >> inbox.mli
echo 'let touch xs = let _ = first xs in true' >> inbox.ml
vox diagnose inbox.ml --run
```

`touch []` returns true. The call it made required
`ready []`, which returned false. With permission to execute
the module, Vox can show that input at the call site. The
proof fails there too. More complicated branches may have
no native example. A missing example establishes nothing.

Return to the checkout for the [tests](examples/inbox/test.t),
including a hand proof about the tail of a list.

```sh
cd -
make vox-inbox JOBS=4
```

### Does the precondition add a check to my program?

The generated proof discharges the obligation at the call
to `first`. The function still has its ordinary empty-list
case. Vox inserts no test of `ready` into the executable.

[Compare the two ways of collecting messages](benchmarks/programs/DOMAINS.md).
Both allocated the same number of bytes at every capacity.
On the Mac, eight domains processed 262,144 messages in a
median 1.007 ms with `suffixes` and 1.048 ms with `map wrap`.
Four domains gave the lowest medians in the Linux guest,
where the two versions each won six of twelve rounds.

## Can these functions share a file?

Consider a job that can wait, run or finish. Once it finishes,
it must stay finished. A separate timer counts down its
remaining time. A negative duration already counts as expired.
We want to check the state transitions and the timer arithmetic
together and ship them as one OxCaml module.

With [AnTT configured](GUIDE.md#configure-antt-once), create
a directory for this example.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-timers.XXXXXXXX")
cd "$work"
```

### Draw the boundary in the signature

Save this as `timers.mli`.

```ocaml
type phase = Waiting | Running | Finished
val running : int -> bool
val start : phase -> phase
val tick : int -> int [@@vox.requires running]
val left : int -> int
val update : bool -> phase -> phase
val terminal : bool -> bool [@@vox.check]
val close : phase list -> phase list [@@vox.law]
val done_all : phase list -> bool
val closed : phase list -> bool [@@vox.check]
val timers : int iarray -> int iarray
val valid : int iarray -> bool iarray [@@vox.check]
```

There is one variant and there are several plain functions.
The `tick` operation is defined for positive times. Its
callers owe the test `running`. The more convenient `left`
accepts any machine integer. We also ask for two properties
of the states and a third about every result in a parallel
array.

Write the implementation in `timers.ml`. Keep the definitions
in a convenient order for the reader.

```ocaml
type phase = Waiting | Running | Finished

let running n = n > 0

let start = function
  | Waiting -> Running
  | Running -> Running
  | Finished -> Finished

let tick n = n - 1

let left n = if running n then tick n else 0

let update expired phase =
  if expired then Finished else start phase

let terminal expired =
  update expired Finished = Finished

let rec close = function
  | [] -> []
  | (_ : phase) :: xs -> Finished :: close xs

let rec done_all = function
  | [] -> true
  | x :: xs -> x = Finished && done_all xs

let closed xs = done_all (close xs)

let timers input =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length input)
    (fun i -> left (Iarray.get input i))

let valid input =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length input)
    (fun i ->
      let n = Iarray.get input i in
      let t = left n in
      if running n then t >= 0 && t < n else t = 0)
```

In `closed`, the list might have any number of entries, so
a proof has to deal with the tail. In `valid`, a subtraction
could overflow before a comparison. The order matters. Guard
`tick` with `running` before doing the subtraction. This also
makes `left min_int` return zero safely.

### Inspect two obligations

```sh
vox model timers.ml --goal closed
vox model timers.ml --goal tick
vox model timers.ml --json
```

The first statement says that every state in the closed
list is finished. The second has bounds for a signed machine
integer and the hypothesis that the timer is running.
Look for `groups` in the JSON. It tells you which functions
use data equations and which use machine calculations.

Why can Vox use two models in one file? The state functions
call other state functions. The clock functions call other
clock functions. Vox follows each call, reference and named
predicate in both directions to check that these two groups
are independent. The compiler supplies the types behind all
those names. Reordering unrelated definitions does not move
a clock operation into the list proof.

### Write one additional law

It should make no difference whether we close a list once
or twice. This is **idempotence**. Put the proof in
`timers.antt`.

```antt
from Code use close, Finished, phase
from std.List use List, [], ◌∷◌
from std.Path use ◌≡◌, refl, ap

law_close : (xs : List phase) → close (close xs) ≡ close xs
law_close [] = refl
law_close (x ∷ xs) = ap (λ ys. Finished ∷ ys) (law_close xs)
```

Both sides return the empty list on the empty input. For a
nonempty list, both sides put `Finished` at the front. The
only question concerns the rest of the list. Apply the same
constructor to both sides of the induction hypothesis.

```sh
vox prove timers.ml --out checked
vox verify --module timers.ml checked
```

This one command for the entire module checks eight claims
about the program and twelve about the scheduler. Breaking
either group stops publication of the checked native object.
[Try the negative cases](examples/timers/test.t) to see
a call of `tick 0` whose result gets discarded and a transition
that changes a finished job.

### Connect the answers in a client

Save this as `main.ml`.

```ocaml
open Timers

let show = function
  | Waiting -> "waiting"
  | Running -> "running"
  | Finished -> "finished"

let () =
  let phases = [: Waiting; Running; Finished :] in
  let input = [: 3; 1; 2 :] in
  let left = timers input in
  let results = Iarray.mapi (fun i state ->
    update (Iarray.get left i = 0) state) phases in
  assert (Iarray.for_all Fun.id (valid input));
  let rows = Iarray.to_list results in
  assert (closed rows);
  print_endline (String.concat ", " (List.map show rows))
```

```sh
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/timers.cmx main.ml -o run
./run
```

The client prints `running, finished, finished`. One job
started. One used its last unit of time. The job on the
right was already finished, even though its timer still
had time left.

Notice where the two kinds of values meet. The client tests
each remaining time against zero and passes the Boolean to
`update`. We have proved the properties in `timers.mli`.
The code in `main.ml`, including the correspondence between
the array of timers and the array of states, remains a
responsibility of that client.

```sh
cd -
make vox-timers JOBS=4
```

### Should I update the clocks in parallel?

[Measure the two operations](benchmarks/programs/MIXED.md)
before choosing. The subtraction is cheap. With several domains
each result first goes into a slot where the library can store
a value or an exception. Then the library reads the slots in
order. In this measurement the library wrapped each result.
That version allocated about 6 MiB in addition to the output
array for a batch of 262,144 clocks on either system.

The Mac updated a batch in a median 3.386 ms with a direct
loop and 10.711 ms with eight domains. On both hosts, for both
operations, every run at two, four or eight domains took longer
than its direct counterpart. For a loop this small I would keep
the checked `left` function and call it directly.

## What happens in the next batch?

Imagine receiving a new batch of temperatures every second.
Each batch needs the [same correction](GUIDE.md#which-reading-did-we-get).
The first implementation asked the runtime to start and join
workers on each call. Can the next batch borrow the same
workers and keep the same guarantees?

With [AnTT configured](GUIDE.md#configure-antt-once), start in
an empty directory.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-pools.XXXXXXXX")
cd "$work"
```

### Make ownership part of the interface

Write `batches.mli`.

```ocaml
val bump : int option -> int option
val batch : int option iarray -> int option iarray
val repeat : Aurox.Parallel.pool -> int option iarray -> int option iarray
val correct : int option iarray -> bool iarray [@@vox.check]
val verify_batch : Aurox.Parallel.pool -> int option iarray -> bool iarray [@@vox.check]
val require : Aurox.Parallel.pool -> int option iarray -> int iarray
```

Compare `batch` with `repeat`. The former takes the readings.
The latter first takes an abstract handle to a pool, then the
same kind of readings. The coordinator that owns the pool must
call `repeat` during `with_pool`, with no other batch active
on that pool. Giving the handle a name makes this assumption
visible. Its lifetime is still a responsibility of the caller.

Write `batches.ml`.

```ocaml
let bump = function
  | None -> None
  | Some x -> if x < max_int then Some (x + 1) else None

let batch readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i -> bump (Iarray.get readings i))

let repeat pool readings =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i -> bump (Iarray.get readings i))

let correct readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      let item = Iarray.get readings i in
      match bump item with
      | None -> (match item with None -> true | Some x -> x = max_int)
      | Some y -> (match item with None -> false | Some x -> y = x + 1))

let verify_batch pool readings =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      let item = Iarray.get readings i in
      match bump item with
      | None -> (match item with None -> true | Some x -> x = max_int)
      | Some y -> (match item with None -> false | Some x -> y = x + 1))

let require pool readings =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      match Iarray.get readings i with
      | None -> invalid_arg "missing"
      | Some x -> if x < max_int then x + 1 else invalid_arg "limit")
```

In each pair the change is in the call of `Parallel.init`.
Pass the first argument directly as `~pool`. A worker can
read its input, but it cannot capture the pool. The checked
subset also rejects passing the pool through a helper or
returning it from a function. Keep the coordinator in the
client.

### Read the scheduling assumptions

```sh
vox model batches.ml --goal repeat
vox prove batches.ml --out automatic
```

Both kernels check six claims about our functions and
twenty-four about the scheduler. The handle appears in the
conditions on the native call. Its address has no role in the
arithmetic or the answer at an array position. Read the
`parallel.calls` entries of `automatic/result.json`. For
`batch` the input is parameter zero. For `repeat` the pool is
parameter zero and the array is parameter one.

What tells the coordinator that a worker has finished? A
worker taking a task off its queue still has work to do.
The scheduler waits for a report when that work returns,
even if it raises. In the checked model, the number of reports
plus the number still expected equals the number of tasks
sent to other domains. Once the expected count reaches zero,
all have returned. The proof of `pooled_init` uses that fact
to establish the same ordered result for a reused batch.

The proof assumes the specified synchronization behavior,
terminating callbacks, a coordinator obeying the ownership
rule and enough resources. The order in which workers finish
can change independently of the order of results.

### Reuse a proof by name

Try another way to prove the same program. Write the
following four lines of declarations in `batches.antt`,
including the import above them.

```antt
from Code use safe_batch, check_correct

proof_repeat : Code.Goal_repeat
proof_repeat = safe_batch

proof_verify_batch : Code.Goal_verify_batch
proof_verify_batch = check_correct
```

`safe_batch` is the proof Vox generated for the version with
fresh workers. `Code.Goal_repeat` is the precise type Vox
requires for the version that borrows the pool. AnTT can use
one proof for both because they have the same plan for the
data, the same worker and the same schedule guarantee. The
second pair checks each worker's Boolean result in the same
way. Both the fresh and pooled schedules are included in
the module's theorem.

```sh
vox prove batches.ml --out shared
vox verify --module batches.ml shared
```

An instructive edit is to apply `bump` twice in the body of
`repeat` alone. The program still typechecks. The old proof
no longer fits the new goal. Restore the worker before
running the client.

### Run two batches with one owner

Write `main.ml`.

```ocaml
let print xs =
  let show = function None -> "-" | Some n -> string_of_int n in
  print_endline (String.concat ", " (List.map show (Iarray.to_list xs)))

let () =
  let readings = [: Some 40; None; Some max_int; Some (-1) :] in
  Aurox.Parallel.with_pool (fun pool ->
    let first = Batches.repeat pool readings in
    let second = Batches.repeat pool first in
    assert (Iarray.for_all Fun.id (Batches.verify_batch pool first));
    print first;
    print second)
```

```sh
ocamlopt.opt -O3 -I shared shared/aurox.cmx \
  shared/aurox__Parallel.cmx shared/batches.cmx main.ml -o run
./run
```

The first line reads `41, -, -, 0`. The second reads
`42, -, -, 1`. The same coordinator requested both arrays
inside a single `with_pool`. Notice that the client never
sends the pool to a worker.

What if a batch fails? `require` raises for a missing value
or an upper limit. When both occur, the lowest index wins.
The [test](examples/pools/test.t) changes the
order of those errors and follows each pair of failures
with another successful batch on the same pool.

```sh
cd -
make vox-pools JOBS=4
```

### Should I keep the workers?

If you already run several batches in parallel, measure
[the cost of starting again](benchmarks/programs/POOLS.md).
At eight domains on the Mac, returning 262,144 corrected
readings took a median 24.880 ms with fresh workers and
18.205 ms with a pool. Four retained domains worked best
among the parallel choices in the Linux guest.

For this correction I would first try a direct loop. It took
about 16 ms on the Mac. Reuse saves the cost of launching
workers for every batch. It still leaves the work of
collecting the results in order. The direct loop finished
first in every comparison with two, four or eight domains
on both hosts.

## Can one proof cover a whole batch?

A client sends a message. Its partner must be ready to
receive. A client chooses one of two alternatives. Its
partner must offer both. Build the plan for the other end of
a conversation, then build a whole array of those plans in
parallel.

Start in a new directory after [configuring AnTT](GUIDE.md#configure-antt-once).

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-duals.XXXXXXXX")
cd "$work"
```

### Say what you mean by a match

Write `duals.mli`.

```ocaml
type 'a plan =
  | Send of 'a option
  | Receive of 'a option
  | Choose of 'a plan * 'a plan
  | Offer of 'a plan * 'a plan
val peer : 'a plan -> 'a plan [@@vox.law]
val fits : 'a plan -> 'b plan -> bool
val compatible : 'a plan -> bool [@@vox.check]
val partners : Aurox.Parallel.pool -> 'a plan iarray -> 'a plan iarray
val validate : Aurox.Parallel.pool -> 'a plan iarray -> bool iarray [@@vox.check]
```

A leaf describes a single message and an optional label.
A branch says which side chooses what happens next.
There are two different promises here.

* `compatible` checks that a plan and its generated partner
  have opposite directions at every point, with matching
  alternatives. Look at the types in `fits`. Even the types
  of the two labels may differ.
* `peer` must have a law. We will show that taking the peer
  twice recovers the complete original value, including
  every label.

Write `duals.ml`.

```ocaml
type 'a plan =
  | Send of 'a option
  | Receive of 'a option
  | Choose of 'a plan * 'a plan
  | Offer of 'a plan * 'a plan

let rec peer = function
  | Send label -> Receive label
  | Receive label -> Send label
  | Choose (l, r) -> Offer (peer l, peer r)
  | Offer (l, r) -> Choose (peer l, peer r)

let rec fits p q =
  match p with
  | Send _ -> (match q with Receive _ -> true | _ -> false)
  | Receive _ -> (match q with Send _ -> true | _ -> false)
  | Choose (l, r) ->
      (match q with Offer (a, b) -> fits l a && fits r b | _ -> false)
  | Offer (l, r) ->
      (match q with Choose (a, b) -> fits l a && fits r b | _ -> false)

let compatible p = fits p (peer p)

let partners pool plans =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:16 (Iarray.length plans)
    (fun i -> peer (Iarray.get plans i))

let validate pool plans =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:16 (Iarray.length plans)
    (fun i -> compatible (Iarray.get plans i))
```

The first three definitions work on one plan. The last two
call the same operations on different positions of an
immutable array. `partners` produces plans. `validate`
produces Booleans. Both take the [coordinator's pool](GUIDE.md#what-happens-in-the-next-batch).

```sh
vox model duals.ml
vox model duals.ml --goal partners
vox model duals.ml --goal validate
```

Follow the proof of `compatible` in the model. At a leaf
Vox checks the two directions with and without labels. At
each branch it uses the results on the two smaller plans.
The labels remain arbitrary throughout.

Now read `Parallel.maps` in the first worker goal. At each
valid index the answer must equal `peer` applied to the
input at **that same index**. For the second worker the
claim is that every Boolean answer is true. Vox uses the
theorem about `compatible` to prove this for an arbitrary
position. The scheduler proof relates both results to the
corresponding sequential traversals.

### What if the direction is right and the label is gone?

Put the following law in `duals.antt`.

```antt
from Code use plan, Send, Receive, Offer, Choose, peer
from std.Path use ◌≡◌, refl, ap₂

mod _ {A : Type 0} where
  law_peer : (p : plan A) → peer (peer p) ≡ p
  law_peer (Send x) = refl
  law_peer (Receive x) = refl
  law_peer (Choose l r) = ap₂ Choose (law_peer l) (law_peer r)
  law_peer (Offer l r) = ap₂ Offer (law_peer l) (law_peer r)
```

At a message, switching directions twice leaves the label
alone. At a branch, `ap₂` uses the two smaller equalities
to rebuild the original constructor.

```sh
vox prove duals.ml --out checked
vox verify --module duals.ml checked
```

Try changing the first clause of `peer` to
`| Send _ -> Receive None`. The directions still match.
A sender labelled `Some "url"` comes back as a sender
labelled `None`. Run `vox prove duals.ml --out changed` to
see the failure in the companion. Restore the clause.

The law rules out losing that information. It would allow
a reversible renaming of labels. A specification for a
particular wire format would need to state which label
goes with which message. We have checked operations on
plans. No code here opens a connection or sends a packet.

### Take over just the element proof

```sh
vox model duals.ml --goal compatible
```

Append this optional proof to `duals.antt`, starting at
the left margin, outside the previous `mod` block.

```antt
proof_compatible : Code.Goal_compatible
proof_compatible A (Send x) = refl
proof_compatible A (Receive x) = refl
proof_compatible A (Choose l r) =
  Prim.simp ((proof_compatible A l), (proof_compatible A r))
proof_compatible A (Offer l r) =
  Prim.simp ((proof_compatible A l), (proof_compatible A r))
```

The generated goal has the label type as its first
argument. Neither leaf case needs to inspect its label.
In each branch, simplify with the two recursive proofs.

```sh
vox prove duals.ml --out byhand
vox verify --module duals.ml byhand
```

Look in `byhand/Lib.antt`. Vox added `lifted_validate`
after your proof. The kernels check that your proof has
exactly type `Code.Goal_compatible` and that the derived
proof has exactly type `Code.Goal_validate`. You do not have
to repeat the scheduler argument. Either proof directory
can supply the object for the client.

### Run the partners

Write `main.ml`.

```ocaml
open Duals

let label = function None -> "?" | Some s -> s

let rec show = function
  | Send x -> "send " ^ label x
  | Receive x -> "receive " ^ label x
  | Choose (l, r) -> "choose (" ^ show l ^ ", " ^ show r ^ ")"
  | Offer (l, r) -> "offer (" ^ show l ^ ", " ^ show r ^ ")"

let () =
  let ask = Choose (Send (Some "url"), Receive (Some "page")) in
  let plans = [: ask; Receive None :] in
  Aurox.Parallel.with_pool (fun pool ->
    let others = partners pool plans in
    Iarray.iter (fun p -> print_endline (show p)) others;
    assert (Iarray.for_all Fun.id (validate pool plans));
    assert (partners pool others = plans))
```

```sh
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/duals.cmx main.ml -o run
./run
```

The output is

```text
offer (receive url, send page)
send ?
```

The client uses strings. The [test](examples/duals/test.t)
also checks all 53,646 plans through four leaves with
optional Boolean labels, repeated inputs and a depth of
1,500. Run it from the repository root.

```sh
cd -
make vox-duals JOBS=4
```

### Do I need the partner after checking it?

If the caller just needs to know that each plan fits its
partner, let the worker run `compatible`. It can discard
one tree before constructing the next. Both versions
[allocated the same number of bytes](benchmarks/programs/MAPS.md).
At eight domains on the Mac the peak memory fell from
199.3 MiB for the full plans to 67.7 MiB for the checks.

For batches of 1,024 large plans, returning the partners
ran 3.04 times as fast on eight Mac domains as in a direct
loop. Checking compatibility in the workers ran 4.73 times
as fast as its own direct loop. In the Linux guest the
best times came at four domains. Try several capacities
with trees like the ones in your own application.

## How does a worker use another library?

You have [a library for badges](GUIDE.md#two-flags-with-the-same-type).
You need to freeze the badges for many teams at once. The
library already knows how to freeze a list. It already has
a proof that the owners stay in order. Write the new code
in a separate compilation unit.

Work from the checkout with [AnTT configured](GUIDE.md#configure-antt-once).
Use the same three files from the earlier chapter. If you
wrote your own, put them in the library directory instead.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-teams.XXXXXXXX")
mkdir "$work/library"
cp examples/records/badge.ml examples/records/badge.mli \
  examples/records/badge.antt "$work/library/"
cd "$work"
```

### Keep the library's type

Write `roster.mli`.

```ocaml
val freeze :
  Aurox.Parallel.pool -> 'a Badge.badge list iarray -> 'a Badge.badge list iarray
val review :
  Aurox.Parallel.pool -> 'a Badge.badge list iarray -> bool iarray [@@vox.check]
val singles : 'a Badge.badge iarray -> bool iarray [@@vox.check]
```

A team is a list of badges. The outer array holds the teams.
The badge comes from the compiled `Badge` interface. A record
with identical fields declared here would be a different
type. The owner type stays arbitrary throughout.

Now write `roster.ml`.

```ocaml
let freeze pool groups =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:8 (Iarray.length groups)
    (fun i -> Badge.suspend_all (Iarray.get groups i))

let review pool groups =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:8 (Iarray.length groups)
    (fun i -> Badge.closed (Iarray.get groups i))

let singles badges =
  Aurox.Parallel.init ~jobs:8 ~grain:8 (Iarray.length badges)
    (fun i -> Badge.blocked (Iarray.get badges i))
```

`freeze` returns every updated team in its original position.
`review` calls the library's property about the result of
suspending a list. `singles` checks one badge per position.
Only the first two take a pool.

### Follow a proof back to its owner

```sh
vox model roster.ml --using library/badge.ml --goal freeze
vox prove roster.ml --using library/badge.ml --out checked
vox verify --module roster.ml --using library/badge.ml checked
```

The first worker promises `Parallel.maps` with
`Provider.Code.suspend_all`. Look up the body in
`checked/Provider/Code.antt`. The provider and the client
keep separate names. Vox checks the identity of each
import using the signature compiled for this pair.

Open `checked/Provider.antt` and find the handwritten
`proof_closed`. The generated `witness₀closed` uses that
proof. The analogous witness for `blocked` uses a theorem
Vox derived. Follow those witnesses into `checked/Code.antt`
to see how a statement about a team or one badge becomes
a statement about the whole array. The client needs no
new companion.

Try changing `Badge.blocked` to `Badge.admitted`. The
replacement has the same OxCaml type. It asks whether the
original badge is admitted. There is no proof that every
badge is admitted. Vox rejects this use in `singles`.
Restore the original call.

### Link the library and the client

Save this as `main.ml`.

```ocaml
let () =
  let first = Badge.issue "Ari" Badge.Member true false in
  let second = Badge.issue "Sol" Badge.Operator true false in
  let teams = [: [first; second]; []; [second] :] in
  Aurox.Parallel.with_pool (fun pool ->
    let result = Roster.freeze pool teams in
    assert (Iarray.for_all Fun.id (Roster.review pool teams));
    Iarray.iter (fun team ->
      Printf.printf "[%s] %b\n"
        (String.concat ", " (Badge.owners team))
        (List.exists Badge.admitted team)) result)
```

```sh
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/badge.cmx \
  checked/roster.cmx main.ml -o run
./run
```

The result includes the empty team.

```text
[Ari, Sol] false
[] false
[Sol] false
```

The output reports whether anyone on the team remains
admitted. The same person may appear on two teams. The
client controls pool lifetime and assigns the original
badges. The verified code works on the immutable values it
receives. It makes no change to a live account.

```sh
cd -
make vox-teams JOBS=4
```

The [installed check](examples/teams/test.t) alters the
library interface, breaks its proof, checks a stale
object and runs both linked units at four capacities.

### How much of the team should the worker return?

If the caller needs updated badges, use `freeze`. If it
only needs to know whether anyone could still get in, use
`review`. Both functions call the same badge library. In
[the measurement](benchmarks/programs/ROSTER.md) both allocated
the same bytes. The second could let go of the new list
as soon as the worker inspected it.

At eight domains on the Mac the peak memory fell from
279.0 MiB to 71.7 MiB when we only needed that answer.
The best time for `review` came at eight domains on the
Mac and four in the Linux guest. Measure on the machine
that will run the program.

## Can the caller choose a schedule?

A sensor sends four codes. Two mean a bit. The other
two mean missing or unknown. Losing the distinction
between those last two could quietly change a report.
Build a decoder and prove every original code can be
recovered. Then give the person running the program a
choice of parallelism without requiring another proof.

With [AnTT configured](GUIDE.md#configure-antt-once),
start in a blank directory.

```sh
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-settings.XXXXXXXX")
cd "$work"
```

### Make the choices visible

Write `decoder.mli`.

```ocaml
type code = Low | High | Gap | Reserved
type symbol = Bit of bool | Missing | Unknown
val decode : code -> symbol
val encode : symbol -> code
val lossless : code -> bool [@@vox.check]
val decode_batch : jobs:int -> grain:int -> code iarray -> symbol iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int -> code iarray -> bool iarray
  [@@vox.check]
```

The first entry point accepts `jobs`, `grain` and the
array. The second takes a pool first. The type of a setting
is `int`. Callers can pass a negative value or zero. What
happens then is part of the behavior we want to understand.

Write `decoder.ml`.

```ocaml
type code = Low | High | Gap | Reserved
type symbol = Bit of bool | Missing | Unknown

let decode = function
  | Low -> Bit false
  | High -> Bit true
  | Gap -> Missing
  | Reserved -> Unknown

let encode = function
  | Bit false -> Low
  | Bit true -> High
  | Missing -> Gap
  | Unknown -> Reserved

let lossless code = encode (decode code) = code

let decode_batch ~jobs ~grain input =
  Aurox.Parallel.init ~jobs ~grain (Iarray.length input)
    (fun i -> decode (Iarray.get input i))

let audit pool ~jobs ~grain input =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length input)
    (fun i -> lossless (Iarray.get input i))
```

Follow the two labelled parameters from each definition to
`Aurox.Parallel.init`. The callback sees its index and reads
its own input cell. It never looks at the settings. A worker
must give the same answer when we change the grain.

### One check for every choice

```sh
vox model decoder.ml --goal decode_batch
vox model decoder.ml --goal audit
vox prove decoder.ml --out checked
vox verify --module decoder.ml checked
```

Open `checked/Code/Parallel.antt` and find `AllSettings`.
The first cases describe a rejected call. The scheduler
checks the job count first. Only after a positive job count
does it check the grain. An empty array also passes through
these checks. The native call raises `Invalid_argument` if
either setting is nonpositive.

The last case uses two arbitrary natural numbers. Their
successors cover all positive choices. At each such pair
the theorem for the actual plan guarantees a result at
each position and agreement with sequential execution.
The number of available domains and the number of chunks
can both limit how many workers participate.

A proof of `decode_batch` establishes the exact decoding at
each position. The proof of `audit` establishes that every
answer is true, using the four cases of `lossless`.
Neither entry point needs a handwritten proof.

### Keep the executable and change the settings

Write `main.ml`.

```ocaml
open Decoder

let show = function
  | Bit b -> if b then "1" else "0"
  | Missing -> "-"
  | Unknown -> "?"

let () =
  let jobs, grain =
    match Sys.argv with
    | [|_; j; g|] -> int_of_string j, int_of_string g
    | _ -> 8, 2 in
  let input = [: High; Gap; Low; Reserved :] in
  let output = decode_batch ~jobs ~grain input in
  Aurox.Parallel.with_pool (fun pool ->
    assert (Iarray.for_all Fun.id (audit pool ~jobs ~grain input)));
  print_endline (String.concat " " (List.map show (Iarray.to_list output)))
```

```sh
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/decoder.cmx main.ml -o run
./run 4 2
./run 1 64
```

Both runs print `1 - 0 ?`. Run `./run 0 0` to see
`invalid parallelism` and `./run 1 0` to see
`invalid parallel range`. The checks on sign are in the
ordinary scheduler. The proof adds no check to the binary.

Try replacing the first call's labels with
`~jobs:grain ~grain:jobs`. OxCaml accepts two integers.
Vox rejects the changed connection. For each setting,
you may pass a positive constant or the corresponding
labelled parameter directly. Restore the original call.

```sh
cd -
make vox-settings JOBS=4
```

### What value of grain should I use?

A worker claims up to `grain` consecutive positions at a time.
For 262,144 codes, a grain of one takes 262,144 successful
claims when the workers share the work. A grain of 256 takes
1,024. The proof covers both choices.

[Try the same decoder at both settings](benchmarks/programs/SETTINGS.md).
On four domains the larger grain made this batch about three
times as fast on both systems. The decoder does so little
work that a direct loop still beat both parallel versions.
For a more expensive operation, try [the communication plans](GUIDE.md#can-one-proof-cover-a-whole-batch).
Measure with your own inputs before choosing a schedule.

## Which readings should we keep?

A station reports a signed level. Negative levels mean
the instrument needs to be reset. The display must show
zero for these readings. Every other reading must reach
the display intact. We also want to know which station
reported it.

### Say the smallest useful thing

Create a blank directory. Start with `gauge.ml`.

```sh
mkdir readings
cd readings
```

```ocaml
type reading = { station : int; level : int }
let clamp x = if x.level < 0 then { x with level = 0 } else x
let clean x = (clamp x).level >= 0
```

`clean` claims that every displayed level is nonnegative.
Put that request in `gauge.mli`. Ask for a separate law
about `clamp` itself.

```ocaml
type reading = { station : int; level : int }
val clamp : reading -> reading [@@vox.law]
val clean : reading -> bool [@@vox.check]
```

```sh
vox model gauge.ml --goal clean
vox model gauge.ml
```

Read the generated proof of `clean`. It has nine clauses.
Each integer can be negative, zero or strictly positive.
A pattern like `negsuc n` means −(n + 1), for *any* natural
number `n`. All nine pairs of signs cover infinitely many
records. As a result they also cover every pair of integers
that fits in a native record. Try `--cases 8`.

The data equations can copy, compare and select these
numbers. Adding one would introduce a new obligation.
Vox keeps [checked arithmetic](GUIDE.md#how-far-does-a-window-reach)
in its own group. It can [use fields from a record](GUIDE.md#where-must-an-increment-stop)
in that arithmetic. To [return a changed record](GUIDE.md#what-should-a-reservation-change),
combine a functional update with a checked increment.

### Find the hole in the specification

A display stuck on zero passes `clean`. So does a display
that always shows the right value at the wrong station.
The following law specifies the entire corrected record.
Save it as `gauge.antt`.

```antt
from std.Int use ℤ, pos, negsuc
from std.Nat use zero, suc
from std.Path use ◌≡◌, refl
from Code use Make_reading, clamp

abbrev floorLevel : ℤ → ℤ
floorLevel (negsuc _) = pos zero
floorLevel (pos n) = pos n

law_clamp : (s n : ℤ) →
  clamp (Make_reading s n) ≡ Make_reading s (floorLevel n)
law_clamp s (negsuc n) = refl
law_clamp s (pos zero) = refl
law_clamp s (pos (suc n)) = refl
```

`floorLevel` is the author's independent description of
the level to show. The proof inspects only the level.
The station `s` stays arbitrary in all three lines.
`refl` works because the program and the description
compute the same record in each case.

```sh
vox prove gauge.ml --out gauge-proof
vox verify --module gauge.ml gauge-proof
```

Change `else x` in `clamp` to `else { x with level = 0 }`.
Run `vox prove gauge.ml` again. The failing claim lives in
`gauge.antt`. Now try `else { station = 0; level = 0 }`.
The same proof catches that mistake too. Restore the file
and reverse the comparison to `x.level > 0`. This time
`vox diagnose gauge.ml --run` can show a failing input
for `clean`, such as station zero reporting −1.

### Keep every position

Restore `gauge.ml`. Write `survey.ml` and `survey.mli`.

```ocaml
let batch pool ~jobs ~grain xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> Gauge.clamp (Iarray.get xs i))
let audit pool ~jobs ~grain xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> Gauge.clean (Iarray.get xs i))
```

```ocaml
val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  Gauge.reading iarray -> Gauge.reading iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  Gauge.reading iarray -> bool iarray [@@vox.check]
```

One entry point returns the corrected reports. The other
checks the property at every position. In both cases the
[jobs and grain](GUIDE.md#can-the-caller-choose-a-schedule)
come from the caller. Write `main.ml`.

```ocaml
open Gauge

let () =
  let input = [: {station = 9; level = -4}; {station = 7; level = 25} :] in
  Aurox.Parallel.with_pool (fun pool ->
    let rows = Survey.batch pool ~jobs:4 ~grain:1 input in
    Iarray.iter (fun r -> Printf.printf "%d %d\n" r.station r.level) rows)
```

```sh
dir=$(vox build survey.ml --using gauge.ml -j 4) &&
vox verify --module survey.ml --using gauge.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/gauge.cmx" \
  "$dir/survey.cmx" main.ml -o show &&
./show
```

Expect the same station identifiers, in order.

```text
9 0
7 25
```

The [test](examples/sensors/test.t) also
compares the native results with `max 0 level` at `min_int`
and `max_int`. Run it from the repository root.

```sh
cd ..
make vox-sensors JOBS=4
```

### Do I pay for every record I write?

A reading has an identifier and a level. If you need both
fields later, return the corrected record. If you need just
the sign check, you can still write it using `clamp`.

[Compare both versions](benchmarks/programs/SENSORS.md).
With 131,072 negative levels the version that returned
readings allocated 3 MiB more. The direct check allocated
just enough for the array of answers and a few extra words.
The compiler could avoid allocating the intermediate records
even though we used the same correction in both functions.

## Where must an increment stop?

Imagine a set of counters and a range of values that
need advancing. A counter qualifies if the switch is on
and its value lies between two endpoints. Include the
lower endpoint and exclude the upper one.

Two settings say how to distribute the work. A separate
record says which counters qualify. Only the record
affects the result.

```sh
mkdir counters
cd counters
```

### Read an endpoint before adding one

Write `band.ml`.

```ocaml
type band = { start : int; stop : int; active : bool }

let allowed r n = r.active && r.start <= n && n < r.stop
let advanced r n y = if allowed r n then y = n + 1 else y = n
let next r n = if allowed r n then n + 1 else n
let exact r n = advanced r n (next r n)

let batch pool ~jobs ~grain r xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> next r (Iarray.get xs i))

let audit pool ~jobs ~grain r xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> exact r (Iarray.get xs i))
```

The comparison `n < r.stop` does two jobs. It enforces
the upper boundary. It also leaves enough room for the
addition. The endpoint is itself a machine integer, so
a value below that endpoint cannot equal `max_int`.

Here is `band.mli`.

```ocaml
type band = { start : int; stop : int; active : bool }

val allowed : band -> int -> bool
val advanced : band -> int -> int -> bool
val next : band -> int -> int [@@vox.ensures advanced] [@@vox.law]
val exact : band -> int -> bool [@@vox.check]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  band -> int iarray -> int iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  band -> int iarray -> bool iarray [@@vox.check]
```

```sh
vox model band.ml --goal next
```

Look for `band` and two pairs of inequalities. The first
pair gives bounds for `start`. The second gives bounds for
`stop`. The field `active` is a Boolean. It needs no range
assumption. Vox can prove the exact postcondition on `next`,
even when `start` is larger than `stop`. In that case no
counter qualifies.

### Write one independent line of proof

`next` and `advanced` both consult `allowed`. If we forget
the switch in `allowed`, those two functions will still agree.
The extra law in `band.antt` goes straight to what the caller
observes when the switch is off.

```antt
from std.Bool use false
from std.Int use ℤ
from std.Path use ◌≡◌, refl
from Code use Make_band

law_next : (lo hi start stop n : ℤ) →
  Code.next lo hi (Make_band start stop false) n (λ y. y ≡ n)
law_next lo hi start stop n = refl
```

`Make_band` uses declaration order. We leave the two endpoints
and the current counter arbitrary. Only the last field of the
record is fixed. The continuation `λ y. y ≡ n` says that the
returned integer must equal the input. With `false` in that
field, evaluation returns the input directly. Reflexivity
finishes the proof.

```sh
vox check band.ml
```

Read the two claims next to `next`. Now remove `r.active &&`
from `allowed`. Check the file again. The law should fail.
Restore the switch and try replacing `n < r.stop` by
`n <= r.stop`. Run `vox diagnose band.ml --run`. Even the
postcondition can overflow when both numbers equal `max_int`.
The [test](examples/bands/test.t) makes this
error in a worker and reproduces it with a one-cell array.

### Share the range

Restore `band.ml`. Write `main.ml`.

```ocaml
open Band

let () =
  let r = { start = 8; stop = 11; active = true } in
  let values = [: 7; 8; 9; 10; 11 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let result = batch pool ~jobs:4 ~grain:2 r values in
    print_endline (String.concat " " (List.map string_of_int (Iarray.to_list result))))
```

```sh
dir=$(vox build band.ml -j 4) &&
vox verify --module band.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/band.cmx" main.ml -o step &&
./step
```

Expect `7 9 10 11 11`. Two positions now contain 11.
One counter advanced into it. The last counter was there
already. Each worker read the same band. The caller can
pass a different band on the next call to the pool.

```sh
cd ..
make vox-bands JOBS=4
```

### Should I return the counter or a check?

Keep the counters if another part of the program can use
them. Both integers and Booleans fit in a word. For 262,144
answers the array holds 2 MiB of values either way.

[Compare the two jobs](benchmarks/programs/BANDS.md).
Allocation matched down to the byte at each worker capacity.
The same band applies to the entire array. Try changing its
endpoints or turning it off. The proof of `next` still
applies, even to an empty interval.

## What should a reservation change?

You want to reserve a slot. If the account is paused or
has already reached its limit, leave it alone. Otherwise
increase the number of used slots by one. In every case
the caller keeps the original record.

From the repository root, with the compiler and AnTT ready,
create a directory.

```sh
mkdir slots
cd slots
```

### The old and new quota

Write `quota.ml`.

```ocaml
type quota = { used : int; limit : int; paused : bool }

let empty limit = { used = 0; limit; paused = false }
let open_slot q = not q.paused && q.used < q.limit

let correct q result =
  result.limit = q.limit && result.paused = q.paused &&
  if open_slot q then result.used = q.used + 1
  else result.used = q.used

let reserve q =
  if open_slot q then { q with used = q.used + 1 } else q

let first limit = reserve (empty limit)
let valid limit =
  let q = empty limit in
  correct q (first limit)

let batch pool ~jobs ~grain limits =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length limits)
    (fun i -> first (Iarray.get limits i))

let audit pool ~jobs ~grain limits =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length limits)
    (fun i -> valid (Iarray.get limits i))
```

`{ q with used = q.used + 1 }` produces a new record.
It takes the limit and the pause flag from `q`. The guard
licenses the increment even at the largest possible limit.
For a new account, a negative limit has the same effect as
zero on the number of reservations. We keep the original
limit in either case.

Write `quota.mli`.

```ocaml
type quota = { used : int; limit : int; paused : bool }

val empty : int -> quota
val open_slot : quota -> bool
val correct : quota -> quota -> bool
val reserve : quota -> quota [@@vox.ensures correct] [@@vox.law]
val first : int -> quota
val valid : int -> bool [@@vox.check]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> quota iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> bool iarray [@@vox.check]
```

```sh
vox model quota.ml --goal reserve
```

Read the last line of the goal. The continuation passed to
`reserve` requires both `fits₀quota` and `correct`. The first
predicate gives machine bounds for each integer field. The
second compares the input with the result. In particular,
a quota with room must actually gain one reservation. The
body of `correct` must also be safe to run. Vox checks that
separately.

### What if everyone forgot the pause switch?

Two pieces of code rely on `open_slot`. If we remove the
pause test there, the implementation still meets its
contract. For a promise this important, write an independent
statement in `quota.antt`.

```antt
from std.Bool use true
from std.Int use ℤ
from std.Path use ◌≡◌, refl
from Code use Make_quota

law_reserve : (lo hi used limit : ℤ) →
  Code.reserve lo hi (Make_quota used limit true)
    (λ q. q ≡ Make_quota used limit true)
law_reserve lo hi used limit = refl
```

The caller supplies an arbitrary used count and limit.
The last field is fixed to `true`. This makes the first
test in `open_slot` false. The operation returns exactly
its argument, including both integer fields. The proof
reduces to reflexivity.

```sh
vox check quota.ml
```

Look for the contract and the line of the law beside
`reserve`. Remove `not q.paused &&` from `open_slot` and
check again. This time the proof in the companion fails.
Restore the pause test, then replace the update in `reserve`
with `q`. Run `vox diagnose quota.ml --run`. The first
reservation for a limit of one now returns a used count
of zero. The compiled predicate rejects that result.

### Publish one quota per limit

Restore the update and write `main.ml`.

```ocaml
open Quota

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let limits = [: -1; 0; 1; 3 :] in
    let result = batch pool ~jobs:4 ~grain:1 limits in
    Iarray.iter (fun q -> Printf.printf "%d/%d\n" q.used q.limit) result)
```

```sh
dir=$(vox build quota.ml -j 4) &&
vox verify --module quota.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/quota.cmx" main.ml -o open_slots &&
./open_slots
```

Each row gives the used count followed by the limit.

```text
0/-1
0/0
1/1
1/3
```

The first two accounts are full before we start. The third
has just filled its last slot. The fourth still has two left.
For a batch of checks instead, use `audit`. It applies
`valid` at each position and returns an array of Booleans.

```sh
cd ..
make vox-quotas JOBS=4
```

The [installed exercise](examples/quotas/test.t) also
tries to admit an extra reservation at `max_int`. In the
native result the used count wraps to `min_int`. The limit
and pause flag are preserved.

### How many records get allocated?

We construct a record for the empty account, then use
`{ q with used = q.used + 1 }` for a successful reservation.
Do we pay twice?

[Measure the first reservation](benchmarks/programs/QUOTAS.md).
The direct loop allocated room for one record per account
plus the answer array. Returning Boolean checks instead
saved 8 MiB for 262,144 accounts. We could still write the
reservation once and use it in both workers.

## Do two reads agree?

Each bin in a warehouse has a count, a floor and a lock.
A worker may pick one item only when it can leave at least
the floor in place and the bin is unlocked. You need to
know what happens to a particular bin. You also want to
keep the entire original inventory.

From the repository root, create a working directory.

```sh
mkdir warehouse
cd warehouse
```

### Start with one bin

Write `bins.ml`.

```ocaml
type bin = { count : int; floor : int; locked : bool }

let available b = not b.locked && b.floor < b.count

let picked b result =
  b.floor = result.floor && b.locked = result.locked &&
  if available b then result.count = b.count - 1
  else result.count = b.count

let pick b =
  if available b then { b with count = b.count - 1 } else b

let agrees bins i j =
  if 0 <= i && i < Iarray.length bins && 0 <= j && j < Iarray.length bins then
    let x = Iarray.get bins i in
    let y = Iarray.get bins j in
    i <> j || (x.count = y.count && x.floor = y.floor && x.locked = y.locked)
  else true

let batch pool ~jobs ~grain bins =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length bins)
    (fun i -> pick (Iarray.get bins i))

let audit pool ~jobs ~grain bins =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length bins)
    (fun i -> picked (Iarray.get bins i) (pick (Iarray.get bins i)))
```

The function `pick` works on a single bin. The condition
`b.floor < b.count` justifies subtracting one. Even if
the floor were `min_int`, the count must be at least
`min_int + 1` on that branch. This example permits negative
counts and floors. A warehouse with stricter rules would
need to state those rules too.

Write `bins.mli`.

```ocaml
type bin = { count : int; floor : int; locked : bool }

val available : bin -> bool
val picked : bin -> bin -> bool
val pick : bin -> bin [@@vox.ensures picked] [@@vox.law]
val agrees : bin iarray -> int -> int -> bool [@@vox.check]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  bin iarray -> bin iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  bin iarray -> bool iarray [@@vox.check]
```

```sh
vox model bins.ml --goal batch
```

The input is one immutable array. Vox supplies the callback
with a proof that its index is valid. Look for `fits₀bin`
in the statement. An input assumption gives bounds for the
integers of **every** bin at a valid position. The result
predicate asks for those bounds on each bin returned.

### Read before learning that the positions are equal

In `agrees`, the two reads come before the comparison of
`i` and `j`. The two variables can have different names
and even be computed in different ways. When execution
reaches the tests on the fields, it has established that
they refer to the same index in the same array.

Vox proves the two records equal at that point. Applying
the `count` projection to both sides gives equality of
the counts. Applying `locked` gives equality of the flags.
Knowing this last equality also lets Vox rule out a path
on which the two flags disagree.

The worker in `audit` uses the same reasoning. Its first
read supplies the original bin to `picked`. Its second read
supplies the argument of `pick`. Link those observations
and the postcondition can compare the result with the
right original.

### State an independent promise

The rule for locked bins should hold even if the definition
of `available` changes. Write `bins.antt`.

```antt
from std.Bool use true
from std.Int use ℤ
from std.Path use ◌≡◌, refl
from Code use Make_bin

law_pick : (lo hi count floor : ℤ) →
  Code.pick lo hi (Make_bin count floor true)
    (λ q. q ≡ Make_bin count floor true)
law_pick lo hi count floor = refl
```

```sh
vox check bins.ml
```

Read the contract and the law beside `pick`. The arithmetic
and the named property are automatic. You supplied the
additional statement and its proof for the locked case.

Remove `i <> j ||` from `agrees` and try the following.

```sh
vox diagnose bins.ml --run
```

The check now demands that even distinct positions agree.
Two bins suffice to show why that is false. Restore the
condition. Remove `not b.locked &&` from `available` and
check again. The independent law now fails. Restore the
guard before continuing.

### Keep the input and publish the result

Write `main.ml`.

```ocaml
open Bins

let () =
  let bins = [:
    { count = 3; floor = 1; locked = false };
    { count = 3; floor = 1; locked = true };
    { count = 1; floor = 1; locked = false }
  :] in
  Aurox.Parallel.with_pool (fun pool ->
    let after = batch pool ~jobs:4 ~grain:1 bins in
    Iarray.iteri (fun i b ->
      Printf.printf "%d -> %d\n" (Iarray.get bins i).count b.count) after)
```

```sh
dir=$(vox build bins.ml -j 4) &&
vox verify --module bins.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/bins.cmx" main.ml -o inventory &&
./inventory
```

The two columns are the old and new counts.

```text
3 -> 2
3 -> 3
1 -> 1
```

The first bin supplied an item. The second was locked. The
last was already at the floor. You can still read all three
originals from the input array.

```sh
cd ..
make vox-inventory JOBS=4
```

The [installed check](examples/inventory/test.t) tests
the signed endpoints, including the effect of changing
`<` to `<=` in a worker. It also checks the field bounds
on records of [several different shapes](examples/inventory/tests/widths.ml).

### Does a new snapshot copy every bin?

The answer has a new slot for each position. If the bin
is locked or at or below its floor, `pick` can put the old
record in the new slot. Both snapshots can use it safely.

[Count the changed bins](benchmarks/programs/BINS.md).
Only 98,300 of the 262,144 bins were eligible. Keeping the
updated records cost 3,145,600 bytes over an array of
checks. That works out to 32 bytes per eligible bin.

## Which channel did we read?

A display sends pixels as consecutive triples of red, green
and blue. The wire format numbers the pixels from zero with
a 16-bit unsigned index. The values on the wire can be bytes,
but the code that finds a channel can work on any element
type. Keep the input immutable so the workers can share it.

From the repository root, make a directory for the exercise.

```sh
mkdir channels
cd channels
```

### Use different calculations for the code and the claim

Write `rgb.ml`.

```ocaml
let within pixel = 0 <= pixel && pixel < 65_536

let blue_at pixel offset =
  match offset with
  | None -> not (within pixel)
  | Some i -> within pixel && i = pixel + pixel + pixel + 2

let blue pixel =
  if within pixel then Some (3 * pixel + 2) else None

let channel bytes pixel =
  match blue pixel with
  | None -> None
  | Some i ->
      if 0 <= i && i < Iarray.length bytes then Some (Iarray.get bytes i)
      else None

let exact pixel = blue_at pixel (blue pixel)

let gather pool ~jobs ~grain bytes pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> channel bytes (Iarray.get pixels i))

let audit pool ~jobs ~grain pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> exact (Iarray.get pixels i))
```

Pixel zero starts at position zero. Pixel one starts at
position three. Blue is the last component, so pixel
`p` has its blue component at `3 * p + 2`. An index outside
the wire format gives no offset. A valid index can still
identify an incomplete pixel. The extra check in `channel`
protects the read from a truncated row.

Write `rgb.mli`.

```ocaml
val within : int -> bool
val blue_at : int -> int option -> bool
val blue : int -> int option [@@vox.ensures blue_at]
val channel : 'a iarray -> int -> 'a option
val exact : int -> bool [@@vox.check]

val gather :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  'a iarray -> int iarray -> 'a option iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> bool iarray [@@vox.check]
```

```sh
vox check rgb.ml
vox model rgb.ml --goal blue
```

The report lists a generated claim for each function.
This example needs no companion proof. You wrote the
postcondition `blue_at` in OxCaml, using three additions
to specify the offset. Vox has to prove that the product
yields that offset. Returning a valid position alone
would leave all three channels possible.

### Where did the multiplication go?

```sh
vox model rgb.ml
```

Find the definition of `blue`. In the generated arithmetic
model, three times a value is its double plus one more copy.
Vox binds the original operand once and checks the bounds
of each step. It can also read `pixel * 3`. For larger
factors it works through the binary digits. To multiply by
five, double twice and add one copy. To multiply by minus
five, begin by negating the value. Each intermediate
coefficient has magnitude at most five.

Look for `Product.Exact`. Alongside the bounds, Vox supplies
a proof that the last value equals the original product in
AnTT's mathematical integers. As a test we told the translator
to stop at the first doubling for a factor of three. The
result would have fit, but AnTT rejected the proof. Doubling
alone cannot establish the promised equality.

The compiler receives the original multiplication. In this chapter one
side of the product is an integer literal. Vox checks a product of two
values that vary too, as in [the position of a pixel](GUIDE.md#can-a-record-hold-an-array).

### See a safe but wrong channel

Replace `3 * pixel + 2` by `3 * pixel + 1` in `blue`. Run
`vox diagnose rgb.ml --run`. The arithmetic is safe and
the new offset points to green. The compiled postcondition
rejects it. Restore the blue offset.

For a second experiment write one line in `discard.ml`.

```ocaml
let f x = 0 * (x + 1)
```

```sh
vox diagnose discard.ml --run
```

At `max_int` the observed result is zero. The addition
that produced the other operand already overflowed.
Vox reports the addition even though the caller cannot
recover its result from the product.

### Read the channels in request order

Write `main.ml`.

```ocaml
let () =
  let bytes = [: 15; 40; 80; 63; 71; 104; 82; 93 :] in
  let pixels = [: 1; 0; 2; -1; 0 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let values = Rgb.gather pool ~jobs:4 ~grain:1 bytes pixels in
    let show = function Some n -> string_of_int n | None -> "-" in
    print_endline (String.concat " " (List.map show (Iarray.to_list values))))
```

```sh
dir=$(vox build rgb.ml -j 4) &&
vox verify --module rgb.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/rgb.cmx" main.ml -o channels &&
./channels
```

Expect `104 80 - - 80`. We asked for the second pixel first.
The third has only red and green. The negative request has
no valid offset. We still receive the answer for the final
repeated request.

`audit` proves the offset property at each requested position.
`gather` has a safety proof for its reads. The returned
values for the sample come from running the compiled code.
The [installed exercise](examples/pixels/test.t) includes
a separate native comparison over rows of different lengths.

```sh
cd ..
make vox-pixels JOBS=4
```

### What if the last pixel is incomplete?

Try a row with room for 65,536 pixels minus one byte.
`blue 65535` gives `Some 196607`. The row has length
196,607, so there is no byte at that position.
`channel bytes 65535` gives `None`.

[Run both queries](benchmarks/programs/PIXELS.md).
Each successful read in the batch returns a `Some` value.
The 131,070 present answers account for almost 2 MiB of
allocation beyond the array of answers.

## Which functions have proofs?

You inherit a directory with several dozen OxCaml modules.
Where should you start reading? Ask Vox for a list of functions
with direct claims. Look at the claims themselves before
deciding which parts of the system to rely on.

### Assemble the workbook

From the repository root, with [AnTT configured](GUIDE.md#configure-antt-once),
make one project out of the working library modules from this
book. Choose a new directory. The script refuses to overwrite
an existing one.

```sh
sh examples/workbook/assemble.sh workbook
cd workbook
vox check . --summary -j 4
```

The script copies the sources and writes `vox.project.json`.
It leaves out the introductory decision project, the deliberate
mistakes and the individual `main.ml` files. A new `main.ml`
will use several libraries together. You can copy the directory
to another machine with the same tools. Every target name and
every `using` path in the manifest is local.

The first check builds the modules and runs both kernels.
Keep the last lines of the report in view.

```text
161 of 201 target functions have a direct claim.
Generated claims 138, hand proofs 10, author's laws 24.
Counts exclude scheduler claims and provider copies.
Omit --summary for the claims, assumptions and proof locations.
```

A function can have more than one claim. A safety claim
about an array read can coexist with a law about the
returned data. A function used by a proof can also have no
claim of its own. Neither count tells us whether the
specification is complete.

The report counts a library under its own name when it is a
target. A library with arithmetic or contracts is always a
target, even if the project file leaves it out. A copy of a
pure data library that justifies an import contributes
nothing to these totals. Use the detailed report for those
dependencies.

### Find the argument before changing the code

```sh
vox check .
vox check fan.ml --using wire.ml
vox check fan.ml --using wire.ml --summary --json
```

The full report identifies `law_level` in `wire.antt`. Both
the fan and the lamp need to know what applying the wiring
convention twice will do. Read the statement of that law.
Decide whether it specifies the voltage corresponding to true.

Add a comment at the end of `wire.antt`. Start it with `--`.
Run `vox check . --summary` again. Only `wire.ml`, `fan.ml`
and `lamp.ml` should say `built`. The proof text is one of
the inputs that identifies their evidence. Delete the comment,
restore the original file exactly and check again. Every target
can reuse its original evidence.

To see where the short report stops, replace `refl` in the
true branch by `?`. Run the check. A short report still
requires all the proofs. Restore the branch before continuing.

### Put two chapters together

Read the new `main.ml`.

```ocaml
open Gauge

let () =
  let input =
    [: { station = 3; level = -4 }
     ; { station = 1; level = 29 }
     ; { station = 8; level = 30 } :]
  in
  let rows = Aurox.Parallel.with_pool (fun pool ->
    Survey.batch pool ~jobs:4 ~grain:1 input)
  in
  let hot = Sensor.hot (Iarray.map (fun r -> r.level) rows) 30 in
  Iarray.iteri (fun i r ->
    let high = Iarray.get hot i in
    let fan = Wire.level (Fan.drive Fan.Auto high) in
    let lamp = Wire.level (Lamp.drive high false) in
    Printf.printf "%d level %d fan %b lamp %b\n" r.station r.level fan lamp)
    rows
```

`Survey.batch` applies `Gauge.clamp` to each reading.
The first station has a negative level. It becomes zero.
The other levels are 29 and 30. The controller turns on
a fan and a lamp at the threshold of 30.

```sh
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o run &&
./run
```

```text
3 level 0 fan false lamp false
1 level 29 fan false lamp false
8 level 30 fan true lamp true
```

Vox checked the operations listed in the report. We chose
the threshold, connected the results and formatted the
output in ordinary native code. The manifest leaves
`main.ml` outside the proof. The [test](examples/workbook/test.t)
runs that caller at four different capacities and compares
the output. A proof of the whole controller would require
a statement relating its original input to its final actions.

```sh
cd ..
make vox-workbook JOBS=4
```

### How much can I reuse after an edit?

Change a comment in `wire.antt` and run the summary again.
Look for `built` next to `wire.ml`, `fan.ml` and `lamp.ml`.
The other 41 targets should say `reused`. Restore the
original text and check once more. Vox can now reuse all
44 targets.

[Watch the three checks](benchmarks/programs/WORKBOOK.md).
On the original workbook driver, a fresh check took just
over two minutes on each machine. The edit took less than
20 seconds at the median. The test also leaves a hole in
the proof to make sure the shorter report still fails.

### What gets shared across modules?

A cold project has to build a reader for OxCaml's typed
annotations. Give Vox eight jobs with `vox check . --summary -j 8`.
It prepares that reader once and uses fresh compilation
directories for the modules. The first module that needs
the parallel library prepares a private copy. Each caller
gets its own copy of the checked interfaces and object files.

One command can share this preparation. Proofs still belong
to individual modules. Change an implementation and Vox must
check its claims again. Change a proof and the shared work
cannot hide a hole. A second command reuses only completed
results after auditing their inputs and evidence. No running
proof service or editor session is required.

When every proof is present, Vox needs no compiler reader.
One worker goes through the saved records. Giving Vox a
larger job budget still lets it check several new proofs
at a time when you change the project.

### How do I know it checked every module?

[Count the proof runs](benchmarks/programs/PREPARATION.md).
On a new workbook Vox used to build 44 readers. The new
driver builds one. The number of times Vox asked both AnTT
kernels for a proof check stayed at 44. Each target still
has its own stored evidence.

With eight jobs the time for a fresh check fell by 17% on
the Mac and 13% in the Linux guest at the paired median.
If you just want to audit saved evidence, use
`vox verify --project .`. That command uses the recorded
tool identities and never needs to build the reader.

### Why measure the first build separately?

A fresh proof has to identify the compiler and the files
it relies on. Several proof workers can do this at once.
Checking a saved proof offline uses the recorded compiler
identity. These two commands exercise different parts of
the verifier.

[One early change](benchmarks/programs/INPUTS.md) lowered
peak memory in every repeated offline trial on both systems.
But fresh builds on Linux took longer. A project that builds
on a clean machine for every change would have paid for it.

We changed how the compiler files get divided among
workers. Each worker uses one buffer for its group of files.
[Compare the revised checks](benchmarks/programs/TOOLCHAIN.md).
The fresh build won all eight pairs across the two hosts.
Offline verification still used less peak memory in all
24 comparisons on the fixed proof stores.

## Which address wins?

Two people write a shipping label. Both fill in a return
address. The left one has priority. The right one should
serve only when the first person left the field blank.
Would the program still do that if someone switched two
patterns on a line of OxCaml?

### Different positions for one name

Use [the AnTT setup](GUIDE.md#configure-antt-once). Make a
new directory and call the first file `parcel.ml`.

```ocaml
type 'a parcel = East of 'a * bool | West of bool * 'a | Empty

let address default = function
  | East (x, _) | West (_, x) -> x
  | Empty -> default

let stamp = function
  | (East (_, true) | West (true, _)) as ready -> ready
  | East (x, false) -> East (x, true)
  | West (false, x) -> West (true, x)
  | Empty -> Empty

let stamped = function
  | East (_, true) | West (true, _) | Empty -> true
  | _ -> false

let ready p = stamped (stamp p) [@@vox.check]

let pick default p =
  let open_box = Some p in
  match open_box with
  | Some (East (x, flag) | West (flag, x)) ->
      if flag then x else default
  | Some Empty | None -> default

let rec batch = function
  | [] -> []
  | p :: rest -> stamp p :: batch rest

let rec complete = function
  | [] -> true
  | p :: rest -> stamped p && complete rest

let sent ps = complete (batch ps) [@@vox.check]

let priority = function
  | Some x, _ | _, Some x -> Some x
  | None, None -> None
```

Look at the two sides of the first arrow in `address`.
The east office puts the address first and the stamp second.
The west office reverses them. We write the name `x` where
the address goes in either case. Both occurrences bind the
same variable for this branch.

In `stamp` the name after `as` binds the **whole** parcel.
When the stamp is already there we can return that parcel.
Even though we wrote an underscore for the address, the
value bound to `ready` still contains it. The name is
local to this branch. Later we use `ready` for a property
of the operation.

Now read `priority` at the end. With two present addresses
both patterns in the first case match. The left one wins.
The word `x` stands for whichever address that match found.

### What does a stamp guarantee?

Write `parcel.mli`.

```ocaml
type 'a parcel = East of 'a * bool | West of bool * 'a | Empty

val address : 'a -> 'a parcel -> 'a [@@vox.law]
val stamp : 'a parcel -> 'a parcel
val stamped : 'a parcel -> bool
val ready : 'a parcel -> bool [@@vox.check]
val pick : 'a -> 'a parcel -> 'a [@@vox.law]
val batch : 'a parcel list -> 'a parcel list
val complete : 'a parcel list -> bool
val sent : 'a parcel list -> bool [@@vox.check]
val priority : 'a option * 'a option -> 'a option [@@vox.law]
```

Vox can generate two proofs. After `stamp` the output
counts as stamped. After `batch` every output counts as
stamped. How many cases do we need?

```sh
vox model parcel.ml --goal ready --split
```

Read the five holes. There are two offices with two stamp
states each, and one empty parcel. Whatever the address
type, the proof can leave that field alone. For a list
there are six cases. One for the empty list, and five for
the first parcel with an induction hypothesis for the rest.

Here is a change both properties allow. Throw away a letter
from the west office and return `Empty`. It passes the
stamp test. Our customer probably had something else in mind.

### Keep the address as well

Write `parcel.antt`.

```antt
from Code use parcel, East, West, Empty, stamp, address, pick, priority
from std.Option use some
from std.Bool use true, false
from std.Path use ◌≡◌, refl

mod _ {A : Type 0} where
  law_address : (d : A) (p : parcel A) →
    address d (stamp p) ≡ address d p
  law_address d (East x false) = refl
  law_address d (East x true) = refl
  law_address d (West false x) = refl
  law_address d (West true x) = refl
  law_address d Empty = refl

  law_pick : (d : A) (p : parcel A) →
    pick d (stamp p) ≡ address d p
  law_pick d (East x false) = refl
  law_pick d (East x true) = refl
  law_pick d (West false x) = refl
  law_pick d (West true x) = refl
  law_pick d Empty = refl

  law_priority : (x y : A) →
    priority (some x, some y) ≡ some x
  law_priority x y = refl
```

The first law keeps the address through stamping. The
second promises that `pick`, which can read only a stamped
letter, retrieves the original address after stamping.
Both agree on what happens with no letter. The last
law checks which address wins when we have two.

```sh
vox check parcel.ml
vox prove parcel.ml --cases 11 --out checked
vox verify --module parcel.ml checked
```

Both kernels check five claims. The budget covers five
automatic cases plus six more for the induction. The
three authored laws have their own proofs.

Write `main.ml`.

```ocaml
let () =
  let open Parcel in
  let letters = [East ("Ada", false); West (true, "Grace"); Empty] in
  let sealed = batch letters in
  assert (complete sealed);
  let names = List.map (pick "return") sealed in
  print_endline (String.concat ", " names);
  match priority (Some "Ada", Some "Grace") with
  | Some name -> Printf.printf "Deliver first to %s\n" name
  | None -> assert false
```

```sh
ocamlopt.opt -O3 -I checked checked/parcel.cmx main.ml -o send
./send
```

```text
Ada, Grace, return
Deliver first to Ada
```

Try changing `Some x, _ | _, Some x` to
`_, Some x | Some x, _`. Check the file again. Only
one law used that order. Can you predict which one?

The [installed exercise](examples/parcel/) also removes
a stamp, loses an address and compares 66,430 batches
with a second implementation. Vox currently accepts a
single group of choices within a pattern. Express
independent choices with separate matches.

### Does the alias save memory?

For a parcel with a stamp, `as ready` gives us a name for
the existing value. The function can return it directly.
The list still needs new cells.

[Try 1,024 lists of 256 parcels](benchmarks/programs/STAMPING.md).
Reusing the stamped values saved 6 MiB per batch. On eight
Mac domains this job ran 5.10× as fast as its direct loop.
Eight domains were slower than one in a busy Linux guest.
The proof tells us which address we get, and the measurements
tell us what that answer costs.

## When does the guard run?

There is one person on duty. Someone has left a stack of
job tickets. Some have been released for work. Some are
still on hold. A few slots in the stack are vacant. We
want the first ticket we can take.

Here is a rule that affects which programs we can write.
Only an existing ticket has a release status. We have to
show that a ticket exists before we ask for its status.
What happens if a vacant slot gives the right answer by
accident?

### A guard on a ticket

With [AnTT configured](GUIDE.md#configure-antt-once), save
this module as `shift.ml` in a new directory.

```ocaml
type 'a job = Desk of 'a * bool | Field of bool * 'a | Vacant

let present = function
  | Vacant -> false
  | _ -> true

let released = function
  | Desk (_, ok) | Field (ok, _) when ok -> true
  | _ -> false
[@@vox.requires present]

let ticket = function
  | Desk (x, _) | Field (_, x) -> Some x
  | Vacant -> None

let select = function
  | Vacant -> None
  | job when released job -> ticket job
  | _ -> None

let should_run = function
  | Desk (_, ok) | Field (ok, _) -> ok
  | Vacant -> false

let eligible job =
  match select job with
  | Some _ -> should_run job
  | None -> not (should_run job)
[@@vox.check]

let rec scan = function
  | [] -> None
  | job :: rest ->
      match select job with
      | Some _ as found -> found
      | None -> scan rest

let rec collect = function
  | [] -> []
  | job :: rest ->
      match select job with
      | Some x -> x :: collect rest
      | None -> collect rest

let first = function
  | [] -> None
  | x :: _ -> Some x

let all jobs = first (collect jobs)
```

`released` has a precondition. It can only be called when
`present` is true. Look at the first three lines of
`select`.

1. A vacant slot returns `None`. The rest of the match
   never runs.
2. For any other job, `when` runs the test `released job`.
   A passing job gives us its ticket.
3. If the test fails, execution continues with the next
   arm. Here that gives us `None`.

The first and third arms have the same answer. Delete
the first arm of `select` and run the check.

```sh
vox check shift.ml
vox model shift.ml --goal select
```

We still get `None` for a vacancy. But the function now
asks about the status of a ticket that does not exist.
AnTT rejects the call on `Vacant`. Vox names the caller,
the precondition and the location of the call in the
guard. Restore the missing arm.

### Two different duties

Save the public interface as `shift.mli`.

```ocaml
type 'a job = Desk of 'a * bool | Field of bool * 'a | Vacant

val present : 'a job -> bool
val released : 'a job -> bool [@@vox.requires present]
val ticket : 'a job -> 'a option
val select : 'a job -> 'a option [@@vox.law]
val should_run : 'a job -> bool
val eligible : 'a job -> bool [@@vox.check]
val scan : 'a job list -> 'a option [@@vox.law]
val collect : 'a job list -> 'a list
val first : 'a list -> 'a option
val all : 'a job list -> 'a option
```

Ask for the model.

```sh
vox model shift.ml
```

Vox writes `calls_select` for the call in the guard and
`check_eligible` for the Boolean property. Each proof has
five cases. A desk or field ticket can be released or held.
The fifth case is the vacancy. The name on a ticket stays
arbitrary. Nothing in the proof depends on how names are
represented.

Getting a ticket when we should is a start. What if
we get the wrong ticket? And what if our scan always
finds the last available job?

### Prove which ticket came first

Write `shift.antt`.

```antt
from Code use job, Desk, Field, Vacant, select, scan, all
from std.Bool use true, false
from std.Option use Option, some, none
from std.List use List, [], ◌∷◌
from std.Path use ◌≡◌, refl

mod _ {A : Type 0} where
  abbrev expected : job A → Option A
  expected Vacant = none
  expected (Desk _ false) = none
  expected (Desk x true) = some x
  expected (Field false _) = none
  expected (Field true x) = some x

  law_select : (j : job A) → select j ≡ expected j
  law_select Vacant = refl
  law_select (Desk x false) = refl
  law_select (Desk x true) = refl
  law_select (Field false x) = refl
  law_select (Field true x) = refl

  law_scan : (jobs : List (job A)) →
    scan jobs ≡ all jobs
  law_scan [] = refl
  law_scan (Vacant ∷ rest) = law_scan rest
  law_scan ((Desk x false) ∷ rest) = law_scan rest
  law_scan ((Desk x true) ∷ rest) = refl
  law_scan ((Field false x) ∷ rest) = law_scan rest
  law_scan ((Field true x) ∷ rest) = refl
```

The little table `expected` describes each shape of job
independently of the guard. In the first law we check all
five rows. In the second law we use induction on the stack.

Take the case `Field true x`. Both programs pick `x` at
once. One can stop there. The other constructs a list
whose first element is `x`. We can see that both answers
are `some x` without knowing what is in the rest of the
stack. This explains the `refl` on the last line.

Now read the line above it. A held job contributes no
ticket. Both sides still have to find the next one. Use
the same theorem on the remaining, shorter stack.

### Try the scan

Save `main.ml`.

```ocaml
open Shift

let jobs = [Vacant; Field (false, "Jo"); Desk ("Ari", true); Field (true, "Bo")]

let () =
  assert (List.for_all eligible jobs);
  let first = scan jobs in
  assert (first = all jobs);
  Printf.printf "Next up is %s\n" (Option.get first)
```

```sh
vox prove shift.ml --out checked
vox verify --module shift.ml checked
ocamlopt -I checked checked/shift.cmx main.ml -o next
./next
```

The first ticket belongs to Ari. To see what the proof
buys us, change the body of the `Some _ as found` arm in
`scan` to the following expression.

```ocaml
(match scan rest with None -> found | Some _ as later -> later)
```

Now the scan prefers a later ticket. It would pick Bo.
The precondition and eligibility checks still pass. Run
`vox check shift.ml` again. The induction proof fails.

### A false guard skips the whole arm

If two alternatives in one arm could both match, OxCaml
uses the bindings from the **first** match. A false guard
moves on to the next arm. It never goes back to the other
alternative in the same arm. This can surprise a reader
when the same name is bound in two positions. OxCaml warns
about that ambiguity. The [test](examples/shift/test.t)
checks the behavior at all four Boolean pairs. Write
separate arms if you intend to test both candidates.

### Why can the slower algorithm scale better?

On the Mac, eight domains cut the time to collect all
matches from 2.748 to 0.519 ms. A search that stops at
the first match went from 0.553 to 0.145 ms.

The full scan gave each worker more to do. It gained
5.22× against its own direct loop. Stopping early gained
3.82× and still gave us the answer sooner. The proof
lets us make that choice without changing which ticket
the caller sees.

[Try the two searches](benchmarks/programs/GUARDS.md)
on queues with early, late and missing matches.

## Can the test itself overflow?

Return to [the counter](GUIDE.md#a-counter-that-stays-at-41).
The display gets its number from a meter now. Sometimes the
meter is disconnected. What should one button press do with
a missing number?

Here is [one interface](examples/meter/dial.mli). We want
`tick` to display zero if the reading is missing, keep the
largest integer unchanged and advance every other reading
by one. We also want a stricter batch operation that reports
the first missing or full dial.

```ocaml
val exact : int option -> int -> bool
val tick : int option -> int [@@vox.ensures exact]

val inside : int iarray -> int -> bool
val cell : int iarray -> int -> int [@@vox.requires inside]
val read : int iarray -> int -> int option -> int

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int option iarray -> int iarray

val strict :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int option iarray -> int iarray

val sample :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> int -> int option iarray -> int iarray
```

### When is the addition safe?

Read [the implementation](examples/meter/dial.ml) from
`exact` to `tick`. The first function says what answer to
expect. The second has to produce that answer. At the limit,
the first `Some` pattern matches but its guard fails. The next
arm gets the same number. An absent reading skips both arms.

```ocaml
let exact reading answer =
  match reading with
  | None -> answer = 0
  | Some n -> if n = max_int then answer = n else answer = n + 1

let tick = function
  | Some n when n < max_int -> n + 1
  | Some n -> n
  | None -> 0

let inside (table : int iarray) i = 0 <= i && i < Iarray.length table
let cell (table : int iarray) i = Iarray.get table i

let read table fallback = function
  | Some i when inside table i -> cell table i
  | _ -> fallback

let batch pool ~jobs ~grain readings =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length readings)
    (fun i -> tick (Iarray.get readings i))

let strict pool ~jobs ~grain readings =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length readings)
    (fun i ->
      match Iarray.get readings i with
      | Some n when n < max_int -> n + 1
      | None -> invalid_arg "missing"
      | _ -> invalid_arg "full")

let sample pool ~jobs ~grain table fallback keys =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length keys)
    (fun i ->
      match Iarray.get keys i with
      | Some j when inside table j -> cell table j
      | _ -> fallback)
```

The last function looks up a series of optional indices.
The worker calls `cell` only after it has obtained an index
and proved `inside`. The wildcard covers a missing index and
one that points outside the table. That matters for an empty
table. We can return the fallback without ever reading a cell.

### Two ways to break one guard

From the repository root, copy the exercise into a new
directory. Keep the originals for the last step.

```sh
mkdir button
cp examples/meter/dial.ml examples/meter/dial.mli examples/meter/main.ml button/
cd button
vox check dial.ml
```

Change **only the first arm of `tick`** to this.

```ocaml
  | Some n when n <= max_int -> n + 1
```

```sh
vox diagnose dial.ml --run
```

With `Some max_int` the increment wraps to `min_int`.
Now try this version of the same arm.

```ocaml
  | Some n when n + 1 > n -> n + 1
```

Run the diagnosis again. This time the native answer is
**`max_int`**, just as `exact` requires. The comparison tried
to add one before it could select a branch. The wrapped value
made the guard false. We got the expected answer by accident.
Vox reports the actual addition that failed. Only use
`--run` on code you trust.

### Which error reaches the caller?

Restore the file and build the [caller](examples/meter/main.ml).

```ocaml
let () =
  Aurox.Parallel.with_pool (fun pool ->
    let readings = Iarray.of_list [None; Some 41; Some max_int] in
    let counts = Dial.batch pool ~jobs:4 ~grain:1 readings in
    Printf.printf "%d %d %b\n" (Iarray.get counts 0) (Iarray.get counts 1)
      (Iarray.get counts 2 = max_int);
    let keys = Iarray.of_list [Some 1; None; Some 3] in
    let values = Dial.sample pool ~jobs:4 ~grain:1 counts (-1) keys in
    Iarray.iter (Printf.printf "%d\n") values;
    match Dial.strict pool ~jobs:4 ~grain:1 readings with
    | _ -> failwith "expected a missing reading"
    | exception Invalid_argument message -> print_endline message)
```

```sh
cp ../examples/meter/dial.ml .
vox prove dial.ml --out checked
vox verify --module dial.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx checked/aurox__Parallel.cmx checked/dial.cmx main.ml -o button
./button
```

The first line reads `0 42 true`. The lookups return `42`,
`-1` and `-1`. The strict call reports `missing`. The missing
reading comes before the full one, regardless of which worker
finishes first. Try exchanging them. The [test](examples/meter/test.t)
runs it both ways and uses the same pool again.

The postcondition describes the scalar counter. The other
workers have safety and scheduling proofs. A safe choice of
the wrong table cell would require a stronger property to
catch it. See [the value law](GUIDE.md#which-reading-did-we-get).

### Does every batch need several workers?

[Try updating 262,144 readings](benchmarks/programs/METER.md).
The Mac took 6.983 ms in a direct loop and 11.597 ms with
eight domains. The wrappers used in that version and the
extra array cost about 6 MiB per batch. Reading a second array also
took longer with several workers.

For a cheap operation you can set `~jobs:1` to run inline.
You keep the same guarantee about which result or error
reaches the caller.

## What did each worker return?

In our [first counter](GUIDE.md#getting-started-from-a-blank-directory),
the button could pass the initial check without moving. Put a
row of counters on the same panel. Even with the right button
we can get a new bug. Imagine all the buttons reading counter
zero.

Start with an empty directory. Save this as `panel.ml`.

```ocaml
let correct (before : int iarray) i answer =
  0 <= i && i < Iarray.length before &&
  let n = Iarray.get before i in
  if n = max_int then answer = n else answer = n + 1

let advance n = if n < max_int then n + 1 else n

let press counts =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length counts)
    (fun i -> advance (Iarray.get counts i))

let again pool ~jobs ~grain counts =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length counts)
    (fun i -> advance (Iarray.get counts i))
```

Both operations allocate a fresh array. The caller of `again`
can keep workers alive across calls. Try asking for a proof
before writing a signature.

```sh
vox check panel.ml
```

The reads are in bounds and every executed addition fits.
Now make a small mistake in `press`. Replace its callback with

```ocaml
(fun _ -> advance (Iarray.get counts 0))
```

Run the check again. It passes. A live callback tells us that
the array has at least one element. Reading counter zero is
always safe when the callback runs. An empty panel runs no
callbacks.

### Name the rule once

Add `panel.mli`.

```ocaml
val correct : int iarray -> int -> int -> bool
val advance : int -> int

val press : int iarray -> int iarray
  [@@vox.ensures_each correct]

val again :
  Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> int iarray
  [@@vox.ensures_each correct]
```

Read `[@@vox.ensures_each correct]` from left to right. For
a call on `counts`, and for each position `i` in the output,
Vox must prove `correct counts i answer` on the returned
element. The index is the position the scheduler asked the
worker to fill. Even if the worker ignores it, the predicate
still receives it.

The pool, domain count and grain are scheduling choices.
They have no part in `correct`. The predicate checks the
bound on `i` before reading and the upper limit on `n`
before calculating a successor. It is an ordinary function
which you can call in a test.

```sh
vox check panel.ml
vox diagnose --module panel.ml --run
```

Both should fail. We observed a panel containing zero and
`max_int`. Counter one should stay full. Looking at zero
produces one, so the predicate returns false at position one.
The second command actually executes the compiled code.
Use it only on code you trust.

### Turn the button back on

Restore the index in the worker. Check the same signature.
Then try the client below in `main.ml`.

```ocaml
let () =
  let counts = Iarray.of_list [41; max_int; min_int] in
  let display values =
    Printf.printf "%d %b %b\n" (Iarray.get values 0)
      (Iarray.get values 1 = max_int)
      (Iarray.get values 2 = min_int + 1) in
  display (Panel.press counts);
  Aurox.Parallel.with_pool (fun pool ->
    display (Panel.again pool ~jobs:4 ~grain:1 counts))
```

```sh
vox check panel.ml
dir=$(vox build panel.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/panel.cmx" main.ml -o panel &&
./panel
```

Expect `42 true true` from each call. In the report you
should see `press ensures_each correct` and
`again ensures_each correct`. The proof covers every live
position and the original input. Neither function calls the
predicate at run time.

The promises cover the workers whenever the scheduler runs the
batch. A callback raising `Invalid_argument` where an answer was
required breaks the proof. Rejection of a nonpositive job count
or grain is still part of the scheduler's contract. The caller
also owns the pool for the duration of the batch. Try the
[tests](examples/panel/test.t) to see separate
checks for a wrong cell, a stationary button and an exception.

### What does it cost to keep the workers?

[Try one batch of 262,144 counters](benchmarks/programs/PANEL.md).
On eight Mac domains the median time fell from 10.473 to
8.032 ms when we kept the pool. That includes the calling
domain and seven other domains. A direct loop took about
2.83 ms. Updating a counter is cheap compared with gathering
all the answers.

The predicate `correct` appears in both proofs. You can
read [the native client](benchmarks/programs/panels.ml)
to see its independent check of every answer.

## Which row contains this pixel?

[Rattle's parallel chunks example](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/examples/chunks)
asks for the row number of every pixel in a flat image. For
width three and eight pixels we want

```diagram
position   0 1 2 | 3 4 5 | 6 7
row        0 0 0 | 1 1 1 | 2 2
```

Nothing pads the last row. We want the same property for every
positive width. We also want to use that row number as an index
into a table without checking the index twice.

### Who is responsible for the width?

In an empty directory, write `rows.mli`.

```ocaml
val positive : int -> int iarray -> bool
val numbered : int -> int iarray -> int -> int -> bool

val number_rows : int -> int iarray -> int iarray
  [@@vox.requires positive]
  [@@vox.ensures_each numbered]

val matches : int -> int iarray -> int -> int -> bool

val paint :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int iarray -> int iarray
  [@@vox.requires positive]
  [@@vox.ensures_each matches]
```

For each public operation the first attribute says what callers
must establish. It takes the width and the array. A predicate
can ignore an argument it doesn't need. The second attribute
describes what the worker has to return at each position. No
one needs to open a scheduler proof to write either rule.

Now write `rows.ml`.

```ocaml
let positive width (_ : int iarray) = width > 0

let numbered width (image : int iarray) i row =
  0 < width && 0 <= i && i < Iarray.length image &&
  0 <= row && row <= i && row = i / width

let number_rows width (image : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length image)
    (fun i -> i / width)

let matches width (colors : int iarray) i pixel =
  0 < width && 0 <= i && i < Iarray.length colors &&
  pixel = Iarray.get colors (i / width)

let paint pool ~jobs ~grain width (colors : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length colors)
    (fun i -> Iarray.get colors (i / width))
```

```sh
vox check rows.ml
```

`numbered` promises two facts. The row is the quotient of
the position by the width. It also lies between zero and the
position. With a positive divisor, integer division moves
toward zero. The position cannot be negative. The scheduler
supplies a position below the array length. These facts let the
second worker use the row directly as an index.

`paint` uses an input array the length of the image. The
first few entries hold one color per row. Entries after the
last row's color never contribute. We require this deliberately
simple representation so that we can change width without
supplying a second length condition.

The `requires` attribute supplies a premise, with **no run-time
test**. Code outside the proof must check a width it receives
from a user. Vox needs a positive divisor. Its dividend can be negative. For example, dividing
−7 by three gives −2.

### Check a boundary instead of a picture

First replace `width > 0` in `positive` with `width >= 0`.
The public interface now accepts a width for which even the
first pixel has no row.

```sh
vox check rows.ml
vox diagnose --module rows.ml --run
```

The first command finds a one-element image at width zero.
The second reports `Division_by_zero` at position zero.
Restore the original precondition.

### Would an assertion catch the wrong row?

Go back to the first worker in `rows.ml`. Replace the
definition of `number_rows` with this one.

```ocaml
let number_rows width (image : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length image)
    (fun i ->
       let row = (i + 1) / width in
       assert (0 <= row);
       row)
```

In `rows.mli`, temporarily remove just the line
`[@@vox.ensures_each numbered]`. Keep the positive width
requirement. Run `vox check rows.ml`. It passes. Even the
wrong row is nonnegative.

Restore the missing line in the interface and check again.
The same worker now fails. Run
`vox diagnose --module rows.ml --run` on this example to see
what it returned. At width one, a two-pixel image has rows
zero and one. For pixel one, the worker returns two.

Change `(i + 1) / width` to `i / width` and check once more.
Now the [local assertion](GUIDE.md#can-vox-check-my-assertions)
and the promise to the caller both hold. Leave both in place
when you build the program below.

Save the client as `main.ml`.

```ocaml
let show a =
  print_endline (String.concat " " (List.map string_of_int (Iarray.to_list a)))

let () =
  let image = [: 13; 41; 97; 2; 3; 5; 7; 11 :] in
  show (Rows.number_rows 3 image);
  Aurox.Parallel.with_pool (fun pool ->
    show (Rows.paint pool ~jobs:4 ~grain:1 3 image))
```

```sh
vox check rows.ml
dir=$(vox build rows.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/rows.cmx" main.ml -o image &&
./image
```

```text
0 0 0 1 1 1 2 2
13 13 13 41 41 41 97 97
```

### What did we carry over from Rattle?

The pixel-value rule is the same. The observation is different.
Rattle's `number_rows` changes a mutable slice in place.
It reasons about handing out disjoint slices and joining the
work. Vox takes an immutable array, leaves it intact and publishes
a new one. Its workers use OxCaml integers and the Aurox scheduler.
It does not establish exclusive access to mutable slices.

A separate [native test](examples/rows/tests/native.ml)
counts columns without division. It advances to the next row
only when the column reaches the width. Comparing that answer
to every entry gives a useful independent test of the rule
we chose. The two proofs and the native test fit in an ordinary
OxCaml project. No handwritten AnTT is needed.

### How many domains should I use?

[Try an image of 262,144 pixels](benchmarks/programs/ROWS.md).
At width 641 that leaves 616 pixels on the last row.
Numbering the rows took 4.807 ms directly on our Mac and
9.969 ms on eight domains, including the caller. The work
at each pixel is just one division. A parallel batch also
has to collect the answers and any errors.

For this image we would run a direct loop. For a more
expensive operation, measure again. The result rule still
uses the position of the pixel, whichever domain gets it.

### When should I keep the direct loop?

Keep it until you have timed the work your callers do.
Take a batch of 262,144 pixels. On the Mac, reusing
a pool of four domains brought paint down to 4.127 ms
against 4.433 ms for the direct version. Eight domains
saved another two microseconds in these medians. That
gap is too small to guide a decision.

On Linux the direct version won at 4.259 ms. It needed
only the output. The parallel version also kept a
private array until all the workers finished and it
was safe to publish a copy.

[Compare the runtimes](benchmarks/programs/SLOTS.md)
to see how much the change saved, including when
several callbacks raised exceptions.

## Can Vox check my assertions?

A display accepts brightness levels from zero to 100. A sensor
can send any integer. Clamp each input before displaying it.
A dark theme uses the complement, so 20 becomes 80.

If you already write assertions, you already know how to ask
Vox for a proof. In an empty directory, write `levels.ml`.
Use the [compiler and prover setup](GUIDE.md#configure-antt-once)
from the first example.

```ocaml
let clip n =
  let x = if n < 0 then 0 else if n > 100 then 100 else n in
  assert (0 <= x && x <= 100);
  x

let normalize pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i -> clip (Iarray.get a i))

let invert pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i ->
      let light = clip (Iarray.get a i) in
      let dark = 100 - light in
      assert (0 <= dark && dark <= 100);
      dark)
```

```sh
vox check levels.ml
```

The implementation has two assertions. The first
applies to every machine integer. The second applies at every
position reached in the worker. Vox also checks subtraction and
the two reads. The scheduler gives the worker a valid index.
An empty array has no such index and starts no callback.

You wrote just an implementation. Vox wrote the AnTT definitions
and proof terms and ran both kernels. There is no signature or
handwritten proof to maintain here. Keep the assertions when
you compile. They still have their usual OCaml meaning.

### Make the dark theme too bright

Change `100 - light` to `101 - light` and leave both assertions
alone. The subtraction is safe. The second assertion now fails
on a black pixel. Run the first command to see a candidate
input. If you trust the file, use the second command to run it.

```sh
vox check levels.ml
vox diagnose --module levels.ml --run
```

Expect `V110` and an `Assert_failure` in the worker. Compare
that with changing the first test to `assert (n + 1 > n)`.
At `max_int`, addition wraps while computing the condition.
The first problem is the addition. Restore the original code.

An assertion does not give Vox permission to assume a fact.
For instance, writing `assert (i < Iarray.length a)` before
an arbitrary read gives you a second obligation. If you write
`assert false` in an impossible branch, Vox must show the
branch cannot run.

### A range leaves room for a wrong answer

Save this client in `main.ml`.

```ocaml
let show a =
  print_endline (String.concat " " (List.map string_of_int (Iarray.to_list a)))

let () =
  let input = [: min_int; -2; 0; 20; 99; 100; 101; max_int :] in
  Aurox.Parallel.with_pool (fun pool ->
    show (Levels.normalize pool ~jobs:4 ~grain:1 input);
    show (Levels.invert pool ~jobs:4 ~grain:1 input))
```

```sh
vox check levels.ml
dir=$(vox build levels.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/levels.cmx" main.ml -o levels_demo &&
./levels_demo
```

```text
0 0 0 20 99 100 100 100
100 100 100 80 1 0 0 0
```

Try `let dark = light in`. Check and rebuild with the same
commands. Both assertions still hold, yet the two lines now
match. Our specification asked for an answer in range. To
check the complement itself, add `assert (dark = 100 - light);`
after the range check. With the identity still in place, Vox
finds a counterexample at position zero. Restore the subtraction
and check again. For a promise that callers can see,
use [a result predicate at each position](GUIDE.md#what-did-each-worker-return).

### Do the checks stay in the program?

Yes. We pass the source with its assertions to the compiler.
AnTT checks what Vox proved about those assertions. Your
program still has the ordinary OCaml checks when you run it.

[Try a batch of brightness levels](benchmarks/programs/ASSERTIONS.md).
The worker that also computes and checks the complement
allocated exactly as much as the one that only clamps.
A direct loop finished sooner on both machines. We kept
the assertions enabled for all the measurements.

## Where is the previous reading?

A sensor records levels from −100 to 100. It occasionally sends
an integer outside this range. The display shows the size of
each change. Compute that change twice, once relative to the
previous reading and once relative to the next.

First try a smaller problem in a new directory. Save this as
`mistake.ml`.

```ocaml
let magnitude n = Int.abs n
```

```sh
vox check mistake.ml
vox diagnose --module mistake.ml --run
```

On the 64-bit hosts here the least OCaml integer is
−4,611,686,018,427,387,904. Its magnitude is one more than the
largest representable integer. The native call returns the
same negative input. You can leave off `--run` to inspect the
model without running the function.

### Why does the order matter?

We could write `min 100 (abs n)`. Before the minimum can pick
an argument, OCaml must evaluate both. Taking the magnitude
of the least integer still overflows. Even `min 0 (Int.succ n)`
can overflow at `max_int`.

Instead, define what a valid reading is before computing a
difference. Clip each input separately. Then the subtraction
lies between −200 and 200. Its magnitude fits and cannot be
negative. Save this as `signal.ml`.

```ocaml
let clip n = Int.max (-100) (min 100 n)

let change x y =
  let delta = abs (clip x - clip y) in
  assert (0 <= delta && delta <= 200);
  delta

let before pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i ->
      let left = max 0 (Int.pred i) in
      change (Iarray.get a left) (Iarray.get a i))

let after pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i ->
      let right = Int.min (succ i) (pred (Iarray.length a)) in
      change (Iarray.get a i) (Iarray.get a right))
```

```sh
vox check signal.ml
```

The local assertion states the range of the change. Vox also
checks the arithmetic that produces the change and the indices
of both reads. `min` and `max` here compare integers. If you
define your own function with the same name, Vox follows that
definition.

### What happens at the ends?

At position zero, the preceding reading is the first reading
itself. The change is zero. At the last position, the same
rule applies in the other direction. With one reading both
answers must be zero. An empty signal has no live position, so
no worker reads the input.

Remove `max 0` from the expression for `left` and try
`vox check signal.ml`. One reading is enough to reach −1.
Restore the original and change the upper bound for `right`
to `Iarray.length a`. A one-element input now reaches index
one. Fix that bound before continuing.

Save the following client as `main.ml`.

```ocaml
let show a =
  print_endline (String.concat " " (List.map string_of_int (Iarray.to_list a)))

let () =
  let input = [: min_int; -101; -60; 80; 101; 100; -100; max_int :] in
  Aurox.Parallel.with_pool (fun pool ->
    show (Signal.before pool ~jobs:4 ~grain:1 input);
    show (Signal.after pool ~jobs:4 ~grain:1 input))
```

```sh
vox check signal.ml
dir=$(vox build signal.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/signal.cmx" main.ml -o signal_demo &&
./signal_demo
```

```text
0 0 40 140 20 0 200 200
0 40 140 20 0 200 200 0
```

The two rows line up after shifting by one position. We check
that observation on examples with a [separate walk over pairs](examples/signal/tests/native.ml).
Our assertion proves the range. Computing the wrong neighbor
can preserve that range, just as the
[original lookup](GUIDE.md#did-i-read-the-right-item) could be
safe and return the wrong item.

### Does each call need another proof?

The worker ends with a call to `change`. Vox has already
proved that the answer fits in a machine integer. Once it
has checked the arguments, it can use that theorem here.
A caller promising something stronger would still have to
prove the extra property.

[Compare the two proofs](benchmarks/programs/NEIGHBORS.md).
The generated file shrank from 843,075 to 209,430 bytes.
Checking from scratch took about 13% less time on both
hosts. The native code stayed the same.

## Can a default fail when the value is present?

A configuration file gives a timeout of seven seconds. The
fallback is the first value in a table of site defaults.
What happens when the site has supplied an empty table?

Start in a fresh directory. Put this in `load.ml`.

```ocaml
let load defaults =
  Option.value (Some 7) ~default:(Iarray.get defaults 0)
```

```sh
vox check load.ml
vox diagnose --module load.ml --run
```

The first command finds the empty table. The second compiles
and runs this example, so use it only with code you trust.
The call raises `Invalid_argument`. How could it even reach
the table?

`Option.value` is a function. Before the function can select
a value, its caller must compute both arguments. Giving the
second argument a label makes it easier to read. It does
nothing to postpone that read.

The same problem can be invisible in the answer. Replace
`load.ml` with this version and run both commands again.

```ocaml
let load n = Option.value ~default:(n + 1) (Some 7)
```

Vox chooses `max_int`. The addition wraps to `min_int`. The
function still returns seven. A test that checks only the
answer misses an overflow.

### Ask for the fallback only when you need it

When the table matters only for a missing setting, make the
read in the `None` branch. Replace `load.ml` again.

```ocaml
let load (override : int option) defaults =
  match override with
  | Some n -> n
  | None ->
      if Iarray.length defaults = 0 then 7
      else Iarray.get defaults 0
```

Run `vox check load.ml`. This works with every override
and every table, including the empty one. Try removing
the length test. The example that exposes the missing
check now has to use `None`.

### Give a client two ways to obtain a value

A library can ask the caller to supply a value before
using `Option.get`. In a second directory put this
interface in `config.mli`.

```ocaml
val present : int option -> bool
val extract : int option -> int [@@vox.requires present]

val chosen : int -> int option -> int -> bool
val read : int -> int option -> int [@@vox.ensures chosen]
val choose : int -> int option -> int [@@vox.ensures chosen]

val expected : int -> int option iarray -> int -> int -> bool

val fill :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int option iarray -> int iarray
  [@@vox.ensures_each expected]

val select :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int option iarray -> int iarray
  [@@vox.ensures_each expected]
```

The function `extract` has a precondition. Its caller
must show that the option is present. The functions `read`
and `choose` have no such requirement. Both must return
the original number when it exists and the supplied
fallback otherwise.

Here is `config.ml`.

```ocaml
let present (x : int option) = Option.is_some x
let extract (x : int option) = Option.get x

let chosen (fallback : int) original answer =
  match original with
  | None -> answer = fallback
  | Some n -> answer = n

let read fallback x =
  if Option.is_none x then fallback else extract x

let choose (fallback : int) x = Option.value x ~default:fallback

let expected fallback (values : int option iarray) i answer =
  0 <= i && i < Iarray.length values &&
  chosen fallback (Iarray.get values i) answer

let fill pool ~jobs ~grain (fallback : int) (values : int option iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length values)
    (fun i -> Option.value ~default:fallback (Iarray.get values i))

let select pool ~jobs ~grain (fallback : int) (values : int option iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length values)
    (fun i ->
       match Iarray.get values i with
       | Some n -> n
       | None -> fallback)
```

In `read`, the `else` branch has already ruled out `None` for
this very argument. In `choose`, the fallback is an integer
the caller has already computed. Reading it cannot fail.
The last two functions apply the same result rule at
each position of an immutable array.

```sh
vox check config.ml
vox model config.ml --goal fill
```

Try two changes, restoring the original in between.

1. In `read`, change `Option.is_none` to `Option.is_some`.
   Now `extract` is called exactly when its condition is false.
2. In `fill`, replace `~default:fallback` with `~default:0`.
   The worker still returns an integer and all its reads
   are in bounds. What if the caller chose a different fallback?

Use `vox diagnose --module config.ml --run` after each edit.
The first call breaks a promise to another function. The
second breaks a promise to its own caller.

### Use both workers

Restore `config.ml`. Save this client in `main.ml`.

```ocaml
let () =
  let values = [: None; Some 42; Some 0; None :] in
  Aurox.Parallel.with_pool (fun pool ->
    let show f =
      let output = f pool ~jobs:4 ~grain:1 10 values in
      print_endline (String.concat " " (List.map string_of_int (Iarray.to_list output)))
    in
    show Config.fill;
    show Config.select)
```

```sh
dir=$(vox build config.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/config.cmx" main.ml -o config_demo &&
./config_demo
```

```text
10 42 0 10
10 42 0 10
```

A present zero stays zero. Only the missing settings turn
into tens. [The installed exercise](examples/defaults/)
checks both workers with the same inputs and the same
rule, including the smallest and largest integers.
This chapter uses four library calls on `int option`. Vox knows
[more of them](GUIDE.md#which-functions-can-i-give-to-a-function), on
other options too. Both kernels check the generated proofs.
The program you just ran needs neither kernel.

### Which version should I use?

If the fallback can fail, use a match to keep it in
the missing case. When the fallback is already a value,
choose the clearer expression. In the [configuration
test](benchmarks/programs/DEFAULTS.md), `Option.value`
takes 3.079 ms directly and 7.854 ms at eight jobs
on the Mac. The match takes 3.045 and 7.900 ms. Both
allocate the same number of bytes at each setting.

## Can I check the loop I already have?

A dashboard shows the last three readings. It keeps one
position for each reading, even if it has scrolled out of
view. Older positions go dark. A negative reading also
shows up as zero.

| Position | 0 | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- | --- |
| Reading | −6 | 11 | 35 | −9 | 8 |
| After removing negatives | 0 | 11 | 35 | 0 | 8 |
| Only the last three | 0 | 0 | 35 | 0 | 8 |

How do we know that 35 should still be visible? Count
from that position to the end, including the reading
itself. There are three entries. That's our test for
being in the window.

### Start with an ordinary immutable array

Save the following in `window.ml` in a new directory.

```ocaml
let keep_count n (_ : int iarray) = n >= 0

let clean x = max 0 x

let nonnegative xs i value =
  i >= 0 && i < Iarray.length xs &&
  let input = Iarray.get xs i in
  value = (if input < 0 then 0 else input)

let clamp xs = Iarray.map clean xs
[@@vox.ensures_each nonnegative]

let kept n xs i value =
  0 <= i && i < Iarray.length xs &&
  if Iarray.length xs - i > n then value = 0
  else nonnegative xs i value

let recent n xs =
  Iarray.mapi (fun i x ->
    if i < Iarray.length xs - n then 0 else clean x) xs
[@@vox.requires keep_count]
[@@vox.ensures_each kept]

let positions n xs =
  Iarray.init (Iarray.length xs) (fun i ->
    if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
[@@vox.requires keep_count]
[@@vox.ensures_each kept]
```

`clamp` uses the same operation on every reading.
`recent` gets a position and its value from `Iarray.mapi`.
`positions` gets only the position from `Iarray.init`, so it
must look up the value. Both functions compute the first
position to keep by subtracting `n` from the length.

Read `kept` as a promise to the display. When more than
`n` readings remain, including this one, the answer at this
position must be zero. Otherwise `nonnegative` specifies
the answer. This version counts how far the entry is from
the end. It lets us check the subtraction in each loop
against a different way of deciding which readings to keep.

```sh
vox check window.ml
vox model window.ml --goal recent
```

There are seven claims. Vox writes the AnTT for all of
them. It checks the length and what the callback computes
at every position. This includes all nonnegative window
widths. A width of zero blanks the whole array. A width
larger than the input keeps every nonnegative value.
An empty array has no callback to check.

Try running the direct version. Put this in `display.ml`.

```ocaml
let () =
  let input = [: -6; 11; 35; -9; 8 :] in
  let output = Window.recent 3 input in
  Iarray.to_list output |> List.map string_of_int |> String.concat " " |> print_endline
```

```sh
dir=$(vox build window.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/window.cmx" display.ml -o display &&
./display
```

```text
0 0 35 0 8
```

Only `window.cmx` and the display code go into this program
along with the standard library. It needs no worker pool.
Vox relies on the standard library to put each callback
result at the right index. We rely on the caller to supply
a nonnegative count and leave the input unchanged.

### Lose just one reading

In `recent`, replace `i < Iarray.length xs - n` with
`i <= Iarray.length xs - n`. Run the following on your own
code. The second command compiles and executes it.

```sh
vox check window.ml
vox diagnose --module window.ml --run
```

Try keeping the last one of `[: 1 :]`. Position zero is
the first one to keep. The edited comparison blanks it.
Every read is safe. The promise about the *answer* is
what caught this mistake.

Restore the strict comparison, then remove
`[@@vox.requires keep_count]` from `recent` only. Run both
commands again. Now a single element is enough to make
`length - n` overflow. Try the arithmetic with `n` equal to
`-max_int`. Adding one to the largest integer wraps to
`min_int`. The native replay shows what happens even if the
answer happens to be zero. Restore the precondition.

### Offer the caller a pool

Add this function to the end of `window.ml`.

```ocaml
let together pool ~jobs ~grain n xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
[@@vox.requires keep_count]
[@@vox.ensures_each kept]
```

Use the same `kept` for every version. A pool, a job count
and a grain decide where the work happens. They have no
place in the rule about which reading to display. Make
those promises visible to the caller in `window.mli`.

```ocaml
val keep_count : int -> int iarray -> bool
val clean : int -> int
val nonnegative : int iarray -> int -> int -> bool
val clamp : int iarray -> int iarray [@@vox.ensures_each nonnegative]

val kept : int -> int iarray -> int -> int -> bool

val recent : int -> int iarray -> int iarray
  [@@vox.requires keep_count]
  [@@vox.ensures_each kept]

val positions : int -> int iarray -> int iarray
  [@@vox.requires keep_count]
  [@@vox.ensures_each kept]

val together :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int iarray -> int iarray
  [@@vox.requires keep_count]
  [@@vox.ensures_each kept]
```

```sh
vox check window.ml
vox model window.ml --goal together
```

The new function adds one client claim and brings in 24
scheduler claims. Both AnTT kernels check the result. The
seven earlier statements stay the same. Neither command
uses Lean.

Save this program in `main.ml`.

```ocaml
let print xs =
  Iarray.to_list xs |> List.map string_of_int |> String.concat " " |> print_endline

let () =
  let xs = [: -6; 11; 35; -9; 8 :] in
  print (Window.clamp xs);
  print (Window.recent 3 xs);
  print (Window.positions 3 xs);
  Aurox.Parallel.with_pool (fun pool ->
    print (Window.together pool ~jobs:4 ~grain:2 3 xs))
```

```sh
dir=$(vox build window.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/window.cmx" main.ml -o readings &&
./readings
```

```text
0 11 35 0 8
0 0 35 0 8
0 0 35 0 8
0 0 35 0 8
```

The first line shows the whole history after `clamp`.
All three windows agree. In [the installed exercise](examples/window/)
a fourth implementation starts at the last position
and counts backwards. It checks every output, including
the cases where the entire history fits in one window.

### Should I use a map or an initializer?

For the window in this example the first 162,144
readings become zero. The initializer can decide that
from the position alone. It reads an input value only
for the final 100,000 positions. The map receives each
value before making that decision.

The [window measurements](benchmarks/programs/WINDOW.md)
put the initializer first in every round. On Linux
the median was 2.171 ms for the initializer, 2.684 ms
for the map and over 7 ms with eight domains sharing
the work. The initializer won on the Mac too. All
three implementations satisfy the same rule. Start
with the initializer here and time the code again
when the work per reading changes.

## Can I use my old loop as the specification?

You are moving an audio limiter onto a pool of workers.
The existing code clips each sample to the interval
from `lo` to `hi`. The new code passes a test that checks
the output stays inside that interval. After listening
to the result, you start to doubt the test.

Take a recording with just one sample, 1. Set the limits
to 0 and 1. Both numbers are in range. A correct limiter
has to keep the original 1.

### Check the weak promise first

In a new directory, put this in `limiter.ml`.

```ocaml
let ordered (lo : int) hi (_ : int iarray) = lo <= hi

let within (lo : int) hi (_ : int iarray) (_ : int) x =
  lo <= x && x <= hi

let direct (lo : int) hi xs = Iarray.map (fun x -> min hi (max lo x)) xs
[@@vox.requires ordered]
[@@vox.ensures_each within]

let limit pool ~jobs ~grain (lo : int) hi xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i ->
       let x = Iarray.get xs i in
       if x < lo then lo else if x > hi then hi else lo)
[@@vox.requires ordered]
[@@vox.ensures_each within]
```

Run `vox check limiter.ml`. Both operations meet their
promises, including the new one that turns an in-range
sample into the lower limit. The predicate `within`
doesn't even look at the original samples.

We already have code that says what we want. Change just
the last line of the file.

```ocaml
[@@vox.same_as direct]
```

```sh
vox check limiter.ml
vox diagnose --module limiter.ml --run
```

Run the second command only on trusted code. Vox compiles
both implementations with the same input. Look for the
first position where the native arrays differ. Here it is
zero. Our one sample is enough to show the mistake.

What have we asked Vox to prove? For every permitted input
and every valid schedule, the length must agree with
`direct` and so must the answer at each position. The
worker cannot satisfy this contract by raising an error.
A bad job count or grain is still rejected before work
starts. We don't have to say which worker gets a sample.

### Give the caller a record of every change

The sample should pass through unchanged when neither
endpoint applies. Replace the last `lo` in the conditional
with `x`. A second direct loop, `clipped`, produces an
optional value at each position. Save the old sample
inside `Some` wherever we changed the recording. A position
with `None` passed through unchanged.

Here is the complete replacement for `limiter.ml`.

```ocaml
let ordered (lo : int) hi (_ : int iarray) = lo <= hi

let within (lo : int) hi (_ : int iarray) (_ : int) x =
  lo <= x && x <= hi

let direct (lo : int) hi xs = Iarray.map (fun x -> min hi (max lo x)) xs
[@@vox.requires ordered]
[@@vox.ensures_each within]

let limit pool ~jobs ~grain (lo : int) hi xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i ->
       let x = Iarray.get xs i in
       if x < lo then lo else if x > hi then hi else x)
[@@vox.requires ordered]
[@@vox.same_as direct]

let clipped (lo : int) hi xs =
  Iarray.map (fun x -> if x < lo || hi < x then Some x else None) xs
[@@vox.requires ordered]

let audit (lo : int) hi xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i ->
       let x = Iarray.get xs i in
       if lo <= x && x <= hi then None else Some x)
[@@vox.requires ordered]
[@@vox.same_as clipped]
```

The version called `audit` tests whether the sample is
*inside* the interval. Its direct reference tests for
the two ways a sample can fall *outside*. What if we
replace the result `None` with `Some x`? Try that edit
and the previous two commands. Even a recording with
one zero and both limits set to zero can tell us which
version we ran.

Restore the code. Give callers the same promises in
`limiter.mli`.

```ocaml
val ordered : int -> int -> int iarray -> bool
val within : int -> int -> int iarray -> int -> int -> bool

val direct : int -> int -> int iarray -> int iarray
  [@@vox.requires ordered]
  [@@vox.ensures_each within]

val limit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int -> int iarray -> int iarray
  [@@vox.requires ordered]
  [@@vox.same_as direct]

val clipped : int -> int -> int iarray -> int option iarray
  [@@vox.requires ordered]

val audit : int -> int -> int iarray -> int option iarray
  [@@vox.requires ordered]
  [@@vox.same_as clipped]
```

```sh
vox check limiter.ml
vox model limiter.ml --goal limit
```

Vox generated six client proofs. The kernel checks include
24 scheduler claims. The reference has the same data
arguments, precondition and result type as the worker. It
uses the same input array for its length. Define it earlier
in the same module. Currently the elements of the answer
can be integers, Booleans or optional values of either type.

### Listen for what changed

Save a caller in `main.ml`.

```ocaml
let () =
  let samples = [: -12; -8; 3; 8; 11 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let actual = Limiter.limit pool ~jobs:4 ~grain:2 (-8) 8 samples in
    let report = Limiter.audit (-8) 8 samples in
    let show = function None -> "." | Some x -> string_of_int x in
    print_endline (String.concat " " (List.map string_of_int (Iarray.to_list actual)));
    print_endline (String.concat " " (List.map show (Iarray.to_list report))))
```

```sh
dir=$(vox build limiter.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/limiter.cmx" main.ml -o listen &&
./listen
```

```text
-8 -8 3 8 8
-12 . . . 11
```

The two samples at the lower limit sound the same, but
only the first was changed. The audit tells us which.
The caller ran just the two parallel functions. The
reference loops enter the proof without adding any
comparisons to those functions.

What if the original loop was also wrong? Keep a separate
check for the meaning of the task. [The installed exercise](examples/limiter/)
uses wider arithmetic to find the closer endpoint. It
checks the first and last samples and every one in between.

### Can I prove the comparison myself?

For the limiter, Vox did it all. If you want to see
exactly where a hand proof goes, start over with a
one-bit example. Put these functions in `flags.ml`.

```ocaml
let baseline (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)

let batched (xs : int iarray) =
  Aurox.Parallel.init ~jobs:3 ~grain:2 (Iarray.length xs) (fun _ -> true)
[@@vox.same_as baseline]
```

```sh
vox model flags.ml --goal batched
```

Look for the template. Keep its generated arguments.
The question mark stands for the whole proof at one
position `i`. The name `live` tells us that this position
exists. Both functions return `true` without reading the
array, so the same proof works at every position.

Import `refl` and put `(tt, refl)` in place of the question
mark. The first part discharges the trivial condition on a
Boolean. The second proves that `true` equals itself.
Here is the resulting `flags.antt`.

```antt
from std.Path use refl

proof_batched : Code.Goal_batched
proof_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  Code.finish_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (tt, refl))
```

```sh
vox check flags.ml
```

Change just the first `true` in `flags.ml` to `false` and
check again. The proof no longer fits. Neither changing
the worker count nor writing more tests would make those
two answers equal.

### Should I replace the direct limiter?

For this input I would keep the direct limiter. It
uses one pass and has little work to do at each
position. The audit log is a different calculation.
Each changed position has to store a copy of the old
value inside `Some`.

[Time the two implementations](benchmarks/programs/LIMITER.md).
For 262,144 samples on the Mac the direct limiter took
5.063 ms at the median. A pool with eight domains took
5.953 ms. The audit was faster with eight domains,
8.562 ms against 9.228 ms for the direct map. In the
Linux guest I would keep both loops direct.

The comparison you wrote with `[@@vox.same_as]` makes
it possible to choose after measuring. Neither worker
runs the reference when called. Remember to check
the reference against the behavior you want as well.
Two functions can agree on a mistake.

## How do I prove a running total?

You have an array of entries. You accept nonnegative
entries, including zero. You want to count how many you
accepted and add the credits to a starting balance.

A common mistake is to assume that a sum fits because
every entry fits. Try this in `sum.ml` in a new directory.

```ocaml
let sum xs = Iarray.fold_left ( + ) 0 xs
```

```sh
vox check sum.ml
vox diagnose --module sum.ml --run
```

The first command fails. Use the second on code you trust
to compile and run the example. Look at `[: -1; min_int :]`.
The starting value is zero. Adding −1 works. Adding
`min_int` on the next visit wraps to `max_int`. The answer
looks like a perfectly ordinary integer.

### What do I know after each visit?

Start with a simpler task. Save this in `ledger.ml`.

```ocaml
let count xs =
  Iarray.fold_left (fun n x -> if x >= 0 then n + 1 else n) 0 xs
```

Run `vox check ledger.ml`. Why is it hard to prove the
addition safe? Suppose the old count were `max_int`. One
more would be too many. A count that large could never
occur here. We need a way to tell Vox why.

| Entries already visited | Last entry | Count |
| ---: | ---: | ---: |
| 0 | — | 0 |
| 1 | −7 | 0 |
| 2 | 0 | 1 |
| 3 | 20 | 2 |
| 4 | −2 | 2 |
| 5 | 31 | 3 |

In every row the count is between zero and the number of
entries already visited. A rule like this is called an
*invariant*. If there is another entry to read, the number
visited is less than the length. The length fits in an
integer, so the count has room for one more.

### Write the rule in OxCaml

Replace `ledger.ml` with the following. The first three
functions handle the count. The rest handle the balance.

```ocaml
let counted (_ : int iarray) (seen : int) total = 0 <= total && total <= seen

let within (xs : int iarray) n = 0 <= n && n <= Iarray.length xs

let count xs =
  Iarray.fold_left (fun n x -> if x >= 0 then n + 1 else n) 0 xs
[@@vox.invariant counted]
[@@vox.ensures within]

let credit (n : int) x =
  if x <= 0 then n
  else if max_int - x < n then max_int
  else n + x

let valid (start : int) (_ : int iarray) = start >= 0
let retained (start : int) (_ : int iarray) (_ : int) balance =
  0 <= balance && start <= balance
let covered (start : int) (_ : int iarray) balance =
  0 <= balance && start <= balance

let total start xs = Iarray.fold_left credit start xs
[@@vox.requires valid]
[@@vox.invariant retained]
[@@vox.ensures covered]
```

`counted` takes the data arguments to `count`, followed by
the number of visits and the current accumulator. The
array can be ignored here. `within` uses the array to
check the result at the very end.

`credit` ignores a debit. For a positive credit `x`,
`max_int - x` is the largest balance that has room for
the credit. A larger balance goes straight to the limit.
We avoid computing the overflowing sum in the first place.

The caller of `total` supplies a nonnegative opening balance.
Both `retained` and `covered` require the balance to stay
nonnegative and at least as high as it started. Only the
invariant has a parameter for the number of visits.

```sh
vox check ledger.ml
vox model ledger.ml --goal count
```

Vox writes all eight proofs in AnTT. Look for
`Fold.Verified` in the goal. There are three things to
check for `count`.

1. On an empty prefix both numbers are zero.
2. Before the next item the count is at most the number
   visited. The count either stays put or goes up by one.
   The number visited goes up by one in either case.
3. Once all items are visited, the number visited equals
   the array length. The invariant gives us `within`.

Vox supplies the induction that connects the steps.
It covers every length admitted by the target, including
zero. We rely on the standard library to run the fold from
left to right and on the caller to keep the array stable.
If you want to supply a proof by hand, the template for
`count` has a place for each of the three steps.

### Is it a bug or a weak invariant?

Change `n + 1` to `n + 2`. Run the two commands below.

```sh
vox check ledger.ml
vox diagnose --module ledger.ml --run
```

With just one entry, zero, the new count is two. The
invariant fails on the very first visit. Vox can call
`counted` with that state and run `count` on the input.

Restore the increment. Now remove `&& total <= seen`
from `counted` and check again. This time the rule is
true but leaves out why the count can safely increase.
Vox reports a proof obligation. It couldn't produce a
counterexample starting from the real seed. The search
tries short inputs of up to two elements. That limit
applies only to finding an example. Restore the rule.

### Run the checked functions

Put just the promises the caller needs in `ledger.mli`.
The invariants and the helper `credit` stay private.
Vox still proves them inside the implementation.

```ocaml
val within : int iarray -> int -> bool
val count : int iarray -> int
  [@@vox.ensures within]

val valid : int -> int iarray -> bool
val covered : int -> int iarray -> int -> bool
val total : int -> int iarray -> int
  [@@vox.requires valid]
  [@@vox.ensures covered]
```

Save the caller as `main.ml`.

```ocaml
let () =
  let entries = [: -7; 0; 20; -2; 31 :] in
  let opening = 8 in
  if Ledger.valid opening entries then
    Printf.printf "%d accepted, balance %d\n"
      (Ledger.count entries) (Ledger.total opening entries);
  let deposit = [: 2 :] in
  let high = max_int - 1 in
  if Ledger.valid high deposit then
    Printf.printf "stops at max_int = %b\n" (Ledger.total high deposit = max_int)
```

```sh
dir=$(vox build ledger.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/ledger.cmx" main.ml -o report &&
./report
```

```text
3 accepted, balance 59
stops at max_int = true
```

Only the standard library and these objects are needed.
The two contracts tell us about bounds, overflow and the
stated properties. A broken count that always returns zero
would still satisfy `within`. [The installed exercise](examples/ledger/)
also compares actual counts with a list filter and checks
balances using wider arithmetic.

### Which part can I run in parallel?

Take two deposits on the same account. The second
operation starts with the balance left by the first.
Your proof depends on precisely that sequence. Take
two independent accounts instead. Each can proceed
without knowing anything about the other.

[Run the ledger benchmark](benchmarks/programs/LEDGER.md).
The caller gives a worker eight accounts at a time.
Each worker calls the ordinary fold and checks its
answer. The proof still applies to one fold. The
caller owns the schedule across the 1,024 accounts.

On the Mac, processing balances took 1.637 ms at
the median directly and 0.286 ms with eight domains.
In the Linux guest four domains gave the best median,
0.588 ms. Try a few worker counts on your machine.
The inner code and its proof stay the same.

## Can a turnstile count one person twice?

Imagine that a reader sends one Boolean per event. An
entry is `true`. An exit is `false`. The room has a fixed
capacity. Ignore entries when full and exits when empty.

| Event | People before | People after | Another counter |
| --- | ---: | ---: | ---: |
| Exit at capacity two | 0 | 0 | 0 |
| Enter | 0 | 1 | 2 |

Both counters stay between zero and two. Even checking
that the count has changed by at most two after two
events misses the mistake. The second counter counted
one person twice.

### Tell Vox what one event means

Create `gate.ml` in a new directory. Write both versions.
One updates a private reference. The other passes a
number to the next call. Neither allocates a log of all
the intermediate counts.

```ocaml
let valid (capacity : int) initial (_ : bool iarray) =
  0 <= initial && initial <= capacity

let bounded (capacity : int) initial n (people : int) =
  0 <= initial && 0 <= people && people <= capacity &&
  abs (people - initial) <= n

let progress capacity initial (_ : bool iarray) n people =
  bounded capacity initial n people

let within capacity initial (events : bool iarray) people =
  bounded capacity initial (Iarray.length events) people

let moved (capacity : int) (_ : int) events i before after =
  0 <= i && i < Iarray.length events &&
  0 <= before && before <= capacity &&
  if Iarray.get events i then
    after = (if before = capacity then before else before + 1)
  else after = (if before = 0 then 0 else before - 1)

let count (capacity : int) initial events =
  let people = ref initial in
  for i = 0 to Iarray.length events - 1 do
    if Iarray.get events i then (
      if !people < capacity then incr people)
    else if !people > 0 then decr people
  done;
  !people
[@@vox.requires valid]
[@@vox.invariant progress]
[@@vox.step moved]
[@@vox.ensures within]

let accumulate (capacity : int) initial events =
  Iarray.fold_left (fun n entering ->
    if entering then (if n = capacity then n else n + 1)
    else max 0 (n - 1)) initial events
[@@vox.requires valid]
[@@vox.invariant progress]
[@@vox.step moved]
[@@vox.ensures within]
```

`valid` describes the starting state. The predicate
`progress` is an invariant. After any number of events
the room is within capacity, and the **net** change from
the start is bounded by the number of events so far.
`within` promises the same at the end.

The new part is `[@@vox.step moved]`. The predicate
takes the original arguments, the zero-based event
number and two counts. The last two arguments are the
count immediately **before** and **after** this event.
We check the index before reading the event. We check
the old count before using it in arithmetic. We only add
one if there is room. This matters even when the room
can hold `max_int` people.

```sh
vox check gate.ml
vox model gate.ml --goal count
```

Look for `Iteration.WithSteps`. Vox writes and AnTT
checks a proof about the actual computation on **every**
valid input. It starts with `initial`, checks each
intermediate count, and uses the same new value for
`moved` and the next visit. The final count satisfies
`within`. With no events, the result is `initial` and
there is no pair of counts to check. Each implementation
meets the same rule. We have proved the two contracts
separately. You write no proof file.

### Try to break it

In `count`, replace the line starting with
`if !people < capacity` with these three lines. Keep the
closing parenthesis.

```ocaml
      if i > 0 && !people = initial && !people <= capacity - 2 then
        people := !people + 2
      else if !people < capacity then incr people)
```

```sh
vox check gate.ml
vox diagnose --module gate.ml --run
```

Expect `V110`. The second command compiles and runs your
code, so only use it with code you trust. With capacity 2,
an empty room and `[: false; true :]`, the count jumps
from 0 to 2 at event 1. The native function returns 2.

Remove **only** the first `[@@vox.step moved]`. Run
`vox check gate.ml` again. It passes. This version still
meets every promise you left in place. To rule out a
wrong change, state what legal changes look like.

### What should a caller see?

Restore the original `gate.ml`. Put the following in
`gate.mli`. You can keep the invariant private. Show the
caller the initial condition, the rule for each event
and the final bound. Removing the rule from this signature
alone gives `V301`.

```ocaml
val valid : int -> int -> bool iarray -> bool
val within : int -> int -> bool iarray -> int -> bool
val moved : int -> int -> bool iarray -> int -> int -> int -> bool

val count : int -> int -> bool iarray -> int
  [@@vox.requires valid]
  [@@vox.step moved]
  [@@vox.ensures within]

val accumulate : int -> int -> bool iarray -> int
  [@@vox.requires valid]
  [@@vox.step moved]
  [@@vox.ensures within]
```

Write `main.ml`.

```ocaml
let report events =
  if Gate.valid 2 0 events then
    Printf.printf "loop %d, fold %d\n"
      (Gate.count 2 0 events) (Gate.accumulate 2 0 events)

let () =
  report [: false; true :];
  report [: true; false :];
  report [: true; true; true; false :]
```

```sh
dir=$(vox build gate.ml)
ocamlopt.opt -O3 -I "$dir" "$dir/gate.cmx" main.ml -o visit
./visit
```

```text
loop 1, fold 1
loop 0, fold 0
loop 1, fold 1
```

The counter must be a fresh integer reference. Visit a
whole immutable input in increasing order. Finish each
branch with one assignment, `incr`, `decr`, or no change.
Return the contents of the same reference. Vox checks
the compiler's binding identities. A second reference,
a shared counter or a write followed by more work is
outside this rule. The proof assumes ordinary OxCaml
semantics for private references and loops, stable input,
successful allocation and no external interruption.

[Open the turnstile example](examples/turnstile/).

### Which version should I write?

Use the version that makes the transition easiest
to check. The local counter makes the assignment
visible. The fold gives the same transition a name
as a function of the old count and the next event.
Both let you state the rule in ordinary OxCaml.

[Compare a million events](benchmarks/programs/TURNSTILE.md).
On the Mac with eight domains the median time was
0.256 ms for the loop and 0.260 ms for the fold. In
the Linux guest the fold won all twelve comparisons
at four domains. Both allocated the same number of
bytes at each capacity.

Those domains watch separate rooms. Counting events
in one room out of order could change the answer.
An exit from an empty room followed by an entry is
the smallest useful example. Try reversing them.

## Can I summarize a day in one pass?

A summary is rarely a single number. We want the range of
the readings, the latest valid one and whether an alarm
went off. We also want to know whether today differs from
yesterday. Write each fold the way you normally would.

Make a directory for `summary.ml`. Start with the range.

```ocaml
type range = { low : int; high : int }

(* The range of the readings so far. It always contains zero. *)
let around_zero r = r.low <= 0 && 0 <= r.high
let so_far _readings _seen r = around_zero r
let correct _readings r = around_zero r

let widen r n =
  { low = (if n < r.low then n else r.low); high = (if n > r.high then n else r.high) }

let extent (readings : int iarray) =
  Iarray.fold_left widen { low = 0; high = 0 } readings
[@@vox.invariant so_far] [@@vox.ensures correct]
```

The accumulator is a record. `widen` is an ordinary
function, so you can test it alone. The invariant speaks
about both fields at once: the range contains zero after
any number of readings.

### Is there a reading at all?

```ocaml
(* A sensor that is off sends a negative number. *)
let valid = function None -> true | Some n -> n >= 0
let valid_so_far _readings _seen last = valid last
let last_valid _readings last = valid last

let latest (readings : int iarray) =
  Iarray.fold_left (fun last n -> if n < 0 then last else Some n) None readings
[@@vox.invariant valid_so_far] [@@vox.ensures last_valid]
```

`None` stands for a day without a valid reading. The
invariant says that a negative number never gets in, so
a caller who finds `Some n` needn't check it again.

### Can the alarm turn itself off?

```ocaml
(* An alarm stays on. *)
let stays_on _limit _readings _i before after = not before || after

let alarm limit (readings : int iarray) =
  Iarray.fold_left (fun on n -> on || n > limit) false readings
[@@vox.step stays_on]
```

Knowing the last value isn't enough here. A step rule
compares the state before and after each reading.

### Has anything changed?

```ocaml
(* Did the range move since yesterday? *)
let differs a b moved = moved = (a.low <> b.low || a.high <> b.high)
let moved (a : range) (b : range) = a <> b [@@vox.ensures differs]
```

`a <> b` compares every field. The rule spells out what
that means, and Vox proves that the two agree.

```sh
vox check summary.ml
```

All of the proofs are automatic. Write `main.ml` and run it.

```ocaml
open Summary

let () =
  let monday = [: 12; -1; 31; 8; -1 :] and tuesday = [: 8; 31; 12 :] in
  let r = extent monday in
  Printf.printf "from %d to %d\n" r.low r.high;
  print_endline (match latest monday with Some n -> "latest " ^ string_of_int n | None -> "no reading");
  Printf.printf "above 30: %b, above 31: %b\n" (alarm 30 monday) (alarm 31 monday);
  Printf.printf "moved: %b\n" (moved r (extent tuesday))
```

```sh
dir=$(vox build summary.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/summary.cmx" main.ml -o summary &&
./summary
```

```text
from -1 to 31
latest 8
above 30: true, above 31: false
moved: true
```

### Try to break it

Change `n < 0` to `n < -1` in `latest`. A sensor that is
off now counts as a reading of −1. `vox check summary.ml`
says `V110` and names an array that shows it.

Undo that. In `alarm`, replace `on || n > limit` by
`n > limit`. The alarm goes off again after a lower
reading, and the step rule fails.

### Which values can I compare?

`=` and `<>` work on integers, Booleans, options, tuples,
records and variants, as deep as they go. Vox writes the
comparison out field by field. It refuses four things.

- **A type variable.** `'a` could stand for functions,
  and comparing those raises an exception.
- **A function**, for the same reason.
- **A type that contains itself**, such as a list. Write
  a recursive function that compares two of them. You can
  still compare a list with `[]`.
- **An array.** Say what to compare at each position.

Order still needs integers. Compare the fields you mean
instead of writing `a < b` on two records.

[The example](examples/summary/) compares every function
with a version on lists, including `min_int` and `max_int`.

## Is this a name?

A parser reads one byte at a time, and the mistakes are
always the same ones. It looks at the first byte of an
empty string, goes one byte too far, or forgets a letter.
Write a small validator and prove that it does none of these.

Make a directory for `name.ml`.

```ocaml
let letter = function 'a'..'z' | '_' -> true | _ -> false
let digit = function '0'..'9' -> true | _ -> false

let keyword = function "let" | "in" | "if" -> true | _ -> false

let allowed s i =
  0 <= i && i < String.length s && (letter s.[i] || digit s.[i])

let clean s = String.for_all (fun c -> letter c || digit c) s
[@@vox.test allowed]

(* A name starts with a letter. *)
let starts s = String.length s > 0 && letter s.[0]
let initial s = s.[0] [@@vox.requires starts]

let valid s = starts s && not (keyword s)

let in_range _digit value = 0 <= value && value <= 9
let value = function
  | '0'..'9' as c -> Char.code c - Char.code '0'
  | _ -> 0
[@@vox.ensures in_range]

let so_far s seen total = 0 <= total && total <= seen && seen <= String.length s
let fits s total = 0 <= total && total <= String.length s
let digits s =
  String.fold_left (fun total c -> if digit c then total + 1 else total) 0 s
[@@vox.invariant so_far] [@@vox.ensures fits]
```

`letter` and `digit` match on ranges of characters, and
`keyword` on whole strings. `s.[i]` raises an exception
outside the string, so Vox asks for a proof at every read.
In `allowed` the two comparisons come first and `&&`
stops there. `initial` reads without looking, so its
callers have to know that the string `starts` well.

`clean` scans the whole string. `allowed` says what the
scan should find at one position, and Vox proves that the
two agree on every string.

```sh
vox check name.ml
```

All of the proofs are automatic. Write `main.ml` and run it.

```ocaml
open Name

let report s =
  if clean s && valid s then
    Printf.printf "%s starts with %c and has %d digits\n" s (initial s) (digits s)
  else Printf.printf "%S is not a name\n" s

let () = List.iter report [ "x86_64"; "let"; "64bit"; "two words"; "" ]
```

```sh
dir=$(vox build name.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/name.cmx" main.ml -o names &&
./names
```

```text
x86_64 starts with x and has 4 digits
"let" is not a name
"64bit" is not a name
"two words" is not a name
"" is not a name
```

### Try to break it

Take `String.length s > 0 &&` out of `starts` and run
`vox diagnose name.ml --run`. Vox answers with the empty
string, and the compiled program raises the exception.

Undo that. Change `'0'..'9'` to `'0'..':'` in `value`. The
colon comes right after the nine, so its value is 10.

### What is a character?

A character is a byte, with a code from 0 to 255. Vox
knows that, so `Char.code c + 1` can't overflow. A name in
UTF-8 can take several bytes for one letter, and this
validator refuses it.

You can compare characters and match on them, read a
string at a position, and scan it with `String.for_all`,
`String.exists` or `String.fold_left`. `String.contains` and
`String.index_opt` look for one character. Integers have
constant patterns too, such as `4 | 6 | 9 | 11 -> 30`.
`Char.uppercase_ascii`, `Char.lowercase_ascii` and `Char.chr` work as
well. `Char.chr n` needs an `n` between 0 and 255.

Two strings can be compared with `=`, and a string can be [kept in a
record](#what-goes-on-the-badge) or a list. `List.mem` and
`List.assoc_opt` find one. Vox knows that a string equals itself, that
`a = b` means the same as `b = a`, and that two strings equal to a
third one are equal. Equal strings have the same character at each
position.
It still refuses to sort strings. It also won't make an array as long
as a string, because a string can be longer than any array.

### Put two strings together

Save this as `label.ml`.

```ocaml
let label name = "id-" ^ name

let marked _ r = String.length r >= 3 && r.[0] = 'i'

let marked_label name = label name [@@vox.ensures marked]

let adds a b =
  String.length (a ^ b) = String.length a + String.length b
[@@vox.check]
```

`vox check label.ml` proves all of it. Vox knows the length of
`a ^ b`, that the characters of `a` come first, and that those of `b`
follow. `String.cat` is the same function.

A string can get too long for the memory of your computer. Then
`^` raises an exception, or the program stops. Vox doesn't
warn you about that, as it doesn't when a list gets too long. A proof
is about a program that has the memory it needs. On a 32-bit
computer the limit is only 16 MB, and Vox isn't for those.

The proof itself covers strings of every length up to `max_int`. A
length stops there, so `String.length (a ^ b) > String.length a` is
false for an `a` of that length, even if `b` has characters. Vox
then says that it goes wrong with a string that is too long for any
computer. Add a limit, such as `String.length a < 1_000_000`, in
[a rule for the caller](#who-has-to-check-the-input).

### Take a string apart

Add this to `label.ml`.

```ocaml
let is_label s = String.starts_with ~prefix:"id-" s

let name_in s =
  if is_label s then Some (String.sub s 3 (String.length s - 3))
  else None

let recognized name = is_label (label name) [@@vox.check]

let same_end s =
  match name_in s with
  | Some name when name <> "" ->
    name.[String.length name - 1] = s.[String.length s - 1]
  | _ -> true
[@@vox.check]
```

`String.sub` raises an exception if the part isn't inside of the
string. Vox proves that it is, so `name_in` needs the test in front.
Take it away, and Vox finds a string that is too short.
`String.ends_with ~suffix:".ml"` looks at the other end.

Two strings can be the same although they were made in different ways.
Vox can prove these.

```ocaml
let nothing s = "" ^ s = s && s ^ "" = s [@@vox.check]

let grouped (a : string) b c =
  (a ^ b) ^ c = a ^ (b ^ c)
[@@vox.check]

let first_part a b = String.starts_with ~prefix:a (a ^ b)
[@@vox.check]

let glued s n =
  n < 0 || n > String.length s
  || String.sub s 0 n ^ String.sub s n (String.length s - n) = s
[@@vox.check]
```

So put a label on a name and take it off again. Add this too.

```ocaml
let short name = String.length name < 1_000_000

let comes_back name = name_in (label name) = Some name
[@@vox.requires short] [@@vox.check]
```

Vox works out that three characters are all of `"id-"`, and that the
rest is the name. Change the 3 in `name_in` to a 2 in both places, and
it shows you a name that comes back with a dash in front.

`String.concat` joins a whole list, with a separator in between.

```ocaml
let line words = String.concat ", " words

let one w = line [ w ] = w [@@vox.check]
let two a b = line [ a; b ] = a ^ ", " ^ b [@@vox.check]
```

`String.map`, `mapi` and `init` make a string with a function for
each character. Say what is true of each one, as for an array.

```ocaml
let is_small c = c >= 'a' && c <= 'z'
let no_small (_ : string) (_ : int) c = not (is_small c)

let loud s = String.map Char.uppercase_ascii s
[@@vox.ensures_each no_small]
```

Other functions can use the string that it makes, and say something
about all of it.

```ocaml
let long s = String.length (loud s) = String.length s
[@@vox.check]

let once s = loud (loud s) = loud s [@@vox.check]

let joined a b = loud (a ^ b) = loud a ^ loud b
[@@vox.check]
```

The call can also be a part of a longer line, as in
`"> " ^ String.map Char.uppercase_ascii s`. Give it a function of its
own if you want to promise something about each character.

Say `loud s = s` instead, and Vox shows you a string with a small
letter in it.

A search can also be a part of a longer line, or a claim of its own.

```ocaml
let none s = String.for_all (fun c -> not (is_small c)) (loud s)
[@@vox.check]

let has_dash s = String.exists (fun c -> c = '-') s
let kind s = if has_dash s then "long" else "short"
```

[The example](examples/names/) compares every function with
a simple version on all 256 bytes and on short strings.

## Can a record mix a choice with a number?

A traffic light is red, green or amber, and stays that way
for some seconds. Every second it counts down, and at the
end the next light comes. Is it always the right one, with
the right time?

Make a directory and write `signal.ml`.

```ocaml
type light = Red | Green | Amber
type signal = { light : light; left : int }

let next light = match light with Red -> Green | Green -> Amber | Amber -> Red
let seconds light = match light with Red -> 30 | Green -> 25 | Amber -> 3

let working { light; left } = 0 < left && left <= seconds light

(* A light counts down to one. Only then the next one comes, for all of its seconds. *)
let follows before after =
  if before.left > 1 then after = { before with left = before.left - 1 }
  else after.light = next before.light && after.left = seconds after.light

let tick signal =
  match signal with
  | { left; _ } when left > 1 -> { signal with left = left - 1 }
  | { light; _ } -> { light = next light; left = seconds (next light) }
[@@vox.requires working] [@@vox.ensures follows]

let keeps_working signal = not (working signal) || working (tick signal) [@@vox.check]

(* Two streets cross here. Cars may not come from both of them. *)
let safe a b =
  match a.light, b.light with
  | Red, _ | _, Red -> true
  | Green, (Green | Amber) | Amber, (Green | Amber) -> false

let symmetric a b = safe a b = safe b a [@@vox.check]

let stopped (signals : signal iarray) =
  Iarray.for_all (fun { light; _ } -> light = Red) signals
```

`working` and `tick` take the record apart with a pattern.
`safe` matches on two lights at once. Everything here is
ordinary OxCaml.

```sh
vox check signal.ml
```

The proofs are automatic. Vox goes through the
constructors one by one, and keeps track of the seconds for
each.

Write `main.ml`.

```ocaml
open Signal

let name = function Red -> "red" | Green -> "green" | Amber -> "amber"

let () =
  let rec run n signal =
    if n > 0 then begin
      let after = tick signal in
      if after.light <> signal.light then
        Printf.printf "%s for %d seconds\n" (name after.light) after.left;
      run (n - 1) after
    end in
  run 60 { light = Green; left = 2 };
  Printf.printf "red and amber %b, green and amber %b\n"
    (safe { light = Red; left = 9 } { light = Amber; left = 3 })
    (safe { light = Green; left = 9 } { light = Amber; left = 3 })
```

```sh
dir=$(vox build signal.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/signal.cmx" main.ml -o crossing &&
./crossing
```

```text
amber for 3 seconds
red for 30 seconds
green for 25 seconds
amber for 3 seconds
red and amber true, green and amber false
```

### Try to break it

Give the new light the time of the old one, with
`left = seconds light` in the last line of `tick`. Run
`vox diagnose signal.ml --run`. It shows a red light at its
last second. The green one that follows gets 30 seconds
instead of 25.

Then forget half of `safe`: remove `| _, Red`, and complete
the match any way you like. If the order of the two
streets matters, `symmetric` finds a pair that shows it.

### Which patterns can I use?

Variables, `_`, `as`, `|`, constants such as `0` and
`'a' .. 'z'`, and constructors, records and tuples of all
these. They work in `match`, `let`, `fun` and parameters.
You can match on several things at once, as in
`match color, n < m with`.

A type next to machine arithmetic can have integers,
Booleans, options and other such types inside. It can't have
parameters of its own or contain itself yet.

## Can records, options and choices nest?

A line on a receipt has a price and perhaps a discount. The
discount takes off half, or an amount. Does the customer
always pay the right price, and never less than nothing?

Make a directory and write `receipt.ml`.

```ocaml
type discount = Half | Off of int
type line = { price : int; discount : discount option; gift : bool }

let sane line =
  line.price >= 0
  && match line.discount with
     | Some (Off n) -> n >= 0
     | Some Half | None -> true

let adds_up line (paid, saved) =
  0 <= paid && paid <= line.price && saved = line.price - paid

(* What the customer pays, and what they save. *)
let bill line =
  match line with
  | { gift = true; price; _ } -> (0, price)
  | { price; discount = Some (Off n); _ } ->
    if n < price then (price - n, n) else (0, price)
  | { price; discount = Some Half; _ } -> (price - price / 2, price / 2)
  | { price; discount = None; _ } -> (price, 0)
[@@vox.requires sane] [@@vox.ensures adds_up]

(* A second discount never replaces the first one. *)
let offer line discount =
  match line with
  | { discount = None; gift = false; _ } ->
    { line with discount = Some discount }
  | _ -> line

let keeps line _ after =
  after.price = line.price
  && (line.discount = None || after.discount = line.discount)

let offer_once line discount = offer line discount
[@@vox.ensures keeps]

let offer_all lines discount =
  Iarray.map (fun line -> offer_once line discount) lines
```

`bill` matches on a record with an option, and that option
has a constructor with a number inside. It returns two
numbers, and `adds_up` says how they belong together.

```sh
vox check receipt.ml
```

Vox proves all of it. `bill` can't overflow or give a price
below zero, whatever the discount is. `offer_once` never
replaces a discount, and `offer_all` makes the offer on
every line.

Write `main.ml`.

```ocaml
open Receipt

let show { price; discount; gift } =
  let paid, saved = bill { price; discount; gift } in
  Printf.printf "%d becomes %d and saves %d\n" price paid saved

let () =
  let coffee = { price = 450; discount = None; gift = false } in
  let book = { coffee with price = 1999; discount = Some Half } in
  let card = { coffee with price = 300; gift = true } in
  Iarray.iter show (offer_all [: coffee; book; card :] (Off 500))
```

```sh
dir=$(vox build receipt.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/receipt.cmx" main.ml -o receipt &&
./receipt
```

```text
450 becomes 0 and saves 450
1999 becomes 1000 and saves 999
300 becomes 0 and saves 300
```

### Try to break it

Write `(price - n, n)` for the amount, without the test. Run
`vox diagnose receipt.ml --run`. A price of 0 and a discount
of 1 show what is wrong, because the customer pays -1.

Then return `(price / 2, price / 2)` for half. If the price is 1,
one cent is lost.

Remove `discount = None` from the pattern in `offer`. Now a
second offer replaces the first one, and `keeps` finds a
line that shows it.

[The example](examples/receipt/) compares the compiled
program with a table of 3,854 lines.

## What is left after a division?

It is 45,296 seconds after midnight. What does the clock
show? Divide to get the hours, and keep what is left for the
minutes and seconds. It is easy to lose a second on the way,
or to show 24:00:00 at midnight.

Make a directory and write `clock.ml`.

```ocaml
type seconds = int
type time = { hours : int; minutes : int; seconds : int }

let minute = 60
let hour = 60 * minute
let day = 24 * hour

let on_clock s = 0 <= s && s < day

let valid t =
  0 <= t.hours && t.hours < 24
  && 0 <= t.minutes && t.minutes < 60
  && 0 <= t.seconds && t.seconds < 60

(* The seconds since midnight. *)
let since_midnight t : seconds = (t.hours * hour) + (t.minutes * minute) + t.seconds
[@@vox.requires valid]

(* The time to show, a while after midnight. *)
let time_of (s : seconds) =
  let rest = s mod hour in
  { hours = s / hour; minutes = rest / minute; seconds = rest mod minute }
[@@vox.requires on_clock]

let shows_valid s = if on_clock s then valid (time_of s) else true
[@@vox.check]

let same_seconds s =
  if on_clock s then valid (time_of s) && since_midnight (time_of s) = s else true
[@@vox.check]

let same_time t =
  if valid t then on_clock (since_midnight t) && time_of (since_midnight t) = t else true
[@@vox.check]

(* Turn the hands forward, past midnight if necessary. *)
let later_requires ~by now = 0 <= by && by <= max_int - day && on_clock now
let later_ensures ~by:_ _ result = on_clock result
let later ~by now = (now + by) mod day
[@@vox.requires later_requires] [@@vox.ensures later_ensures]
```

`minute`, `hour` and `day` are ordinary constants. A proof
uses their values. `seconds` is another name for `int`, and
`~by` is a label, so that nobody turns the clock by the wrong
number.

```sh
vox check clock.ml
```

`same_seconds` turns seconds into a time and back, and
`same_time` goes the other way. Vox proves both for the whole
day, so two moments never look the same on this clock. It
also proves that `later` never overflows, even if `by` is
billions of years.

Write `main.ml`.

```ocaml
open Clock

let print { hours; minutes; seconds } = Printf.printf "%02d:%02d:%02d\n" hours minutes seconds

let () =
  print (time_of 0);
  print (time_of 45296);
  print (time_of (later ~by:(12 * hour) 45296))
```

```sh
dir=$(vox build clock.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/clock.cmx" main.ml -o clock &&
./clock
```

```text
00:00:00
12:34:56
00:34:56
```

### Try to break it

Write `s / minute` for the minutes, and run
`vox diagnose clock.ml --run`. One hour after midnight, this
clock shows 60 minutes.

Then let `on_clock` accept `s <= day`. Now there is a moment
that this clock can't show, at 86,400 seconds.

Remove `0 <= by &&`. You can't turn this clock back. In OCaml
the remainder has the sign of the number you divide, so one
second before midnight is -1 and not 86,399.

### What does Vox know about division?

For a divisor above zero, `a / b * b + a mod b = a`. The
remainder is closer to zero than `b`, and has the sign of `a`
unless it is zero. If the divisor is a constant, that is
enough for most questions about rounding.

Vox needs a proof that a divisor is above zero. It doesn't
accept a negative one yet. Some facts need more than sums of
inequalities. For example, Vox can't see on its own that
`s / 60 mod 60` and `s mod 3600 / 60` are equal. Write the
remainder once with `let rest = s mod hour`, as `time_of` does.

[The example](examples/clock/) compares the compiled program with
a count through all 86,400 seconds of a day.

## Where is that square?

A board has rows and columns, and memory is one long line. To
find a square, multiply its row by the width and add its
column. If the multiplication is wrong, you read some other
square, or none at all.

Make a directory and write `board.ml`.

```ocaml
(* A board of any width and height, stored row after row in one string. *)
type size = { width : int; height : int }

let most = 10_000

let fits size = 0 <= size.width && size.width <= most && 0 <= size.height && size.height <= most

let on_board size ~x ~y = fits size && 0 <= x && x < size.width && 0 <= y && y < size.height

let position size ~x ~y = (y * size.width) + x
[@@vox.requires on_board]

let stored size cells ~x ~y = on_board size ~x ~y && String.length cells = size.width * size.height

let cell size cells ~x ~y = String.get cells (position size ~x ~y)
[@@vox.requires stored]

let cell_or size cells ~x ~y ~outside =
  if stored size cells ~x ~y then cell size cells ~x ~y else outside

(* No two squares share a position, because a position leads back to its square. *)
let leads_back size ~x ~y =
  if on_board size ~x ~y then
    let p = position size ~x ~y in
    p / size.width = y && p mod size.width = x
  else true
[@@vox.check]
```

Both `y` and `size.width` can be anything here, so this
multiplies two numbers that both vary. Vox has to know that
the product fits in an integer, and that the position is
inside the string.

```sh
vox check board.ml
```

`cell` needs no test of its own, because its callers promise
`stored`. `cell_or` finds that out first, for any size and any
square. And `leads_back` says that two squares never share a
position.

Write `main.ml`.

```ocaml
open Board

let size = { width = 3; height = 2 }
let cells = "vox..!"

let () =
  List.iter
    (fun (x, y) -> Printf.printf "(%d, %d) holds %c\n" x y (cell_or size cells ~x ~y ~outside:'?'))
    [ 2, 0; 2, 1; 3, 0 ]
```

```sh
dir=$(vox build board.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/board.cmx" main.ml -o board &&
./board
```

```text
(2, 0) holds x
(2, 1) holds !
(3, 0) holds ?
```

### Mix up the rows and the columns

Write `y * size.height` and run `vox diagnose board.ml --run`.
On a square board you would never notice. Vox finds a
board that is one square wide and two high.

Restore that, and remove `&& size.height <= most`. A board can
now have 2,305,843,009,213,693,953 rows, and the
multiplication overflows.

### How does Vox multiply?

It uses the bounds of each side. If `y` is at least 0 and `x` is at
most 1,000, then `x * y` is at most `1000 * y`. It also
compares products that share a side: if `y < height`, then
`y * width + width <= height * width`. That is the
reason why the last square fits.

Without a bound on either side, test first, as you would in C.

```ocaml
let area w h =
  if w < 0 || h <= 0 || w > max_int / h then None else Some (w * h)
```

Vox doesn't multiply out `(a + b) * (c + d)` by itself. It does
know that `a * (b + 1) = a * b + a`.

[The example](examples/board/) compares 10,816 squares
with a list of rows.

## What was wrong with that order?

The kitchen takes up to 12 pizzas at a time. A bad order
should come back with a reason, and it should be the true one.
`result` is made for that, with `Ok` for a ticket and `Error`
for a reason.

Make a directory and write `pizza.ml`.

```ocaml
type order = { pizzas : int; table : int option }
type problem = Nothing_ordered | Too_many of int | No_table
type ticket = { bake : int; bring_to : int }

let most = 12

let check_pizzas n =
  if n <= 0 then Error Nothing_ordered
  else if n > most then Error (Too_many (n - most))
  else Ok n

(* Every rejected order gets a reason, and every ticket is a real order. *)
let explains order answer =
  match answer with
  | Ok ticket ->
    ticket.bake = order.pizzas && 0 < ticket.bake && ticket.bake <= most
    && order.table = Some ticket.bring_to
  | Error Nothing_ordered -> order.pizzas <= 0
  | Error (Too_many extra) -> order.pizzas > most && extra = order.pizzas - most
  | Error No_table -> order.table = None

let accept order =
  Result.bind (check_pizzas order.pizzas) (fun bake ->
    Option.to_result ~none:No_table order.table
    |> Result.map (fun bring_to -> { bake; bring_to }))
[@@vox.ensures explains]

(* An oven takes four at a time, and each round takes a quarter of an hour. *)
let minutes order =
  let rounds n = (n + 3) / 4 in
  let time ticket = rounds ticket.bake * 15 in
  accept order |> Result.fold ~ok:time ~error:(fun _ -> 0)

let ready_in_time order = minutes order <= 45
[@@vox.check]

let accept_all orders = Iarray.map accept orders
```

`explains` is the promise of `accept`. An accepted order keeps
its number of pizzas and its table. A rejected one gets a
reason that is true, down to how many pizzas were too many.

```sh
vox check pizza.ml
```

`Result.bind`, `Result.map` and `Result.fold` take functions.
Vox reads each call as the match that it stands for. `rounds` and `time` are functions inside a function.

Write `main.ml`.

```ocaml
open Pizza

let say = function
  | Ok { bake; bring_to } -> Printf.printf "Bake %d for table %d\n" bake bring_to
  | Error Nothing_ordered -> print_endline "Nothing ordered"
  | Error (Too_many extra) -> Printf.printf "%d too many\n" extra
  | Error No_table -> print_endline "Which table?"

let () =
  let orders =
    [: { pizzas = 5; table = Some 3 }; { pizzas = 14; table = Some 1 }; { pizzas = 2; table = None } :] in
  Iarray.iter say (accept_all orders);
  Printf.printf "Ready in %d minutes\n" (minutes { pizzas = 5; table = Some 3 })
```

```sh
dir=$(vox build pizza.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/pizza.cmx" main.ml -o pizza &&
./pizza
```

```text
Bake 5 for table 3
2 too many
Which table?
Ready in 30 minutes
```

### Give a wrong reason

Return `Too_many n` instead of `Too_many (n - most)`, and run
`vox diagnose pizza.ml --run`. Vox orders 13 pizzas, and
is told that 13 are too many.

Then write `n + 7` in `rounds`. Twelve pizzas now take an hour,
and `ready_in_time` fails.

### Which functions can I give to a function?

A `fun`, a function by its name, one with some of its arguments, and
one that you define inside another. An inner function
can call itself. It has to work on one type. If
Vox can't tell which, it asks you to write it, as in
`(x : int)`.

These work on `Option`: `is_some`, `is_none`, `get`, `value`, `map`,
`bind`, `fold`, `to_result`, `to_list`, `join`, `equal`, `compare` and
`some`. These work on `Result`: `is_ok`, `is_error`, `value`, `map`, `bind`, `map_error`, `fold`,
`to_option`, `ok` and `error`. `|>`, `@@`, `Fun.id`, `Bool.not` and
`Bool.to_int` work as well.

[The example](examples/pizza/) compares the compiled program with
a direct answer for 220 orders.

## What goes on the badge?

Guests come with a name, a company, both or neither. Every
badge needs a title and a large initial, so an empty title
would stop the printer.

Make a directory and write `badges.ml`.

```ocaml
(* Print a name badge for every guest. *)

type guest = { name : string; company : string option; visits : int }
type badge = { title : string; initial : char; stars : int }

let title guest =
  if guest.name <> "" then guest.name
  else match guest.company with Some c when c <> "" -> c | _ -> "Guest"

(* What the printer needs. *)
let printable _ badge =
  String.length badge.title > 0
  && badge.initial = badge.title.[0]
  && 0 <= badge.stars && badge.stars <= 3

let badge guest =
  let title = title guest in
  { title; initial = title.[0]; stars = max 0 (min 3 guest.visits) }
[@@vox.ensures printable]

let badges guests = Iarray.map badge guests

let greeting guest = if guest.visits > 0 then "Welcome back" else "Welcome"
let one_line guest = String.length (greeting guest) <= 12 [@@vox.check]
```

`title` tries the name, then the company, then a word of our
own. `printable` says what the printer needs, and `badge`
promises it for every guest.

```sh
vox check badges.ml
```

`title.[0]` is safe because no branch of `title` returns an
empty string. Vox knows that `"Guest"` has five
characters, and that the other two were tested.

Write `main.ml`.

```ocaml
open Badges

let show guest =
  let b = badge guest in
  Printf.printf "%s, %s %s\n" (greeting guest) b.title (String.make b.stars '*')

let () =
  List.iter show
    [ { name = "Ada"; company = None; visits = 0 };
      { name = ""; company = Some "Acme"; visits = 2 };
      { name = ""; company = None; visits = 40 } ]
```

```sh
dir=$(vox build badges.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/badges.cmx" main.ml -o badges &&
./badges
```

```text
Welcome, Ada
Welcome back, Acme **
Welcome back, Guest ***
```

### Forget the empty company

Remove `when c <> ""` and run `vox diagnose badges.ml --run`.
Vox invites a guest with no name from `Some ""`, and the
compiled program fails at `title.[0]`.

### Can a record hold an array?

Yes, and so can an option, a tuple or a type of your own.
A photo can keep its size next to its pixels.

```ocaml
type photo = { width : int; height : int; pixels : int iarray }

let most = 10_000

let valid p =
  0 <= p.width && p.width <= most && 0 <= p.height && p.height <= most
  && Iarray.length p.pixels = p.width * p.height

let inside p ~x ~y = valid p && 0 <= x && x < p.width && 0 <= y && y < p.height
let pixel p ~x ~y = Iarray.get p.pixels (y * p.width + x) [@@vox.requires inside]
```

A function can also return a string that you wrote, up to 256
bytes long. Its rule goes in `[@@vox.ensures]`, and is about
the whole string. Vox can also
[join two strings](GUIDE.md#put-two-strings-together), and compare
two that both vary.

### Can I leave an argument out?

Write optional parameters as usual, with or without a default.

```ocaml
let line ?(width = 40) text = min width (String.length text)
let short text = line ~width:10 text <= 10 [@@vox.check]
```

Inside, `width` is an integer. In a rule for `line` it is an option,
because that is what a caller passes. `()` works too, as an
argument, a result or inside another type, as in `Error ()`.

[The example](examples/badges/) compares the compiled program with
a direct answer for 210 guests.

## Can a function call itself?

The phone rings. We have a long list of numbers in order, and
want to know the name. Open the list in the middle, and the
answer is in one half. Then do the same with that half.

Make a directory and write `directory.ml`.

```ocaml
(* Who is calling? Find a number in a list that is sorted by number. *)

type entry = { number : int; name : string }

(* The part of the list that is left. *)
let part_of book (_ : int) low high =
  0 <= low && low <= high && high <= Iarray.length book

let answers book number (_ : int) (_ : int) found =
  match found with
  | Some i -> 0 <= i && i < Iarray.length book && (Iarray.get book i).number = number
  | None -> true

let rec search book number low high =
  if low = high then None
  else
    let middle = low + (high - low) / 2 in
    let entry = Iarray.get book middle in
    if entry.number = number then Some middle
    else if entry.number < number then search book number (middle + 1) high
    else search book number low middle
[@@vox.requires part_of] [@@vox.ensures answers]

let caller book number =
  match search book number 0 (Iarray.length book) with
  | Some i -> (Iarray.get book i).name
  | None -> "Unknown"
```

`part_of` says which calls make sense, and `answers` says what
a position in the answer means. Vox checks both at every call,
including those that `search` makes to itself.

```sh
vox check directory.ml
```

```text
    14  search  contract by Vox
```

That line also says that the search ends. Each half is shorter
than the whole, so `high - low` gets smaller. Vox found that
by itself.

Write `main.ml`.

```ocaml
open Directory

let book =
  Iarray.of_list
    [ { number = 2010; name = "Ada" }; { number = 2042; name = "Grace" };
      { number = 3001; name = "Edsger" }; { number = 4004; name = "Barbara" } ]

let () = List.iter (fun number -> print_endline (caller book number)) [ 3001; 2010; 2500 ]
```

```sh
dir=$(vox build directory.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/directory.cmx" main.ml -o directory &&
./directory
```

```text
Edsger
Ada
Unknown
```

### Search forever

Replace `(middle + 1)` with `middle`, a famous mistake. With one
line left, the search looks at it again and again.

```text
directory.ml:14:1: V110 search with book = [: { number = -1; name =
"\002" } :], number = 1, low = 0, high = 1 never ends, because it calls
itself with the same arguments again.
```

Put it back, and replace `if low = high` with `if low > high`. Now
`vox diagnose directory.ml --run` calls `search` with an empty
list, and the compiled program reads past its end.

### What does Vox know about such a call?

It knows the rule. When Vox checks the body of `search`, it
assumes that the calls inside keep the rule, because they are
closer to the end. Every other function also sees only
the rule. So a function that calls itself needs a rule as soon
as somebody relies on its answer.

```ocaml
let positive a b = a > 0 && b > 0
let shorter (a : int) (b : int) r = 1 <= r && r <= a && r <= b

let rec common a b =
  if a = b then a else if a > b then common (a - b) b else common a (b - a)
[@@vox.requires positive] [@@vox.ensures shorter]

let tile a = if a > 0 then common a 12 <= 12 else true [@@vox.check]
```

Here the sum of the two gets smaller. The arguments can be
integers, Booleans, strings, arrays, lists, options, tuples or
types of your own.
[Two functions can call each other](GUIDE.md#can-two-functions-call-each-other).

[The example](examples/directory/) compares the compiled program
with a scan for 1,034 numbers.

## Can Vox check a function on a list?

A band has an hour. Go through the list of songs and take each
one that still fits. Do the songs really fit, for any list?

Make a directory and write `setlist.ml`.

```ocaml
(* Which songs fit in the show? Take each one that still has room. *)

type song = { title : string; seconds : int }

let rec fits room songs =
  match songs with
  | [] -> room >= 0
  | song :: rest -> 0 <= song.seconds && song.seconds <= room && fits (room - song.seconds) rest

let in_time room (_ : song list) chosen = room < 0 || fits room chosen

let rec choose room songs =
  match songs with
  | [] -> []
  | song :: rest ->
    if 0 <= song.seconds && song.seconds <= room then song :: choose (room - song.seconds) rest
    else choose room rest
[@@vox.ensures in_time]

let show songs = choose 3600 songs

let ends_in_time songs = fits 3600 (show songs) [@@vox.check]
```

`fits` says what we want, one song at a time. `choose` does the
work, and its rule says that the songs it returns fit in the
time that it got.

```sh
vox check setlist.ml
```

```text
    12  choose  contract by Vox
    22  ends_in_time  property by Vox
```

The proof goes through the list in the same way as the
function. The rule holds for the rest of the list, so Vox only has to look
at one more song. The rest is shorter, so this ends.

Write `main.ml`.

```ocaml
open Setlist

let songs =
  [ { title = "Opening"; seconds = 1500 }; { title = "The long one"; seconds = 2400 };
    { title = "Slow dance"; seconds = 1800 }; { title = "Encore"; seconds = 300 } ]

let () = List.iter (fun song -> print_endline song.title) (show songs)
```

```sh
dir=$(vox build setlist.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/setlist.cmx" main.ml -o setlist &&
./setlist
```

```text
Opening
Slow dance
Encore
```

### Forget the time

Replace `choose (room - song.seconds) rest` with
`choose room rest`, so a song takes no time. Then run
`vox diagnose setlist.ml --run`.

```text
choose with room = 1, songs = [{ title = ""; seconds = 1 };
{ title = ""; seconds = 1 }] fails
```

Two songs of a second don't fit in one second. Vox looks for a short list
that shows the mistake, and runs it.

### Sort a list

A rule can use a function that calls itself. `sorted` is one.

```ocaml
let rec sorted l =
  match l with
  | x :: (y :: _ as rest) -> x <= (y : int) && sorted rest
  | _ -> true

let right (x : int) l r =
  not (sorted l)
  || (sorted r
      && (match r with
          | [] -> false
          | z :: _ -> z = x || (match l with [] -> false | y :: _ -> z = y)))

let rec insert (x : int) l =
  match l with
  | [] -> [ x ]
  | y :: rest -> if x <= y then x :: l else y :: insert x rest
[@@vox.ensures right]

let good (_ : int list) r = sorted r

let rec sort l =
  match l with [] -> [] | x :: rest -> insert x (sort rest)
[@@vox.ensures good]
```

The rule of `insert` also says which number comes first.
Without that, Vox can't know that `y` still belongs in
front. When a proof is missing, ask what the function that calls itself has
to say about the rest of the list.

This rule doesn't say that `sort` keeps every number. A
function that returns `[]` would pass too. Read a rule as the
whole promise.

Trees work in the same way. [The example](examples/setlist/)
adds to a search tree, cleans up a list of orders and
compares 46,655 set lists with a loop.

## Can I use the functions of List?

You don't have to write each loop yourself. A shop shows what is
on the shelf and adds up the bill.

Make a directory and write `basket.ml`.

```ocaml
(* What is in the basket, and what does it cost? *)

type item = { name : string; cents : int; stock : int }

let on_shelf item = item.stock > 0
let only_stock (_ : item list) kept = List.for_all on_shelf kept

let available items = List.filter on_shelf items
[@@vox.ensures only_stock]

(* Nobody pays more than this at the till. *)
let limit = 1_000_000
let fair (_ : item list) total = 0 <= total && total <= limit

let bill items =
  List.fold_left
    (fun total item -> if 0 <= item.cents && item.cents <= limit - total then total + item.cents else total)
    0 items
[@@vox.ensures fair]

let names items = items |> available |> List.map (fun item -> item.name)
let average items = match List.length items with 0 -> 0 | n -> bill items / n
```

`only_stock` says that everything that is left is on the
shelf. `fair` says that the bill is never below zero or above the
limit.

```sh
vox check basket.ml
```

```text
     8  available  contract by Vox
    15  bill  contract by Vox
```

Vox reads `List.filter on_shelf items` as the function that it
stands for, which goes through the list item by item. The
proof follows the same steps.

A fold carries a value along. To know that the bill stays fair,
Vox has to know something about the total halfway. It tries simple
rules that hold in a few small baskets, such as `0 <= total`,
and keeps the ones that it can prove. If it doesn't find one that
you need, add `[@@vox.invariant fair]`. The function `fair` takes
the inputs of `bill` and then the total. Vox then proves that it is
true before the first item and after each one.

Write `main.ml`.

```ocaml
open Basket

let basket =
  [ { name = "bread"; cents = 320; stock = 12 }; { name = "figs"; cents = 450; stock = 0 };
    { name = "olives"; cents = 580; stock = 3 } ]

let () =
  List.iter print_endline (names basket);
  Printf.printf "%d cents\n" (bill (available basket))
```

```sh
dir=$(vox build basket.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/basket.cmx" main.ml -o basket &&
./basket
```

```text
bread
olives
900 cents
```

### Forget the limit

Leave out ` && item.cents <= limit - total` and run
`vox diagnose basket.ml --run`. Vox finds a basket with two items
that cost more than an integer can count.

```text
bill with items = [{ name = ""; cents = max_int; stock = 0 };
{ name = ""; cents = 1; stock = 0 }] fails because max_int + 1
wraps to min_int.
```

### What else can I use?

`List.map`, `mapi`, `filter`, `filter_map`, `partition`,
`find_opt`, `assoc_opt`, `nth_opt`, `exists`, `for_all`, `mem`,
`mem_assoc`, `fold_left`, `fold_right`, `rev`, `append`, `concat`,
`flatten`, `concat_map`, `length` and `@`, also after `|>`. So do
`take`, `drop`, `take_while`, `drop_while`, `find_map`, `find_index`,
`filteri`, `remove_assoc`, `fold_left_map`, `split`, `cons`, `is_empty`, `equal`,
`compare_lengths`, `compare_length_with`, `combine`, `map2`,
`rev_map`, `find_all`, `find`, `assoc` and `nth`.
Give them a function by name or write it there.
After `List.find_opt`, Vox knows that the element passed the test.
After `List.length`, it knows that the number isn't
negative.

`List.find`, `assoc` and `nth` raise an exception if there is nothing
to find. Vox knows that a test in front of them is enough:
`if List.exists f l then List.find f l else ...`, `List.mem_assoc`
for `List.assoc`, and the length of the list for `List.nth`.

`Fun.negate`, `Fun.flip` and `Fun.const` can make the function, as in
`List.filter (Fun.negate positive) l`.

`List.combine` and `List.map2` raise an exception if one list is
longer. Test that with `List.compare_lengths a b = 0`. Two equal
numbers from `List.length` aren't enough for Vox, because it allows
for lists that are too long to count.

`List.sort`, `sort_uniq` and `stable_sort` need a comparison that is
plainly an order: `compare` on integers or characters, or on one
part of each element. It can have a name.

```ocaml
let by_price a b = compare a.price b.price
let cheapest items = List.stable_sort by_price items
```

Properties such as "the result is in order" and "nothing got lost"
need no help from you. Neither does "the order doesn't matter".

```ocaml
let same_either_way (a : int list) b =
  List.sort compare (a @ b) = List.sort compare (b @ a)
[@@vox.check]
```

To sort by a part, use `stable_sort`, because
`List.sort` doesn't say what happens to two elements with the same
price.

A function that calls itself can also sit inside another one.

```ocaml
let count_up n =
  let rec go i acc = if i >= n then List.rev acc else go (i + 1) (i :: acc) in
  go 0 []
```

If such a function needs a rule, move it to the top level.
[The example](examples/basket/) tries all of these.

## Can I write a loop?

Yes, with `while`, `for` and references that stay inside the
function. A library finds the place of a book on a sorted shelf.

Make a directory and write `shelves.ml`.

```ocaml
(* Where does a book belong, and how many do we have? *)

let on_shelf shelf (_ : int) place = 0 <= place && place <= Iarray.length (shelf : int iarray)

let place (shelf : int iarray) (book : int) =
  let low = ref 0 and high = ref (Iarray.length shelf) in
  while !low < !high do
    let middle = !low + (!high - !low) / 2 in
    if Iarray.get shelf middle < book then low := middle + 1 else high := middle
  done;
  !low
[@@vox.ensures on_shelf]

let copies (shelf : int iarray) (book : int) =
  let count = ref 0 in
  for i = place shelf book to Iarray.length shelf - 1 do
    if Iarray.get shelf i = book then incr count
  done;
  !count

let newest books =
  let latest = ref 0 in
  List.iter (fun year -> if year > !latest then latest := year) books;
  !latest

(* Two bookends hold each shelf that isn't empty. *)
let paired (_ : int list) full ends = 0 <= full && full <= 1000 && ends = 2 * full

let bookends shelves =
  let full = ref 0 and ends = ref 0 in
  List.iter (fun books -> if books > 0 && !full < 1000 then begin incr full; ends := !ends + 2 end) shelves;
  assert (!ends = 2 * !full);
  !ends
[@@vox.invariant paired]
```

```sh
vox check shelves.ml
```

```text
     5  place  contract by Vox
    14  copies  safety by Vox
    21  newest  no direct claim
    29  bookends  safety by Vox
```

Vox reads a loop as a function that calls itself. The references
that the loop assigns are its arguments, and each round is a
call. So Vox also proves that the loop ends. Here `high - low`
gets smaller in every round.

Nothing here says why `low` and `high` stay on the shelf. Vox finds
that out by itself. It runs `place` on a few small shelves, looks at
the values in each round, and guesses simple rules, such as
`0 <= low` and `high <= Iarray.length shelf`. Then it proves the ones
that hold in every round and forgets the others. A wrong guess
can't become part of a proof.

What if Vox doesn't guess it? Then you say it. In `bookends`
there are always two ends for each full shelf, and
`[@@vox.invariant paired]` says so. The function `paired` takes the
inputs of `bookends` and then the references of the loop, in the
order in which you made them. In a `for` loop the index comes before
them. Vox proves that the invariant holds at the start and after every
round. After the loop, the assertion follows from it.

Vox also knows the range of an index in the loops inside, and every
simple test or definition around a loop. This one is fine as it is.

```ocaml
let seats rows row_length =
  let last = ref 0 in
  if 0 < rows && rows < 100 && 0 < row_length && row_length < 100 then
    for row = 0 to rows - 1 do
      for seat = 0 to row_length - 1 do last := row * 100 + seat done
    done;
  !last
```

The same goes for a function inside another one or in a call of
`List`, as in `if n > 0 then List.map (fun x -> x / n) l else l`.

Write `main.ml`.

```ocaml
open Shelves

let shelf = [: 1922; 1949; 1949; 1961; 1984 :]

let () =
  Printf.printf "1949 goes to place %d\n" (place shelf 1949);
  Printf.printf "%d copies\n" (copies shelf 1949);
  Printf.printf "The newest is from %d\n" (newest [ 1949; 1984; 1922 ]);
  Printf.printf "%d bookends\n" (bookends [ 5; 0; 12 ])
```

```sh
dir=$(vox build shelves.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/shelves.cmx" main.ml -o shelves &&
./shelves
```

```text
1949 goes to place 1
2 copies
The newest is from 1984
4 bookends
```

### Forget one place

Change `low := middle + 1` to `low := middle` and run
`vox check shelves.ml`. With one book left, the loop would go on
forever.

```text
The loop in place needs a proof that it ends. In every round,
make an integer, or the difference or sum of two, smaller or
larger.
```

### What are the limits?

A loop stands in a function that returns a value. Its references can't leave the function
or be assigned in another one inside it. Assign them in statements of their own, and not on the
way to a value. A function has one loop with an invariant. After a loop inside another one, Vox knows nothing
about the references that the inner loop assigned. `List.iter`, `Iarray.iter`,
`Iarray.iteri` and `String.iter` are loops too, if you write the
function right there.

[Can I check the loop I already have?](#can-i-check-the-loop-i-already-have)
has rules for the elements of an array.

## Can I put modules in one file?

Yes. Keep a type and its functions together, and use short names
inside. Make a directory and write `oven.ml`.

```ocaml
(* An oven has a door and a heater, each with its own small module. *)

module Heat = struct
  type t = { degrees : int }

  let hottest = 250
  let safe (_ : int) heat = 0 <= heat.degrees && heat.degrees <= hottest

  let set degrees = { degrees = max 0 (min hottest degrees) }
  [@@vox.ensures safe]
end

module Door = struct
  type t = Open | Closed

  let push = function Open -> Closed | Closed -> Open
end

let ready door (heat : Heat.t) =
  match door with Door.Open -> false | Door.Closed -> heat.degrees >= 180

let fair (_ : int) minutes = 5 <= minutes && minutes <= 30

(* A hotter oven needs less time. *)
let bake degrees =
  let heat = Heat.set degrees in
  30 - heat.degrees / 10
[@@vox.ensures fair]
```

```sh
vox check oven.ml
```

```text
     7  Heat.safe  safety by Vox
     9  Heat.set  contract by Vox
    16  Door.push  no direct claim
    19  ready  no direct claim
    22  fair  safety by Vox
    25  bake  contract by Vox
```

A rule can have a short name too. `[@@vox.ensures safe]` means the
`safe` next to it. Outside the module, call it `Heat.safe`.

`bake` never says why the answer is fair. Vox knows that `Heat.set`
returns something safe, so the oven has at most 250
degrees.

Write `main.ml`.

```ocaml
open Oven

let () =
  let door = Door.push Door.Open in
  if ready door (Heat.set 220) then print_endline "Put it in";
  Printf.printf "%d minutes\n" (bake 220)
```

```sh
dir=$(vox build oven.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/oven.cmx" main.ml -o oven &&
./oven
```

```text
Put it in
8 minutes
```

Another file can use the modules too. Write `oven.mli`, which says
what others may see.

```ocaml
module Heat : sig
  type t = { degrees : int }

  val hottest : int
  val safe : int -> t -> bool
  val set : int -> t [@@vox.ensures safe]
end

val fair : int -> int -> bool
val bake : int -> int [@@vox.ensures fair]
```

Then write `supper.ml`.

```ocaml
open Oven

let share degrees = 100 / (Heat.set degrees).degrees
let warm degrees = Heat.hottest - (Heat.set degrees).degrees
```

```sh
vox check supper.ml --using oven.ml
```

```text
supper.ml:3:21: V110 share with degrees = 0 fails because dividing
100 by zero raises Division_by_zero.
```

The heat is safe at 0 degrees, and `share` divides by it. Change
`share` to `if degrees > 0 then 100 / (Heat.set degrees).degrees else 0`
and check again. Now Vox accepts both files.

### Take away the limit

Change `max 0 (min hottest degrees)` to `max 0 degrees` and run
`vox diagnose oven.ml --run`.

```text
Heat.set with degrees = 251 fails because the result
violates Heat.safe(251, { degrees = 251 }).
```

### What are the limits?

A module can be inside another one, have a signature, be opened or get
another name, as in `module H = Heat`. A functor
has to become a module that is written out. In a `.mli` file, write
the signature of a module out too, with `sig` and `end`. If you write a law in
AnTT, the name there has another dot, as in `law_Heat·set`.
[The example](examples/oven/) tries all of these.

## Can I hide what a type is?

Yes. Write only `type t` in the `.mli` file. Other files can keep such
a value and pass it on, but they can't see what is inside. Make a
directory and write `alarm.ml`.

```ocaml
(* A time of day, in minutes since midnight. *)
type t = int

let real time = 0 <= time && time < 24 * 60

let kept (_ : int) time = real time
let still (_ : t) time = real time
let on_dial (_ : t) hour = 0 <= hour && hour < 24

let at minutes = if real minutes then minutes else 0
let snooze time = (time + 9) mod (24 * 60)
let hour time = time / 60
```

Then write `alarm.mli`.

```ocaml
type t

val real : t -> bool
val kept : int -> t -> bool
val still : t -> t -> bool
val on_dial : t -> int -> bool

val at : int -> t [@@vox.ensures kept]
val snooze : t -> t [@@vox.requires real] [@@vox.ensures still]
val hour : t -> int [@@vox.requires real] [@@vox.ensures on_dial]
```

Another file only gets a time from `Alarm.at` and `Alarm.snooze`.
Write `morning.ml`.

```ocaml
let ring minutes = Alarm.hour (Alarm.snooze (Alarm.snooze (Alarm.at minutes)))

(* How much of the day is left? *)
let share minutes = 100 / (24 - ring minutes)
```

```sh
vox check morning.ml --using alarm.ml
```

```text
     1  ring  safety by Vox
     4  share  safety by Vox
```

`Alarm.hour` needs a real time, and `share` divides by what is left of
the day. The rules in the signature are enough for both.

Write `main.ml`.

```ocaml
let () = Printf.printf "It rings after %d\n" (Morning.ring 415)
```

```sh
dir=$(vox build morning.ml --using alarm.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/alarm.cmx" "$dir/morning.cmx" main.ml -o morning &&
./morning
```

```text
It rings after 7
```

### Take a time from somewhere else

Write `lazy.ml`, which gets its time from the caller.

```ocaml
let ring time = Alarm.hour time
```

```sh
vox check lazy.ml --using alarm.ml
```

```text
ring with time = 1440 fails because the call to Alarm.hour requires
Alarm.real(1440). A type here is abstract, so maybe no program makes
this value. If so, say which values are right with [@@vox.requires].
```

Vox looks behind the type and finds the number 1440. No file outside
`alarm.ml` can write that as a time, and here none can get it from
`Alarm` either. Vox doesn't know that, because nothing in the signature
says that every `t` is real. Write
`if Alarm.real time then Alarm.hour time else 0`, or leave the check to
the caller.

```ocaml
let real time = Alarm.real time
let ring time = Alarm.hour time
[@@vox.requires real]
```

### What are the limits?

`vox diagnose --run` can't run an example with a hidden value.
`type t = private int` works in a signature too, but `(time :> int)`
doesn't. [The example](examples/alarm/) also hides a record, a list and
the type of a module.

## Can two functions call each other?

Yes. A price can come after a coupon, and then it's half
off. One function reads a price in full, and the other one reads it
after a coupon. Make a directory and write `till.ml`.

```ocaml
(* What does the basket cost? [Half] takes half off the next price. *)

type item = Price of int | Half

let most = 10_000
let started total (_ : item list) = 0 <= total && total <= most
let fair (_ : int) (_ : item list) total = 0 <= total && total <= most

let rec full total items =
  match items with
  | [] -> total
  | Price p :: rest -> full (min most (total + max 0 (min most p))) rest
  | Half :: rest -> half total rest
[@@vox.requires started]
[@@vox.ensures fair]

and half total items =
  match items with
  | [] -> total
  | Price p :: rest -> full (min most (total + max 0 (min most p) / 2)) rest
  | Half :: rest -> half total rest
[@@vox.requires started]
[@@vox.ensures fair]

let cost items = full 0 items
```

```sh
vox check till.ml
```

```text
     6  started  safety by Vox
     7  fair  safety by Vox
     9  full  contract by Vox
    17  half  contract by Vox
    25  cost  safety by Vox
```

Vox proves that both always end, because every call
passes on a shorter list. It also proves that every call respects
`started`, whichever function makes it.

Write `main.ml`.

```ocaml
open Till

let () =
  Printf.printf "%d\n" (cost [ Price 300; Half; Price 500; Price 20 ]);
  Printf.printf "%d\n" (cost [ Half; Half; Price 500 ])
```

```sh
dir=$(vox build till.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/till.cmx" main.ml -o till &&
./till
```

```text
570
250
```

### Forget the limit after a coupon

In `half`, change `full (min most (total + max 0 (min most p) / 2)) rest`
to `full (total + max 0 (min most p) / 2) rest` and run
`vox diagnose till.ml --run`.

```text
full with total = 10000, items = [Half; Price 2] fails
because the result violates
fair(10000, [Half; Price 2], 10001).
```

### What are the limits?

If at most one of the functions calls itself, they can have any
types. If more of them do, their arguments and answers need the same
types, and one of them has to name an argument, as in
`let rec f x = match x with`. Functions on types that need each
other are an exception, and can differ. [The example](examples/till/) has more
functions of each kind.

## Can a type have a list of itself?

Yes. A JSON value can be a list of JSON values, or an object with
more of them in its fields. Here is a function that removes every
password before a document goes to a log. Make a directory and write
`redact.ml`.

```ocaml
type key = Name | Email | Password

type json =
  | Null
  | Bool of bool
  | Number of int
  | List of json list
  | Object of (key * json) list

(* Remove every password, however deep it is. *)
let rec redact = function
  | List items -> List (List.map redact items)
  | Object fields -> Object (List.map (fun (key, value) -> if key = Password then key, Null else key, redact value) fields)
  | other -> other

let rec clean = function
  | List items -> List.for_all clean items
  | Object fields -> List.for_all (fun (key, value) -> if key = Password then value = Null else clean value) fields
  | _ -> true

let hidden json = clean (redact json)
[@@vox.check]

let once_is_enough json = redact (redact json) = redact json
[@@vox.check]
```

```sh
vox check redact.ml
```

```text
    11  redact  no direct claim
    16  clean  no direct claim
    21  hidden  property by Vox
    24  once_is_enough  property by Vox
```

`hidden` says that no password is left, however deep the document
is. `once_is_enough` says that a second pass changes nothing. Vox
proves both for every document, and you don't write a proof.

Write `main.ml`.

```ocaml
open Redact

let rec print = function
  | Null -> "null"
  | Bool b -> string_of_bool b
  | Number n -> string_of_int n
  | List items -> "[" ^ String.concat ", " (List.map print items) ^ "]"
  | Object fields -> "{" ^ String.concat ", " (List.map field fields) ^ "}"

and field (key, value) =
  let name = match key with Name -> "name" | Email -> "email" | Password -> "password" in
  Printf.sprintf "\"%s\": %s" name (print value)

let () =
  let user id = Object [ Name, Number id; Password, Number 1234 ] in
  print_endline (print (redact (List [ user 1; Object [ Email, List [ user 2 ] ] ])))
```

```sh
dir=$(vox build redact.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/redact.cmx" main.ml -o redact &&
./redact
```

```text
[{"name": 1, "password": null}, {"email": [{"name": 2, "password": null}]}]
```

### Forget the fields inside a field

In `redact`, change `else key, redact value` to `else key, value` and
run `vox diagnose redact.ml --run`.

```text
Redact.hidden (Redact.Object [(Redact.Name, (Redact.Object [(Redact.Password, (Redact.Object []))]))])
returned false. The property requires true.
```

The password is in an object inside another object. Vox tries small
documents first, then larger ones. When one fails, Vox looks for a
smaller one that fails too.

### What are the limits?

The type can be in a list, an option, a tuple or another type of your
module, but not in an array. Two types can also need each other, as
statements and expressions do. Join them with `and`, and their
functions too. A property can need [another one
first](#can-one-property-help-another), and you can also [count what is
inside](#can-i-count-what-is-in-a-tree). [The example](examples/redact/) has more types like
this one.

## Can one property help another?

Yes. Write the smaller one first. A mail program lets people write
filters, and compiles each one to steps for a small machine with a
stack. Do the steps give the answer that the filter does? Make a
directory and write `filter.ml`.

```ocaml
type mail = { unread : bool; starred : bool }

type filter =
  | Unread
  | Starred
  | Not of filter
  | Both of filter * filter

let rec matches mail = function
  | Unread -> mail.unread
  | Starred -> mail.starred
  | Not f -> not (matches mail f)
  | Both (f, g) -> matches mail f && matches mail g

(* The same filter as steps for a small machine with a stack. *)
type step = Load_unread | Load_starred | Flip | Join

let rec compile = function
  | Unread -> [ Load_unread ]
  | Starred -> [ Load_starred ]
  | Not f -> compile f @ [ Flip ]
  | Both (f, g) -> compile f @ compile g @ [ Join ]

let next mail step stack =
  match step, stack with
  | Load_unread, _ -> mail.unread :: stack
  | Load_starred, _ -> mail.starred :: stack
  | Flip, a :: rest -> not a :: rest
  | Join, a :: b :: rest -> (a && b) :: rest
  | (Flip | Join), _ -> stack

let rec run mail steps stack =
  match steps with
  | [] -> stack
  | step :: rest -> run mail rest (next mail step stack)

(* Two programs, one after the other. *)
let in_turn mail first second stack =
  run mail (first @ second) stack = run mail second (run mail first stack)
[@@vox.check]

let correct mail filter stack =
  run mail (compile filter) stack = matches mail filter :: stack
[@@vox.check]
```

```sh
vox check filter.ml
```

```text
     9  matches  no direct claim
    18  compile  no direct claim
    24  next  no direct claim
    32  run  no direct claim
    38  in_turn  property by Vox
    42  correct  property by Vox
```

`correct` is the one that we want. It says that the steps leave the
answer of the filter on top of the stack, for every filter, mail and
stack. `in_turn` says that two programs can run one after the other.
Vox proves it first, and then uses it in the proof of `correct`.

Write `main.ml`.

```ocaml
open Filter

let () =
  let steps = compile (Both (Unread, Not Starred)) in
  let show mail = match run mail steps [] with [ answer ] -> answer | _ -> assert false in
  Printf.printf "%d steps: %b %b\n" (List.length steps)
    (show { unread = true; starred = false })
    (show { unread = true; starred = true })
```

```sh
dir=$(vox build filter.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/filter.cmx" main.ml -o filter &&
./filter
```

```text
4 steps: true false
```

### Forget a step

In `compile`, change `compile f @ [ Flip ]` to `compile f` and run
`vox diagnose filter.ml --run`.

```text
Filter.correct ({ Filter.unread = true; Filter.starred = false } : Filter.mail)
  (Filter.Not Filter.Starred) [] returned false. The property requires true.
```

### Which property is missing?

Undo that, and take `[@@vox.check]` away from `in_turn`. The compiler is
still right, but Vox can't prove it any more.

```text
filter.ml:43:1: V302 AnTT could not prove correct (Make_mail false false) (Not v₁x₀) [] ≡ true.
```

The case is a filter that starts with `Not`. There the steps are
`compile f @ [ Flip ]`, and nothing says how a program with `@` runs. That
is what `in_turn` adds.

An equation helps most if its left side is the longer one, because
Vox puts the right side in its place. It helps the properties below
it in the file. You don't have to say that `l @ []` is `l`, or that
`(a @ b) @ c` is `a @ (b @ c)`. Vox knows that, and proves it each time.
This works on plain data, also if you compare integers in it, and not
yet for a sum.

A property also helps with a call that has a precondition. Here
`first` only takes a list in order, and `in_order` says that a sorted
list is one.

```ocaml
let rec sorted (l : int list) =
  match l with
  | [] | [ _ ] -> true
  | a :: (b :: _ as rest) -> a <= b && sorted rest

let first (l : int list) = match l with [] -> None | x :: _ -> Some x
[@@vox.requires sorted]

let in_order (l : int list) = sorted (List.sort compare l) [@@vox.check]
let least l = first (List.sort compare l)
```

### Which laws come for free?

Vox also writes the ones about your own lists. A phone shows new mail
with the last one first. Does it matter whether you turn the list around
before you filter it, or after? Write `screen.ml`.

```ocaml
type folder = Inbox | Archive | Trash
type mail = { unread : bool; starred : bool; folder : folder }

(* A phone shows the new mail with the last one first, and says where each one is. *)
let fresh mail = mail.unread && mail.folder <> Trash
let screen mails = List.rev (List.map (fun mail -> mail.folder) (List.filter fresh mails))
let badge mails = List.exists fresh mails

(* A server may turn the list around first. *)
let either_way mails =
  screen mails = List.map (fun mail -> mail.folder) (List.filter fresh (List.rev mails))
[@@vox.check]

(* It may also send the mail in two parts. The later one goes on top. *)
let in_parts first second = screen (first @ second) = screen second @ screen first
[@@vox.check]

let same_badge first second = badge (first @ second) = (badge first || badge second)
[@@vox.check]
```

```text
    10  either_way  property by Vox
    15  in_parts  property by Vox
    18  same_badge  property by Vox
```

There is no helping property here. `List.filter`, `List.map` and
`List.exists` go through a list once, so Vox can say what each of them
does with `a @ b`. It does the same for a function that you write that
way yourself, and a generic one too. Write `badge first` before
`badge second` on both sides. Vox doesn't always find the other order.

In `in_parts`, change `screen second @ screen first` to
`screen first @ screen second` and run `vox diagnose screen.ml --run`.
You get two short lists of mail for which it is wrong.

### Does the fast version do the same?

A function that is easy to read often isn't the one that you want to
run. With a long list, `waiting` can need a lot of stack. `queue` doesn't,
but is it the same function? Write `outbox.ml`.

```ocaml
type mail = { sent : bool; urgent : bool }

(* Easy to read, but each mail needs room on the stack until the last one is done. *)
let rec waiting mails =
  match mails with
  | [] -> []
  | mail :: rest -> if mail.sent then waiting rest else mail :: waiting rest

(* This one doesn't need the stack. It finds the last mail first, so it turns the list around. *)
let queue mails =
  let rec go found mails =
    match mails with
    | [] -> List.rev found
    | mail :: rest -> go (if mail.sent then found else mail :: found) rest in
  go [] mails

let same mails = queue mails = waiting mails [@@vox.check]
let in_parts first second = queue (first @ second) = queue first @ queue second [@@vox.check]

let backward (mails : mail list) = List.fold_left (fun found mail -> mail :: found) [] mails
let there_and_back mails = backward (backward mails) = mails [@@vox.check]
```

```text
    17  same  property by Vox
    18  in_parts  property by Vox
    21  there_and_back  property by Vox
```

You don't have to say what `go` does with the mail that it has found so
far. Vox sees that `go` only puts mail in front of it, and proves that
`go found mails` is `List.rev found @ go [] mails`.

Take out the `List.rev`, and `vox diagnose outbox.ml --run` shows you two
mails that come out in the wrong order.

A function can also carry a truth value along, as in
`go (found || mail.urgent) rest`. Once `found` is true, it stays true.
Vox sees that, and proves that this is the same as `List.exists`. With
`&&` it is the same as `List.for_all`.

[The example](examples/filter/) has laws about lists and numbers too.

## Can a count overflow?

Not if it counts the elements of a list. Each element takes memory,
and there is not nearly enough for `max_int` of them. Vox relies on
that, for `List.length` and for your own functions. Make a directory
and write `box.ml`.

```ocaml
type letter = { unread : bool; pages : int }

let rec size box =
  match box with
  | [] -> 0
  | _ :: rest -> 1 + size rest

let rec unread box =
  match box with
  | [] -> 0
  | letter :: rest -> (if letter.unread then 1 else 0) + unread rest

let rec read_all box =
  match box with
  | [] -> []
  | letter :: rest -> { letter with unread = false } :: read_all rest

let at_most_all box = unread box <= size box [@@vox.check]
let nothing_lost box = size (read_all box) = size box [@@vox.check]
let nothing_left box = unread (read_all box) = 0 [@@vox.check]

let zero_means_none box =
  (unread box = 0) = not (List.exists (fun letter -> letter.unread) box)
[@@vox.check]
```

```sh
vox check box.ml
```

```text
     3  size  safety by Vox
     8  unread  safety by Vox
    13  read_all  safety by Vox
    18  at_most_all  property by Vox
    19  nothing_lost  property by Vox
    20  nothing_left  property by Vox
    22  zero_means_none  property by Vox
```

You don't have to say that a count is never negative. Vox tries that
on small lists, proves it, and uses it for `zero_means_none`.

### Does the order matter?

Not for a count. Add this to `box.ml`.

```ocaml
let new_first box = List.rev box

let same_size box = size (new_first box) = size box [@@vox.check]
let two_boxes a b = unread (a @ b) = unread (b @ a) [@@vox.check]
```

There is no helping property here either. Vox learns laws about each
count, such as "`size (a @ b)` is `size a + size b`", and uses those
that it can prove. It also does so for a count of what `List.filter` or
`List.map` returns. The laws aren't true for a function that stops at
the first letter you have read, and then Vox shows you two boxes for
which the order matters.

You can write such a sum yourself. A few counts can't overflow
together, so Vox accepts a sum of up to four of them, and `size box + 1`.
Not so for all the boxes in a list, because the same box could be there
many times. Say what to do then, for example with
`if n > max_int - size box`.

The depth of a tree can't overflow either, as in
`1 + max (depth left) (depth right)`. The number of its nodes can,
because a tree can have the same part in many places.

### May a function carry the count along?

Yes, if nobody can start it with a large number.

```ocaml
let size box =
  let rec go count box =
    match box with
    | [] -> count
    | _ :: rest -> go (count + 1) rest in
  go 0 box

let unread box = List.fold_left (fun count letter -> if letter then count + 1 else count) 0 box
```

Vox sees that every call from outside starts with a small constant. If
`go` stands on its own at the top of the file, another file could call
`go max_int box`, and Vox shows you that. Move it into `size`, or leave
it out of the `.mli` file.

Such a count is as good as the simple one. You can write the simple one
as well, and show that they agree. What is true of one is then true of
the other.

```ocaml
let rec plain box = match box with [] -> 0 | _ :: rest -> 1 + plain rest

let agrees box = size box = plain box [@@vox.check]
let together a b = size (a @ b) = size a + plain b [@@vox.check]
```

Nobody has to say what `go` does. Vox finds that `go count box` is
`count + go 0 box`, and proves it first.

### What about the largest one?

It works the same way. `dearest` and `top` find the highest price, one
with a loop and one without.

```ocaml
type item = { price : int; sold : bool }

let dearest items = List.fold_left (fun best item -> max best item.price) 0 items
let rec top items = match items with [] -> 0 | item :: rest -> max item.price (top rest)

let same items = dearest items = top items [@@vox.check]
let in_parts a b = dearest (a @ b) = max (dearest a) (dearest b) [@@vox.check]
let any_order items = dearest (List.rev items) = dearest items [@@vox.check]
```

`max` or `min`, your own `if a > b then a else b`, or a loop that
starts with the first element: Vox finds the law for each of them.

### Can I say later what to count?

Yes. Pass the test to the function that counts. Write `parcels.ml`.

```ocaml
type parcel = { weight : int; paid : bool }

let rec count test parcels =
  match parcels with
  | [] -> 0
  | parcel :: rest -> (if test parcel then 1 else 0) + count test rest

let heavier limit parcel = parcel.weight > limit

let heavy limit parcels = count (heavier limit) parcels
let unpaid parcels = count (fun parcel -> not parcel.paid) parcels

let fewer_are_heavier parcels = heavy 20 parcels <= heavy 10 parcels [@@vox.check]
let two_vans test a b = count test (a @ b) = count test a + count test b [@@vox.check]

let paid_or_not parcels =
  unpaid parcels + count (fun parcel -> parcel.paid) parcels = List.length parcels
[@@vox.check]
```

```text
     3  count  safety by Vox
     8  heavier  safety by Vox
    10  heavy  safety by Vox
    11  unpaid  safety by Vox
    13  fewer_are_heavier  property by Vox
    14  two_vans  property by Vox
    16  paid_or_not  property by Vox
count assumes argument 1 is pure, total, deterministic.
two_vans assumes argument 1 is pure, total, deterministic.
```

`two_vans` holds for every test that gives an answer, and the same one
each time. Vox can't look at the tests that other files pass, so it
tells you what it assumes. In `heavy` it knows the test. It proves
`fewer_are_heavier` about `parcel.weight > 20` itself, so it needs to
assume nothing.

Swap the 20 and the 10. Vox finds a parcel that weighs exactly 20.
If it doesn't know the test, it makes one up. For
`count test parcels < 2` you get `test = (fun _ -> true)` and two parcels.

The function that you pass can return a truth value, a color or a
record, but no integers. Nothing would say how large those are.

### Can one function add up several things?

Yes. This one loads parcels into a van that takes 1000 kg, and counts
them on the way. Write `van.ml`.

```ocaml
type van = { parcels : int; weight : int; heaviest : int option }

let limit = 1000

(* Take each parcel that still fits. *)
let load weights =
  let rec go van = function
    | [] -> van
    | w :: rest ->
      if w <= 0 || w > limit - van.weight then go van rest
      else
        let heaviest = match van.heaviest with Some h when h >= w -> h | _ -> w in
        go { parcels = van.parcels + 1; weight = van.weight + w; heaviest = Some heaviest } rest in
  go { parcels = 0; weight = 0; heaviest = None } weights

let never_too_heavy weights = let van = load weights in 0 <= van.weight && van.weight <= limit
[@@vox.check]

let each_weighs_something weights = let van = load weights in van.parcels <= van.weight
[@@vox.check]

let heaviest_fits weights =
  match load weights with
  | { heaviest = Some h; weight; _ } -> 0 < h && h <= weight
  | { heaviest = None; _ } -> true
[@@vox.check]
```

```text
     6  load  safety by Vox
    16  never_too_heavy  property by Vox
    19  each_weighs_something  property by Vox
    22  heaviest_fits  property by Vox
```

You don't have to say what is true of `van` in the middle of the list.
Vox runs `load` on some lists and looks for limits that always hold,
such as `0 <= weight` and `weight <= 1000`. It keeps those that it can
prove. `parcels` needs no limit, because it counts elements of a list.

Now change `w <= 0` to `w < 0`. A parcel can then weigh nothing, and
`vox check van.ml` shows you a list that breaks your rule.

```text
each_weighs_something with weights = [0] fails because the checked property returns false.
```

This also works for a tuple, an option, and `List.fold_left`. The
weight needs the limit. With `van.weight + w` alone, the sum of a long
list could overflow.

### What about a tree?

A tree can use the same part twice. After
`let twice t = Node (t, true, t)`, a tree that is made by 63 calls has
63 nodes in memory, but a function that counts them on every path finds
more than `max_int`. It would run for decades, and Vox still doesn't
prove it. The same goes for a list function that calls itself twice, or
adds 2 for each element. Give such a count a limit.

```ocaml
type tree = Leaf | Node of tree * bool * tree

let limit = 1_000_000
let within (_ : tree) n = 0 <= n && n <= limit

let rec size t =
  match t with
  | Leaf -> 0
  | Node (left, _, right) ->
    let a = size left and b = size right in
    if a + b < limit then a + b + 1 else limit
[@@vox.ensures within]
```

[The example](examples/letters/) has the mail box.

## Can a property have a condition?

Yes. Write it with `if`. We stack boxes, and none may stand on a
smaller one. Make a directory and write `boxes.ml`.

```ocaml
type box = Large | Medium | Small

(* Can [a] be under [b]? *)
let carries a b =
  match a, b with
  | Large, _ | Medium, (Medium | Small) | Small, Small -> true
  | Medium, Large | Small, (Large | Medium) -> false

let rec insert box = function
  | [] -> [ box ]
  | next :: rest -> if carries box next then box :: next :: rest else next :: insert box rest

let rec stack = function
  | [] -> []
  | box :: rest -> insert box (stack rest)

(* Each box carries all that are above it. *)
let bottom box above = List.for_all (fun other -> carries box other) above

let rec safe = function
  | [] -> true
  | box :: above -> bottom box above && safe above

(* What one more box changes. *)
let one_more a box boxes = bottom a (insert box boxes) = (carries a box && bottom a boxes)
[@@vox.check]

let stays_safe box boxes = if safe boxes then safe (insert box boxes) else true
[@@vox.check]

(* So the whole stack is safe, and no box is lost. *)
let always_safe boxes = safe (stack boxes)
[@@vox.check]

let finds a box boxes = List.mem a (insert box boxes) = (a = box || List.mem a boxes)
[@@vox.check]

let same_boxes a boxes = List.mem a (stack boxes) = List.mem a boxes
[@@vox.check]
```

```sh
vox check boxes.ml
```

```text
     4  carries  safety by Vox
     9  insert  safety by Vox
    13  stack  safety by Vox
    18  bottom  safety by Vox
    20  safe  safety by Vox
    25  one_more  property by Vox
    28  stays_safe  property by Vox
    32  always_safe  property by Vox
    35  finds  property by Vox
    38  same_boxes  property by Vox
```

`stays_safe` has a condition. If the stack was safe, it still is with
one more box. The first two properties lead to `always_safe`, which
has no condition. We also need `same_boxes`. A function that always
returns `[]` gives a safe stack, but the boxes are gone.

Write `main.ml`.

```ocaml
open Boxes

let name = function Large -> "large" | Medium -> "medium" | Small -> "small"

let () = print_endline (String.concat " " (List.map name (stack [ Small; Large; Medium; Large ])))
```

```sh
dir=$(vox build boxes.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/boxes.cmx" main.ml -o boxes &&
./boxes
```

```text
large large medium small
```

### Lose a box

In `insert`, change `box :: next :: rest` to `box :: rest` and run
`vox diagnose boxes.ml --run`.

```text
Boxes.finds Boxes.Medium Boxes.Large [Boxes.Medium] returned false.
The property requires true.
```

The stack is still safe. Only the rules about lost boxes notice.

### How do I find the helping properties?

Often you don't have to. Vox knows what to ask about a function that
puts one element into a list. Leave out `one_more`, `stays_safe` and
`finds`, and it still proves `always_safe` and `same_boxes`. It also
works out from `carries` that a large box carries whatever a smaller
one does.

If Vox is stuck, it names the case. Then ask what the proof would say in
words. A new box goes somewhere above the box at the bottom, which now
has to carry the new one as well as all that it carried before. That is
`one_more`.

### Sort records

Real lists hold more than sizes. A support ticket has a number and a
priority, and two tickets with the same priority are still two
tickets. Write `tickets.ml`.

```ocaml
type priority = Urgent | Normal | Low
type ticket = { id : int; priority : priority }

let before a b =
  match a.priority, b.priority with
  | Urgent, _ | Normal, (Normal | Low) | Low, Low -> true
  | Normal, Urgent | Low, (Urgent | Normal) -> false

let rec insert t = function
  | [] -> [ t ]
  | next :: rest -> if before t next then t :: next :: rest else next :: insert t rest

let rec sort = function
  | [] -> []
  | t :: rest -> insert t (sort rest)

(* The rule: each ticket comes before all that follow it. *)
let first t tickets = List.for_all (fun other -> before t other) tickets

let rec sorted = function
  | [] -> true
  | t :: rest -> first t rest && sorted rest

(* What an insertion needs to know. *)
let inserted a t tickets = first a (insert t tickets) = (before a t && first a tickets)
[@@vox.check]

let stays_sorted t tickets = if sorted tickets then sorted (insert t tickets) else true
[@@vox.check]

let in_order tickets = sorted (sort tickets)
[@@vox.check]

(* No ticket is lost, and none is made up. *)
let one a t tickets = List.mem a (insert t tickets) = (a = t || List.mem a tickets)
[@@vox.check]

let same_tickets a tickets = List.mem a (sort tickets) = List.mem a tickets
[@@vox.check]
```

```sh
vox check tickets.ml
```

```text
Both AnTT kernels checked 12 claims without axioms.
```

The tickets come out in order, and none is lost. To see the second
rule work, change `t :: next :: rest` to `t :: rest` and run
`vox diagnose tickets.ml --run`. Vox shows you a list and a new ticket
that takes the place of the one in it.

### Sort by any order

One `sort` is enough for every order if you pass the comparison. Write
`films.ml`.

```ocaml
type film = { id : int; year : int; stars : int }

(* [before a b] says whether [a] can come before [b]. *)
let rec insert before x = function
  | [] -> [ x ]
  | y :: rest -> if before x y then x :: y :: rest else y :: insert before x rest

let rec sort before = function
  | [] -> []
  | x :: rest -> insert before x (sort before rest)

let rec sorted before = function
  | x :: (y :: _ as rest) -> before x y && sorted before rest
  | _ -> true

let older a b = a.year <= b.year
let better a b = a.stars > b.stars || (a.stars = b.stars && older a b)

let by_year films = sort older films
let by_stars films = sort better films

(* For every order: no film gets lost. *)
let one_more before film films = List.length (insert before film films) = 1 + List.length films
[@@vox.check]

let same_length before films = List.length (sort before films) = List.length films
[@@vox.check]

(* For these two: the films end up in this order. *)
let stays_older film films = if sorted older films then sorted older (insert older film films) else true
[@@vox.check]

let oldest_first films = sorted older (by_year films)
[@@vox.check]

let stays_better film films = if sorted better films then sorted better (insert better film films) else true
[@@vox.check]

let best_first films = sorted better (by_stars films)
[@@vox.check]
```

```sh
vox check films.ml
```

```text
Both AnTT kernels checked 20 claims without axioms.
```

`same_length` holds for every `before`, even one that makes no sense.
That films end up sorted can't be true of every `before`. For
`fun _ _ -> false`, no film can come before another. So the last four
properties are about `older` and `better`, whose definitions Vox knows.

To see why the details matter, change `older a b` in `better` to
`a.year < b.year` and run `vox diagnose films.ml --run`.

```text
films.ml:36:31: V110 stays_better with film = { id = 0; year = 0; stars = 0 },
films = [{ id = 0; year = 0; stars = 0 }] fails because the checked property returns false.
```

Now neither of two equal films can come before the other.

You can also pass an operator, as in `sort ( <= ) numbers`, or a function
that still needs its last arguments.

### Walk through two lists together

Merging two calendars takes both lists apart. Each call passes on what is
left of one of them. Write `agenda.ml`.

```ocaml
type event = { start : int; people : int }

(* Two calendars in the order of time become one. *)
let rec merge a b =
  match a, b with
  | [], events | events, [] -> events
  | x :: later_a, y :: later_b ->
    if x.start <= y.start then x :: merge later_a b else y :: merge a later_b

let rec all = function [] -> [] | calendar :: rest -> merge calendar (all rest)

let rec in_order = function
  | x :: (y :: _ as rest) -> x.start <= y.start && in_order rest
  | _ -> true

(* Nothing gets lost, and nothing happens twice. *)
let same_length a b =
  List.length (merge a b) = List.length a + List.length b [@@vox.check]

let same_events (e : event) a b =
  List.mem e (merge a b) = (List.mem e a || List.mem e b) [@@vox.check]

let merged a b =
  not (in_order a && in_order b) || in_order (merge a b) [@@vox.check]

let all_merged calendars =
  not (List.for_all in_order calendars) || in_order (all calendars) [@@vox.check]

(* Are two calendars the same, up to some difference in time? *)
let rec agree near a b =
  match a, b with
  | [], [] -> true
  | x :: a, y :: b -> near x y && agree near a b
  | _ -> false

let same_people a b = a.people = b.people

let agrees_with_itself a = agree same_people a a [@@vox.check]
let either_way a b = agree same_people a b = agree same_people b a [@@vox.check]
let as_long near (a : event list) (b : event list) =
  not (agree near a b) || List.length a = List.length b [@@vox.check]
```

```sh
vox check agenda.ml
```

```text
Both AnTT kernels checked 17 claims without axioms.
```

`merge` ends because one of the calendars gets shorter in every call. The
proof of `merged` follows it: it can use what it proves for
`merge later_a b` and for `merge a later_b`. That carries over to any number
of calendars in `all_merged`.

`agree` takes one event from each list, and stops when either is
empty. Its last case matters. If you write `| [], _ -> true` in the
first line, a calendar agrees with a longer one, but not the other way
round, and `vox diagnose agenda.ml --run` shows an example.

```text
agenda.ml:39:22: V110 either_way with a = [{ start = 0; people = 0 }], b = [] fails because the
checked property returns false. Native call produced false.
```

### Take turns

In `zipper`, the two lists swap places in every call. Neither argument is
always a part of the one before. Write `lanes.ml`.

```ocaml
type car = { plate : int; electric : bool }

(* Two lanes become one, and the cars take turns. *)
let rec zipper left right =
  match left with
  | [] -> right
  | car :: rest -> car :: zipper right rest

let every_car left right =
  List.length (zipper left right) = List.length left + List.length right
[@@vox.check]

let same_cars (car : car) left right =
  List.mem car (zipper left right) = (List.mem car left || List.mem car right)
[@@vox.check]

let electric cars = List.for_all (fun car -> car.electric) cars

let only_electric left right =
  electric (zipper left right) = (electric left && electric right)
[@@vox.check]

(* The digits of a number, the last one first. *)
let rec digits n = if n < 10 then [ n ] else (n mod 10) :: digits (n / 10)

let one_digit_each n =
  n < 0 || List.for_all (fun d -> 0 <= d && d < 10) (digits n) [@@vox.check]
```

```sh
vox check lanes.ml
```

```text
Both AnTT kernels checked 13 claims without axioms.
```

`zipper` ends because the two lanes together get shorter, and `digits`
because `n` gets closer to zero. The five properties are proved along
with the calls: what a property says about `zipper left right`, it also
says about the call inside. You don't have to write
`[@@vox.ensures]` for that.

That works if a property has one call of such a function, and each
argument is a variable of the property.

### Prove a merge sort

A merge sort calls itself on two new lists, and neither is a part of the
one before. It ends because both are shorter. Write `route.ml`, which
sorts letters by house number.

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
  | _ -> let left, right = deal letters in merge (sort left) (sort right)

let rec in_order = function
  | first :: (next :: _ as rest) -> first.house <= next.house && in_order rest
  | _ -> true

let merge_keeps_order a b =
  not (in_order a && in_order b) || in_order (merge a b) [@@vox.check]

let sort_puts_in_order letters = in_order (sort letters) [@@vox.check]

let deal_keeps_all (letters : letter list) =
  let left, right = deal letters in
  List.length left + List.length right = List.length letters
[@@vox.check]

let merge_keeps_all a b =
  List.length (merge a b) = List.length a + List.length b [@@vox.check]

let sort_keeps_all letters =
  List.length (sort letters) = List.length letters [@@vox.check]
```

```sh
vox check route.ml
```

```text
Both AnTT kernels checked 12 claims without axioms.
```

Vox finds out by itself that `deal` returns two lists that are shorter
than a list with at least two letters, and proves it. That is why `sort`
needs the case `[ _ ]`. Without it, `sort` would call itself with the
same letter forever, and Vox shows you that letter.

The properties of `deal` and `merge` come first, because the proofs about
`sort` use them. If `sort` forgets to sort the right pile, Vox shows a
list that comes out in the wrong order.

### Prove a quicksort

A quicksort is short, but the reason why it works isn't. Each step of that
reason is a property of its own here. Write `doors.ml`.

```ocaml
(* The house numbers up to this one, and those after it. *)
let up_to (door : int) doors = List.filter (fun d -> d <= door) doors
let after (door : int) doors = List.filter (fun d -> d > door) doors

let rec sort doors =
  match doors with
  | [] -> []
  | door :: rest -> sort (up_to door rest) @ door :: sort (after door rest)

(* Nothing is lost. *)
let up_to_has (door : int) d doors =
  List.mem d (up_to door doors) = (d <= door && List.mem d doors) [@@vox.check]
let after_has (door : int) d doors =
  List.mem d (after door doors) = (d > door && List.mem d doors) [@@vox.check]
let nothing_lost d doors = List.mem d (sort doors) = List.mem d doors [@@vox.check]

(* The numbers are in order. *)
let rec in_order (doors : int list) =
  match doors with
  | first :: (next :: _ as rest) -> first <= next && in_order rest
  | _ -> true

let none_after (door : int) doors = List.for_all (fun d -> d <= door) doors
let all_after (door : int) doors = List.for_all (fun d -> d > door) doors

let join_in_order (door : int) a b =
  not (in_order a && none_after door a && in_order b && all_after door b)
  || in_order (a @ door :: b)
[@@vox.check]

let sort_ends (door : int) doors =
  not (none_after door doors) || none_after door (sort doors) [@@vox.check]
let sort_starts (door : int) doors =
  not (all_after door doors) || all_after door (sort doors) [@@vox.check]

let sort_in_order doors = in_order (sort doors) [@@vox.check]
```

```sh
vox check doors.ml
```

```text
Both AnTT kernels checked 30 claims without axioms.
```

The list is in order because everything before `door` is smaller. That has to
stay true after the smaller numbers have been sorted, which is what `sort_ends`
says. Vox proves it for shorter lists first, so it can use it for the two calls
inside `sort`.

You don't say how the properties follow from each other. If one is missing, Vox
names the first one that it can't prove without it. A few you can leave out: Vox
finds by itself that a test of `a @ b` is a test of `a` and of `b`, and that
`up_to door` only keeps numbers up to `door`.

`sort_in_order` alone would let a sort lose numbers. That is why there is
`nothing_lost`. It says which numbers are there, but not how often.

Sort the wrong way around, with `sort (after door rest)` first, and run
`vox check doors.ml` again.

```text
doors.ml:36:27: V110 sort_in_order with doors = [1; 0] fails because the
checked property returns false.
```

## Can I prove a search tree?

Yes, with integers in it. A theater keeps the seats that are taken in
a tree, with the smaller numbers on the left. To find one, it looks on
one side only. Make a directory and write `seats.ml`.

```ocaml
type seats = Empty | Seat of seats * int * seats

(* Smaller numbers are on the left. *)
let rec reserve (n : int) = function
  | Empty -> Seat (Empty, n, Empty)
  | Seat (left, m, right) ->
    if n < m then Seat (reserve n left, m, right)
    else if n > m then Seat (left, m, reserve n right)
    else Seat (left, m, right)

(* This looks on one side only, so it relies on the order. *)
let rec taken (n : int) = function
  | Empty -> false
  | Seat (left, m, right) -> if n < m then taken n left else if n > m then taken n right else true

let rec below (n : int) = function
  | Empty -> true
  | Seat (left, m, right) -> m < n && below n left && below n right

let rec above (n : int) = function
  | Empty -> true
  | Seat (left, m, right) -> n < m && above n left && above n right

let rec ordered = function
  | Empty -> true
  | Seat (left, m, right) -> below m left && above m right && ordered left && ordered right

(* What the order needs to know about one more seat. *)
let still_below n m seats = if n < m && below m seats then below m (reserve n seats) else true
[@@vox.check]

let still_above n m seats = if m < n && above m seats then above m (reserve n seats) else true
[@@vox.check]

(* The rules. *)
let stays_ordered n seats = if ordered seats then ordered (reserve n seats) else true
[@@vox.check]

let is_taken n seats = taken n (reserve n seats)
[@@vox.check]

let others_stay n m seats = n = m || taken m (reserve n seats) = taken m seats
[@@vox.check]
```

```sh
vox check seats.ml
```

```text
Both AnTT kernels checked 10 claims without axioms.
```

The last three are the rules that matter. A new seat keeps the order,
can be found, and changes nothing for any other seat. The first two
help with the order.

Write `main.ml`.

```ocaml
let () =
  let seats = List.fold_left (fun seats n -> Seats.reserve n seats) Seats.Empty [ 14; 3; 27; 8 ] in
  List.iter (fun n -> Printf.printf "seat %d %s\n" n (if Seats.taken n seats then "taken" else "free")) [ 8; 9 ]
```

```sh
dir=$(vox build seats.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/seats.cmx" main.ml -o seats &&
./seats
```

```text
seat 8 taken
seat 9 free
```

### Put a seat on the wrong side

In the first branch of `reserve`, write
`Seat (left, m, reserve n right)` and run
`vox diagnose seats.ml --run`.

```text
stays_ordered with n = -1, seats = Seat (Empty, 0, Empty) fails
because the checked property returns false.
```

### Compare neighbors

A sorted list can also be checked by comparing each item with the next
one. Here is a shopping list, sorted by price. Write `prices.ml`.

```ocaml
type item = { price : int; paid : bool }

let rec insert item = function
  | [] -> [ item ]
  | next :: rest -> if item.price <= next.price then item :: next :: rest else next :: insert item rest

let rec sort = function
  | [] -> []
  | item :: rest -> insert item (sort rest)

(* Compare each item with the next one only. *)
let rec sorted = function
  | [] | [ _ ] -> true
  | a :: b :: rest -> a.price <= b.price && sorted (b :: rest)

let stays_sorted item items = if sorted items then sorted (insert item items) else true
[@@vox.check]

let in_order items = sorted (sort items)
[@@vox.check]

let one item new_ items = List.mem item (insert new_ items) = (item = new_ || List.mem item items)
[@@vox.check]

let same_items item items = List.mem item (sort items) = List.mem item items
[@@vox.check]
```

```sh
vox check prices.ml
```

```text
Both AnTT kernels checked 8 claims without axioms.
```

The order needs no helping property here. You can write the rule for
boxes the same way.

## Can I count what is in a tree?

Yes. Think of the badge on a comment thread that shows how many
comments there are, and stops at 99+. Make a directory and write
`thread.ml`.

```ocaml
type comment = { likes : int; replies : comment list }

let most = 100

let fits (_ : comment) n = 1 <= n && n <= most

(* The comment and all replies to it, however deep. It stops at [most]. *)
let rec count comment =
  List.fold_left (fun n reply -> min most (n + count reply)) 1 comment.replies
[@@vox.ensures fits]

(* Like one comment, unless its counter is full. *)
let like comment =
  if comment.likes < max_int then { comment with likes = comment.likes + 1 } else comment
```

```sh
vox check thread.ml
```

```text
     5  fits  safety by Vox
     8  count  contract by Vox
    13  like  safety by Vox
```

`count` adds up the replies, their replies and so on. Vox proves
that the answer is between 1 and 100 for every thread, and that no
sum on the way is too large. It also finds out by itself what stays
true while `List.fold_left` goes through the replies.

Write `main.ml`.

```ocaml
open Thread

let badge comment =
  let n = count comment in
  if n = most then "99+" else string_of_int n

let () =
  let reply = { likes = 0; replies = [] } in
  let thread n = { likes = 3; replies = List.init n (fun _ -> { likes = 1; replies = [ reply ] }) } in
  Printf.printf "%s %s %d\n" (badge (thread 2)) (badge (thread 70)) (like reply).likes
```

```sh
dir=$(vox build thread.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/thread.cmx" main.ml -o thread &&
./thread
```

```text
5 99+ 1
```

### Forget that a counter can be full

Write `like` without its test, as
`let like comment = { comment with likes = comment.likes + 1 }`, and
run `vox diagnose thread.ml --run`.

```text
like with comment = { likes = max_int; replies = [] } fails because
max_int + 1 wraps to min_int.
```

### What does Vox need to see?

Each function has to match on an argument first, or read a field of it.
A call to itself, or to another function of the group, gets a part of
that argument. If the function is on the tree and on its
list, write both with `and`, and give each a rule.

Vox can't compare two such values with `=` in a function that also does
arithmetic. [The example](examples/thread/) has an evaluator, a JSON
value and two types joined with `and`.

## What about a case that can't happen?

OxCaml wants an answer for every case, also for one that you know
can't come up. Raise an exception there. Vox proves that you are
right.

Make a directory and write `rota.ml`.

```ocaml
(* Who opens the shop, and what if nobody does? *)

exception Closed

type person = { name : string; hours : int }

let staffed rota = match rota with [] -> false | _ :: _ -> true

let opener rota = match rota with [] -> raise Closed | person :: _ -> person
[@@vox.requires staffed]

let hours rota = if staffed rota then (opener rota).hours else 0

(* 0 is the first Monday. *)
let shift day =
  if day < 0 then 0
  else match day mod 7 with
    | 0 | 1 | 2 | 3 | 4 -> 8
    | 5 -> 6
    | 6 -> 4
    | _ -> failwith "no such day"
```

```sh
vox check rota.ml
```

```text
     9  opener  contract by Vox
    12  hours  safety by Vox
    15  shift  safety by Vox
```

Nobody opens an empty rota, so `opener` requires one with
somebody on it. Vox checks that at each call. `hours` asks first.
In `shift`, no remainder of 7 is above 6.

Write `main.ml`.

```ocaml
open Rota

let rota = [ { name = "Ines"; hours = 8 }; { name = "Omar"; hours = 6 } ]

let () =
  if staffed rota then print_endline (opener rota).name;
  Printf.printf "%d hours on day 12\n" (shift 12)
```

```sh
dir=$(vox build rota.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/rota.cmx" main.ml -o rota &&
./rota
```

```text
Ines
6 hours on day 12
```

### Count to eight

Change `day mod 7` to `day mod 8` and run
`vox diagnose rota.ml --run`. Now there is a day without a shift.

```text
shift with day = 7 fails because it raises Failure.
Native call produced Failure.
```

You can write `raise`, `raise_notrace`, `failwith`, `invalid_arg`
and `assert false`. `List.hd`, `List.tl` and `Option.get` raise
one by themselves, and Vox proves that they don't. If an exception is a
real answer, return an option or a result instead.

A function can also just check something and return nothing, as in
`let check n = if n < 0 then failwith "negative"`. Write `check a; check b`
in front of a result to use it.

## Can two files share a type?

An account lives in one file and the till that charges it in
another. The till needs the type of the account, its
fields and its functions. Write both the usual way.

Make a directory and start with `account.mli`.

```ocaml
type account = { balance : int; frozen : bool }

val can_pay : int -> account -> bool
val pay : int -> account -> account [@@vox.requires can_pay]
```

The implementation goes in `account.ml`.

```ocaml
type account = { balance : int; frozen : bool }

let can_pay price account =
  not account.frozen && 0 <= price && price <= account.balance

let pay price account = { account with balance = account.balance - price }
```

`pay` never asks whether the price is fair. It requires
`can_pay`, so its callers have to find out.

`till.ml` is a caller.

```ocaml
open Account

(* Nobody gains money or ends up in debt, and a frozen account stays as it is. *)
let fair _price before after =
  after.frozen = before.frozen && after.balance <= before.balance
  && (before.balance < 0 || 0 <= after.balance)
  && (not before.frozen || after = before)

let charge price account =
  if can_pay price account then pay price account else account
[@@vox.ensures fair]
```

`fair` is the till's own rule. It compares two accounts,
the one before and the one after.

Tell Vox which file uses which in `vox.project.json`.

```json
{
  "modules": [
    "account.ml",
    {"file": "till.ml", "using": "account.ml"}
  ]
}
```

```sh
vox check .
```

Vox checks each file on its own. All of the proofs are
automatic. Write `main.ml` and run it.

```ocaml
open Account

let () =
  let show name account =
    let left = Till.charge 30 account in
    Printf.printf "%s has %d left\n" name left.balance in
  show "Ada" { balance = 100; frozen = false };
  show "Ben" { balance = 20; frozen = false };
  show "Cy" { balance = 100; frozen = true }
```

```sh
dir=$(vox build .) &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o accounts &&
./accounts
```

```text
Ada has 70 left
Ben has 20 left
Cy has 100 left
```

### Try to break it

Take `not account.frozen &&` out of `can_pay`. Nothing is
wrong with `account.ml` itself, so it still passes. The
till doesn't. `vox check .` finds a frozen account that
loses its money, and points at `charge` in `till.ml`.

### What does the till see?

The compiled interface of `account.ml`, and the definitions
behind it. A change to the body of `can_pay` means a new
proof for the till. When two files share no type, a
caller relies on the [rule of a function](#which-callers-relied-on-the-price-i-just-changed)
instead, and a private edit leaves its proof alone.

The interface can [hide what a type is](GUIDE.md#can-i-hide-what-a-type-is).
A file with only types, or without any rules, is fine as long as
another file uses it.

[The example](examples/accounts/) also has two libraries
that share a type with each other, and constructors with
the same name in two files.

## Can I fill a private array safely?

A camera calibrates each reading against a black level
from 0 to 255. Anything at or below that level should be
zero. Subtract the level from other readings and clip the
result to 255. The input can contain **any** signed
machine integer.

In a new directory, save the obvious calculation as
`early.ml`.

```ocaml
let level (black : int) raw = max 0 (min 255 (raw - black))
```

```sh
vox check early.ml
vox diagnose --module early.ml --run
```

Expect a failure. Only run the second command on code
you trust. Even a black level of 1 can cause trouble.
Subtract 1 from `min_int` and the result wraps to
`max_int`. Clipping that result makes a black pixel white.

### Compare first, then subtract

Write `film.ml`. The function `develop` fills an ordinary
mutable array. The function `direct` uses an immutable
map. We can check the same promise on both.

```ocaml
let calibrated (black : int) (_ : int iarray) =
  0 <= black && black <= 255

let correct black pixels i value =
  calibrated black pixels && 0 <= i && i < Iarray.length pixels &&
  0 <= value && value <= 255 &&
  let raw = Iarray.get pixels i in
  if raw <= black then value = 0
  else if raw >= black + 255 then value = 255
  else value + black = raw

let allowed (black : int) (_ : int) = 0 <= black && black <= 255
let level black raw =
  if raw <= black then 0 else min 255 (raw - black)
[@@vox.requires allowed]

let develop black pixels =
  let out = Array.make (Iarray.length pixels) 0 in
  for i = 0 to Iarray.length pixels - 1 do
    let raw = Iarray.get pixels i in
    out.(i) <- level black raw
  done;
  Iarray.of_array out
[@@vox.requires calibrated]
[@@vox.ensures_each correct]

let direct black pixels =
  Iarray.map (fun raw -> level black raw) pixels
[@@vox.requires calibrated]
[@@vox.ensures_each correct]
```

The calculation uses `min`. The specification uses the
inverse operation in the middle range. There, adding the
black level back to the returned value must recover the
raw reading. Look at `correct` and find the checks that
protect both additions even when testing an arbitrary
proposed answer.

```sh
vox check film.ml
vox model film.ml --goal develop
```

In `Fill.Verified`, the loop length comes from the same
array as the allocation. The proof considers every
prefix of the loop. After `k` writes, slots below `k`
have their computed values. Later slots still hold the
filler, here 0. The next write changes just slot `k`.
At the end, the immutable copy has a proved answer in
every position. If there are no pixels, no slot is read
or written.

| If you change this | What Vox catches |
| --- | --- |
| Replace `out.(i)` by `out.(0)` | The destination must be the loop index. |
| Skip the assignment when `raw <= black` | This rule needs a write on every path, even for a zero result. |
| Read `pixels (i + 1)` inside the loop | A one-element array is already too short. |
| Replace the stored expression by `min 254 (level black raw)` | A white pixel becomes gray. The result still fits in a byte. |

Try the last edit after `<-` in `develop`.

```sh
vox check film.ml
vox diagnose --module film.ml --run
```

With black level 0 and `[: 255 :]`, the compiled function
returns 254 at slot zero. `correct` returns false. Restore
the original before proceeding.

### What gets published?

Save the public interface as `film.mli`. The caller
supplies a valid calibration. The implementation checks
what each call to the private helper requires.

```ocaml
val calibrated : int -> int iarray -> bool
val correct : int -> int iarray -> int -> int -> bool

val develop : int -> int iarray -> int iarray
  [@@vox.requires calibrated]
  [@@vox.ensures_each correct]

val direct : int -> int iarray -> int iarray
  [@@vox.requires calibrated]
  [@@vox.ensures_each correct]
```

Save this in `main.ml`.

```ocaml
let () =
  let pixels = [: min_int; 0; 1; 2; 128; 256; max_int :] in
  if Film.calibrated 1 pixels then begin
    let values = Film.develop 1 pixels in
    if values <> Film.direct 1 pixels then failwith "different exposures";
    Iarray.to_list values |> List.map string_of_int |> String.concat " " |> print_endline
  end
```

```sh
dir=$(vox build film.ml)
ocamlopt.opt -O3 -I "$dir" "$dir/film.cmx" main.ml -o expose
./expose
```

```text
0 0 0 1 127 255 255
```

You wrote OxCaml throughout. Vox generated the proof
obligations and proofs. The rule assumes ordinary array
allocation and writes, ordered execution, immutable
inputs, a faithful final copy, successful allocation and
no external interruption. You may use an integer or
Boolean literal or parameter as filler. The scratch array
must stay private. You cannot read it early, make an
alias or return the mutable array.

`Iarray.of_array` copies. If a simple `Iarray.map` already
describes your calculation, start there. Checking the
original loop is useful when you are maintaining existing
code.

[Open the camera example](examples/exposure/).

### Is the copy worth it?

If each result depends on one input, start with the
map. It expresses the rule once and returns the
immutable result directly. A private output can be
useful when you already have a loop. You can verify
it before deciding whether to change it.

[Compare 256 rows](benchmarks/programs/EXPOSURE.md).
The loop won eleven of twelve direct comparisons on
the Mac. When eight domains processed different rows,
the map won every pair on the Mac and in the Linux
guest. It allocated about 2 MiB per image. The loop
and its final copy allocated about 4 MiB.

The two results satisfy the same rule for every pixel.
The difference is what each version does to get there.

## Can I write one guard for different arrays?

A probe sends two streams. One contains integer levels.
The other contains Boolean switches. Sometimes a level
arrives before its switch. A missing switch should give
`None`, as should a switch that is off. Return the level
clipped to zero when it is negative and the switch is on.

The test for a legal index only needs the length. You
can write it once.

### Who checks an attribute?

Create `narrow.ml` in an empty directory. Start with
a deliberately narrow type for the test.

```ocaml
let inside (xs : int iarray) i = 0 <= i && i < Iarray.length xs

let enabled (xs : bool iarray) i = Iarray.get xs i
[@@vox.requires inside]
```

```sh
vox check narrow.ml
```

Expect `V301`. OxCaml accepts the function definition.
The attribute names a predicate. Vox checks whether you
could apply it to the actual arguments. Here it needs
`bool iarray -> int -> bool`, and you gave it
`int iarray -> int -> bool`.

Now change just the body of `enabled` to
`inside xs i && Iarray.get xs i` and run the same command.
The compiler sees a real call with the wrong argument
type. Vox reports that type error as `V202`.

### Let OxCaml infer the shared type

Save the following in a separate file, `probe.ml`.

```ocaml
let inside xs i = 0 <= i && i < Iarray.length xs

let reading (xs : int iarray) i =
  max 0 (Iarray.get xs i)
[@@vox.requires inside]

let enabled (xs : bool iarray) i =
  Iarray.get xs i
[@@vox.requires inside]

let some (x : int option) = Option.is_some x
let none (x : int option) = Option.is_none x

let correct levels flags i value =
  if inside levels i && inside flags i && Iarray.get flags i then
    some value && Option.get value = max 0 (Iarray.get levels i)
  else none value

let sample levels flags i =
  if inside levels i && inside flags i && enabled flags i then
    Some (reading levels i)
  else None
[@@vox.ensures correct]
```

```sh
vox check probe.ml
vox model probe.ml --goal reading
vox model probe.ml --goal enabled
```

The inferred type of `inside` is
`'a iarray -> int -> bool`. Each use gets a particular
element type. Look at the argument to `inside` in each
generated AnTT goal.

| Function | Array in OxCaml | Element in AnTT |
| --- | --- | --- |
| `reading` | `int iarray` | `ℤ` |
| `enabled` | `bool iarray` | `Bool` |

Vox uses one definition. The two proofs check different
applications of that definition. The predicate can be
more general than the function that uses it. A predicate
restricted to integers cannot justify a promise about
arbitrary elements. If a type variable appears twice
in the predicate, it must have the same meaning in
both places.

You can call your functions `some` and `none`. The
generated machine module uses separate names for the
standard option constructors. The file you write is
ordinary OxCaml.

### Catch a copied check

In `sample` only, change `inside flags i` to
`inside levels i`. Leave `correct` alone.

```sh
vox check probe.ml
vox diagnose --module probe.ml --run
```

The first command fails with `V110`. The second compiles
and runs the mistake, so only use it on code you trust.
One level and no flags are enough. At index 0 you have
checked the level twice. The call to `enabled` requires a
valid index in the empty array and raises
`Invalid_argument`. Restore `inside flags i`.

### Give the caller the same guarantees

Write `probe.mli`. Keep the inferred type of the shared
predicate, including the type parameter. The helper
names `some` and `none` can stay private.

```ocaml
val inside : 'a iarray -> int -> bool

val reading : int iarray -> int -> int
  [@@vox.requires inside]

val enabled : bool iarray -> int -> bool
  [@@vox.requires inside]

val correct : int iarray -> bool iarray -> int -> int option -> bool
val sample : int iarray -> bool iarray -> int -> int option
  [@@vox.ensures correct]
```

The caller can use `sample` with any two arrays, even
of different lengths. Save this in `main.ml`.

```ocaml
let display flags i =
  match Probe.sample [: -7; 18; 35 :] flags i with
  | Some x -> Printf.printf "level %d\n" x
  | None -> print_endline "unavailable"

let () =
  display [: true; true :] 0;
  display [: true; true :] 1;
  display [: true; false :] 1;
  display [: true :] 2
```

```sh
dir=$(vox build probe.ml)
ocamlopt.opt -O3 -I "$dir" "$dir/probe.cmx" main.ml -o read
./read
```

```text
level 0
level 18
unavailable
unavailable
```

The switch at index 1 is off in the third call. In the last
call the switch for index 2 has yet to arrive. Both
conditions produce the same answer. All seven proofs
come from Vox. Neither AnTT nor Lean runs in this client.

[Open the probe example](examples/probes/).

### Will a faster batch stay faster?

Try the same code with two sets of switches. First
turn every switch on. Then unplug half the panel and
turn on every third switch on the remaining half.
The caller still asks for every reading. What changes?

Every enabled reading makes a `Some`. The other calls
return `None`. With fewer switches the program can
often skip the reading altogether. There is less work
to divide among workers.

[Measure the same 262,144 calls](benchmarks/programs/PROBES.md).
With all switches on, four domains beat the direct
loop in every pair on both machines. With partial
coverage the direct loop usually won. Choose a
workload that resembles the one you expect to serve.
The proof of the result applies to both.

## Can I replace a loop without changing a single pixel?

A photo negative swaps black and white. A byte with value
42 becomes 213. Our input comes from an earlier calculation,
so some values fall outside the byte range. Our old code
turns anything below zero into white and anything above 255
into black. A faster replacement must preserve that behavior
too.

Here are three versions of the conversion. Save them in
`negative.ml` in an empty directory. Start by copying only
the part above `let batch`, through the first
`[@@vox.same_as original]`.

```ocaml
let inverted pixels i value =
  0 <= i && i < Iarray.length pixels &&
  0 <= value && value <= 255 &&
  let raw = Iarray.get pixels i in
  if raw < 0 then value = 255
  else if raw > 255 then value = 0
  else raw + value = 255

let original pixels =
  let out = Array.make (Iarray.length pixels) 0 in
  for i = 0 to Iarray.length pixels - 1 do
    let x = Iarray.get pixels i in
    if x < 0 then out.(i) <- 255
    else if x > 255 then out.(i) <- 0
    else out.(i) <- 255 - x
  done;
  Iarray.of_array out
[@@vox.ensures_each inverted]

let direct pixels =
  Iarray.map (fun x -> 255 - min 255 (max 0 x)) pixels
[@@vox.same_as original]

let batch pool ~jobs ~grain pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> max 0 (255 - max 0 (Iarray.get pixels i)))
[@@vox.same_as original]
```

```sh
vox check negative.ml
vox model negative.ml --goal direct
```

The first check covers three definitions.

1. `inverted` gives a rule for one pixel. Inside the byte
   range, the input and the answer add up to 255.
2. `original` allocates a private array. The proof checks
   each store and the value at each position after the copy.
3. `direct` clamps the input before subtracting. It avoids
   the temporary array. Its rule asks for the same length
   and the same answer as `original` at every position.

For `min_int`, subtracting before clamping could overflow.
Vox checks each intermediate operation. In the model,
`Reference.Equivalent` is the comparison and
`proof_direct` is where a hand proof would go. Leave the
template alone. Vox proves all three claims automatically.

### A gray pixel where white belongs

Replace just the definition of `direct`, including its
attribute, with the following.

```ocaml
let direct pixels =
  Iarray.mapi (fun i x ->
    let y = 255 - min 255 (max 0 x) in
    if i = 1 then min 254 y else y) pixels
[@@vox.same_as original]

```

The replacement still returns a byte. The second pixel
can no longer be white. Ask for the counterexample, and
then run it if you trust the code you just wrote.

```sh
vox check negative.ml
vox diagnose --module negative.ml --run
```

Both commands report a failure. You need at least two
pixels to see it. The first difference is at position 1,
where the map returns 254 and the loop returns 255.
The diagnostic runs both compiled functions. In normal use
`direct` never calls `original`.

### Take the same test to a pool

Restore the map and add `batch` from the full listing.
Each worker computes its own answer. It clamps negative
inputs before subtracting and negative answers afterwards.
Write the promises down in `negative.mli`.

```ocaml
val inverted : int iarray -> int -> int -> bool

val original : int iarray -> int iarray
  [@@vox.ensures_each inverted]

val direct : int iarray -> int iarray
  [@@vox.same_as original]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> int iarray
  [@@vox.same_as original]
```

```sh
vox check negative.ml
```

Now Vox checks four program claims and 24 scheduler claims.
The proof covers every allowed job count and grain. Both
implementations have to agree with the very same loop,
including when the final chunk is short or there is
nothing to do. Equal results leave you free to choose
between them by measurement.

To run the two replacements, save this as `main.ml`.

```ocaml
let () =
  let pixels = [: min_int; 0; 1; 128; 255; max_int :] in
  let result = Negative.direct pixels in
  Aurox.Parallel.with_pool (fun pool ->
    if result <> Negative.batch pool ~jobs:4 ~grain:2 pixels then
      failwith "different negative");
  Iarray.to_list result |> List.map string_of_int |> String.concat " " |> print_endline
```

```sh
dir=$(vox build negative.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/negative.cmx" main.ml -o invert &&
./invert
```

```text
255 255 254 127 0 0
```

The version containing just the loop and the map needs
only `negative.cmx`. Adding the pool brings in the two
Aurox objects. Neither executable needs a prover.

[Open the photo negative example](examples/negative/).

### Which version should I keep?

The three functions give the same answer. That makes
it possible to choose on other grounds. A camera with
little free memory could use the direct map. It saves
one array. If it has to finish each frame before the
next one arrives, measure the time as well.

[Compare the three implementations](benchmarks/programs/NEGATIVE.md).
For 262,144 pixels the map cut allocation from
4,194,320 to 2,097,160 bytes. The original loop won
all twelve timing pairs on the Mac. The Linux guest
split evenly. The pool took longer on both machines.

The map changed the arithmetic as well as the storage.
You can use the proof again to explore another version.
Keep the original as the reference. Time the new
version on the images you actually receive.

## Can two workers fill the same array?

The first character of a word is a non-space at the
start of the text or immediately after a space. Mark
the positions where words begin. Use one input flag for
each character. A true flag means a space.

Suppose a new worker starts at position 256. Should it
mark that position when it sees a letter? It has to look
at position 255. Another worker can be reading that same
input. Both workers can do that safely. A write needs
one owner.

Save this as `words.ml` in a fresh directory.

```ocaml
let begins blank i flag =
  0 <= i && i < Iarray.length blank &&
  flag = (not (Iarray.get blank i) &&
          (i = 0 || Iarray.get blank (i - 1)))

let mark pool blank =
  let out = Array.make (Iarray.length blank) false in
  let _ =
    Aurox.Scheduler.map ~pool ~jobs:8 ~grain:256 (Iarray.length blank)
      (fun lo hi ->
        for i = lo to hi - 1 do
          if Iarray.get blank i then out.(i) <- false
          else if i = 0 then out.(i) <- true
          else out.(i) <- Iarray.get blank (i - 1)
        done)
  in
  Iarray.of_array out
[@@vox.ensures_each begins]

let direct blank =
  Iarray.mapi (fun i space ->
    not space && (i = 0 || Iarray.get blank (i - 1))) blank
[@@vox.ensures_each begins]

let per_item pool blank =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length blank)
    (fun i -> not (Iarray.get blank i) &&
              (i = 0 || Iarray.get blank (i - 1)))
[@@vox.ensures_each begins]
```

### Follow the boundary through the code

`mark` starts with a private output array. The scheduler
divides the input into consecutive ranges. A worker
receives `lo`, the first position it owns, and `hi`, the
position just beyond its last one. OxCaml includes both
ends of a `for` loop, so the worker stops at `hi - 1`.

For 515 characters, a grain of 256 gives three calls.
The scheduler can run them in any order.

| Worker range | May read from the input | Writes to the output |
| --- | --- | --- |
| `[0, 256)` | 0 through 255 | 0 through 255 |
| `[256, 512)` | 255 through 511 | 256 through 511 |
| `[512, 515)` | 511 through 514 | 512 through 514 |

These are three pieces of work. The number of domains
available to do them is a separate choice. With no
characters there are no pieces.

Each branch writes exactly once at `i`. The expression
on the right can read immutable inputs. It cannot read
a partly filled output. `let _ =` discards the array of
unit replies from `map`. The call only returns after
the workers finish. Now `Iarray.of_array` copies the
completed result.

```sh
vox check words.ml
vox model words.ml --goal mark
```

The rule `begins` says which bit belongs at each live
position. Both AnTT kernels check all four program
claims and 30 scheduler claims. Look for
`Parallel.Slices` in the goal. The proof establishes
three facts for every permitted execution.

1. All writes land inside the array.
2. Every position has exactly one write, even when
   two workers finish at the same time.
3. The final value is the one computed for that position,
   whatever the initial contents and the order of stores.

Vox checks the shapes of the loops and their calls against
the compiler's bindings. It assumes normal allocation,
an active pool on its coordinator and an execution in
which workers finish. It relies on the runtime to preserve
writes to distinct slots and to make them visible at
the join. You can see those assumptions in the model.
Vox supplies all the proofs for this file.

### Try crossing the line

Change only the loop header to `for i = lo to hi do`.

```sh
vox check words.ml
```

This fails with `V201`. The first worker would overwrite a
slot owned by the second. The last would try to write past
the end. Restore the header and delete the `else` branches
instead. A word might get no marker at all. The reader
requires a write on every branch even when you think the
initial value is the right answer.

Restore the file. To make a smaller test, change the grain
of `mark` to 1 and replace its last branch with
`else out.(i) <- true`. All the writes are still disjoint.

```sh
vox check words.ml
vox diagnose --module words.ml --run
```

This time the proof fails with `V110`. Two consecutive
non-spaces form one word. At index 1 the second worker
marks a second word. Vox reports the first wrong slot and
the range that owns it. Use the second command only with
trusted code. It runs the actual worker and tests its
answer against `begins`.

### Link the scheduler you checked

Restore the original code. Save its public interface
as `words.mli`.

```ocaml
val begins : bool iarray -> int -> bool -> bool

val mark : Aurox.Parallel.pool -> bool iarray -> bool iarray
  [@@vox.ensures_each begins]

val direct : bool iarray -> bool iarray
  [@@vox.ensures_each begins]

val per_item : Aurox.Parallel.pool -> bool iarray -> bool iarray
  [@@vox.ensures_each begins]
```

Save the caller in `main.ml`. It prints the zero-based
starting positions of the three words.

```ocaml
let () =
  let text = "one two   three" in
  let blank = Iarray.init (String.length text) (fun i -> text.[i] = ' ') in
  Aurox.Parallel.with_pool (fun pool ->
    let marks = Words.mark pool blank in
    Iarray.iteri (fun i start -> if start then Printf.printf "%d\n" i) marks)
```

```sh
dir=$(vox build words.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/aurox__Scheduler.cmx" "$dir/words.cmx" main.ml -o words &&
./words
```

```text
0
4
10
```

The extra scheduler object implements the partition. The
other two functions show alternatives. `direct` uses a
single immutable map. `per_item` lets the pool return each
individual answer. All three use the same predicate.

### Choose the worker to check

In VS Code, click **Vox: Verify direct**. Now verify
`per_item` and `mark`. In a terminal, try the same
three checks.

```sh
vox check words.ml --only direct
vox check words.ml --only per_item
vox check words.ml --only mark
```

Each proof includes the predicate and just one
implementation. The first needs no scheduler theorem.
The second uses the pool. The third needs the extra
proof of the partition. The native object still contains
all three functions, so linking it requires the same
three Aurox objects in each case. Choose the whole
file when you want proofs for all three versions.

[Open the word example](examples/words/).

### How much work is there per character?

Each worker needs at most two input characters to decide
whether a word starts here. Giving it a range to fill
does save time compared with collecting individual
flags at two domains. It still costs more than doing
this small job directly.

[Compare the word boundary scans](benchmarks/programs/WORDS.md).
For 262,144 characters the direct map took about
3 ms per batch and allocated one 2 MiB result. Every
run with two, four or eight domains took longer on
both systems. Those runs allocated about 4 MiB each.

Keep the direct map for this input. If the rule grows
more expensive, use the same predicate to check another
implementation. Time the whole batch, including the
copy that makes the answer immutable.

## What if both settings are wrong?

A monitoring program receives a batch of temperatures and
a limit. Mark each reading above the limit. The operator
can choose how many domains to use and how many readings
to put in each range. Should changing the grain change
which readings trigger the alarm?

For a positive grain and a positive job count, each
reading has just one answer. For invalid settings, even an
empty batch can raise an exception. The first check that
fails depends on which function you call.

| Requested jobs | Grain | `Scheduler.map` checks | `Parallel.init` checks |
| --- | --- | --- | --- |
| 4 | 2 | Both pass | Both pass |
| 0 | 2 | Jobs fail | Jobs fail |
| 4 | 0 | Grain fails | Grain fails |
| 0 | 0 | Grain fails first | Jobs fail first |

The range scheduler counts the ranges using the grain.
Then it asks the initializer for that many unit results,
one per range. A direct call to the initializer checks
the number of jobs before it counts the chunks.

### Give the caller a choice

In a new directory, save `heat.ml`. Use `(limit : int)`
so that `>` compares integers. Otherwise OCaml can infer
a polymorphic comparison, which this proof rule cannot use.

```ocaml
let marked (limit : int) values i hot =
  0 <= i && i < Iarray.length values &&
  hot = (Iarray.get values i > limit)

let scan pool ~jobs ~grain (limit : int) values =
  let mask = Array.make (Iarray.length values) false in
  let _ =
    Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length values)
      (fun lo hi ->
        for i = lo to hi - 1 do
          mask.(i) <- Iarray.get values i > limit
        done)
  in
  Iarray.of_array mask
[@@vox.ensures_each marked]

let fixed pool (limit : int) values =
  let mask = Array.make (Iarray.length values) false in
  let _ =
    Aurox.Scheduler.map ~pool ~jobs:8 ~grain:256 (Iarray.length values)
      (fun lo hi ->
        for i = lo to hi - 1 do
          mask.(i) <- Iarray.get values i > limit
        done)
  in
  Iarray.of_array mask
[@@vox.ensures_each marked]

let tiles ~grain (limit : int) values =
  let mask = Array.make (Iarray.length values) false in
  let _ =
    Aurox.Scheduler.map ~jobs:4 ~grain (Iarray.length values)
      (fun lo hi ->
        for i = lo to hi - 1 do
          mask.(i) <- Iarray.get values i > limit
        done)
  in
  Iarray.of_array mask
[@@vox.ensures_each marked]

let items ~jobs ~grain (limit : int) values =
  Aurox.Parallel.init ~jobs ~grain (Iarray.length values)
    (fun i -> Iarray.get values i > limit)
[@@vox.ensures_each marked]

let direct (limit : int) values =
  Iarray.map (fun x -> x > limit) values
[@@vox.ensures_each marked]
```

The rule `marked` talks about readings. It never sees a
worker count. Start with `scan`. A reading exactly at the
limit should get `false`. Each iteration stores a Boolean
at its own index. The remaining functions give you four
ways to compare the result.

| Function | Who chooses the schedule? | What returns the array? |
| --- | --- | --- |
| `scan` | The caller supplies both settings | A copy after the pool finishes |
| `fixed` | The function requests eight domains and a grain of 256 | A copy after the pool finishes |
| `tiles` | The caller supplies the grain | A copy after the ranges finish |
| `items` | The caller supplies both settings | The parallel initializer |
| `direct` | There is no scheduler | An immutable map |

```sh
vox check heat.ml
vox model heat.ml --goal scan
```

Look for `Parallel.AllSlices`. Vox writes the goal in
AnTT and proves it automatically. It covers the two ways
to reject a setting and the writes for every positive pair.
The proof uses the same array predicate when both settings
are fixed. As with the word markers, the argument assumes
successful allocation. The private array is created before
the call to the scheduler.

A labelled input belongs to its own setting. Change only
the call in `scan` to pass `~jobs:grain ~grain:jobs`.
Both arguments are still integers. Vox reports `V201`
because the caller's choice no longer reaches the right
label. Restore the original call. Try changing the store
in `tiles` to read `Iarray.get values (i + 1)`.

```sh
vox diagnose --module heat.ml --run
```

Use this command with trusted code. The witness for
`tiles` supplies only `~grain`. The four requested jobs
are already in the function. On a one-element input,
the first worker tries to read position 1. No output
is published.

### Run the empty batch

Restore the original program. Save its public interface
as `heat.mli`.

```ocaml
val marked : int -> int iarray -> int -> bool -> bool

val scan : Aurox.Parallel.pool -> jobs:int -> grain:int -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val fixed : Aurox.Parallel.pool -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val tiles : grain:int -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val items : jobs:int -> grain:int -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val direct : int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]
```

Save the following as `main.ml`. The first call checks
five readings. The next two calls pass zero for both
settings on an empty array.

```ocaml
let show flags =
  Iarray.iteri (fun i hot -> if hot then Printf.printf "%d\n" i) flags

let empty label run =
  match run ~jobs:0 ~grain:0 25 [: :] with
  | exception Invalid_argument message -> Printf.printf "%s %s\n" label message
  | _ -> failwith "expected a rejected setting"

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let readings = [: 17; 26; 25; 34; 22 :] in
    show (Heat.scan pool ~jobs:4 ~grain:2 25 readings);
    empty "scan" (Heat.scan pool);
    empty "items" Heat.items)
```

```sh
dir=$(vox build heat.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/aurox__Scheduler.cmx" "$dir/heat.cmx" main.ml -o heat &&
./heat
```

```text
1
3
scan invalid parallel range
items invalid parallelism
```

The native program prints the two hot positions and
the messages that came from the library. The proof
distinguishes which argument was rejected. It makes
no promise about the spelling of these messages.

[Open the temperature example](examples/heat/).

### Should the caller choose the grain?

If the caller knows the typical input size, let it
choose. In the [temperature scan](benchmarks/programs/HEAT.md),
giving the loop its settings through arguments cost
the same amount of memory as writing the numbers in
the function. With either two or four domains the
paired median times were within 1% on both hosts.

For this particular mask, keep the direct map. A worker
only compares a temperature with a threshold. Making
a private array and copying the flags into an immutable
answer cost more than splitting that work saved.

Both versions use the same predicate. With the settings
exposed, also test the invalid calls. An empty array
alone will not prevent the scheduler from rejecting
an invalid argument.

## Can I split a loop without changing the answer?

Suppose you already trust a short loop. It looks at a
signal and marks each reading that exceeds the previous
one. You want to divide the work across domains. The
first thing to keep is the old loop. Vox can use it as
the specification for its replacement.

Try seven readings with two readings in each range.

| Position | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Reading | 5 | 7 | 7 | 2 | 4 | 9 | 6 |
| Range | A | A | B | B | C | C | D |
| Rose | No | Yes | No | No | Yes | Yes | No |

Look at position 4. It starts a new range. Its predecessor
is the 2 at position 3. Resetting the comparison at each
boundary loses a rise. A worker may read across the
boundary because the input is immutable. It has to keep
every write inside its own range.

### Give each replacement a reference

In a new directory, save `edges.ml`. The first function
uses `Iarray.mapi`. At position zero, `&&` skips the
read of the previous element.

```ocaml
let direct (xs : int iarray) =
  Iarray.mapi (fun i x -> i > 0 && x > Iarray.get xs (i - 1)) xs

let serial (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  for i = 0 to Iarray.length xs - 1 do
    if i = 0 then out.(i) <- false
    else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
  done;
  Iarray.of_array out
[@@vox.same_as direct]

let fresh (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun lo hi ->
      for i = lo to hi - 1 do
        if i = 0 then out.(i) <- false
        else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
      done) in
  Iarray.of_array out
[@@vox.same_as direct]

let reuse pool ~jobs ~grain (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length xs)
    (fun lo hi ->
      for i = lo to hi - 1 do
        if i = 0 then out.(i) <- false
        else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
      done) in
  Iarray.of_array out
[@@vox.same_as serial]
```

Each attribute names an earlier function. Read
`[@@vox.same_as direct]` as a promise about the length
and **every answer**. The promise also requires the reads
and arithmetic to work. Changing the filler in `Array.make`
is harmless here because the proof establishes that
every position receives its answer before the copy.

```sh
vox check edges.ml
vox model edges.ml --goal reuse
```

Vox generates AnTT for four functions. You can check all
of them without writing a proof.

| Function | What Vox checks |
| --- | --- |
| `direct` | The map is safe, even on the empty input. |
| `serial` | The copy after the loop has the same length and flags as `direct`. |
| `fresh` | Fresh workers write each flag once and agree with `direct`. |
| `reuse` | With positive settings the pooled workers agree with `serial`. Invalid settings follow the scheduler's checks. |

In the last goal, `Reference.AllSlices` includes those
checks. `Reference.agrees` compares the answer at a single
position with the one that `serial` would write. The
two comparisons with `serial` let us conclude that the
pooled version agrees with the first map as well. The
attribute adds no call to the reference at run time.

### See a missing rise

In `fresh` alone, replace `~grain:256` with `~grain:3`.
Change its test to `if i = 0 || i = 3 then`. This
incorrectly treats the start of the second range as
the start of the whole signal.

```sh
vox diagnose --module edges.ml
vox diagnose --module edges.ml --run
```

Both commands report a difference. The second command
also runs the two functions on a witness. Run it only
on code you trust.

```text
[: 0; 0; -1; 0 :]
```

Position 3 belongs to the short final range `[3, 4)`.
The signal rose from −1 to 0. The worker says `false`
and the original says `true`. The proof search may find
a disagreement later than the first one. Native replay
checks the complete outputs and gives the first difference
and its own range.

Restore `fresh`. As a second experiment, change `<` to
`<=` in `reuse`. Run the diagnostic again. The two equal
readings `[: 0; 0 :]` expose the mistake. This time the
reference is `serial`. The pool and settings belong only
to the replacement.

### Use the checked object

Restore the correct function and save the public
signature as `edges.mli`. A caller reading this signature
can see which comparison was proved for each entry.

```ocaml
val direct : int iarray -> bool iarray

val serial : int iarray -> bool iarray
  [@@vox.same_as direct]

val fresh : int iarray -> bool iarray
  [@@vox.same_as direct]

val reuse : Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> bool iarray
  [@@vox.same_as serial]
```

Save the following as `main.ml`. The caller chooses to
run just one of the four functions.

```ocaml
let () =
  let signal = [: 5; 7; 7; 2; 4; 9; 6 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let rises = Edges.reuse pool ~jobs:4 ~grain:2 signal in
    Iarray.iteri (fun i up -> if up then Printf.printf "%d\n" i) rises)
```

```sh
dir=$(vox build edges.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/aurox__Scheduler.cmx" "$dir/edges.cmx" main.ml -o signal &&
./signal
```

```text
1
4
5
```

The rise at the start of the third range is there.
[Open the example](examples/edges/) to try other
partitions or see the one-position handwritten proof.

### Is a pool enough to make this loop faster?

For [this signal](benchmarks/programs/EDGES.md), keep
the ordinary map. Its one output takes about 2 MiB.
The private array and the immutable copy together
take about 4 MiB. When all you need is one comparison
per reading, even the pooled loop spends more time
than its sequential reference at two, four and eight
domains on both systems.

The proof is useful either way. You can leave the
direct version in service and try a different split
with the same `[@@vox.same_as direct]` requirement.
Each worker may read the previous immutable reading
across a boundary. Only the worker responsible for
the current position may write its flag.

## Which request was slow first?

A service has a budget of 50 milliseconds per request.
The operations team wants to investigate the **first**
request that exceeded it. The slowest request can be a
different one.

| Request | 0 | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- | --- |
| Milliseconds | 12 | 50 | 51 | 80 | 51 |
| Over 50 | No | No | Yes | Yes | Yes |

The answer is `Some 2`. On a budget of 80, the answer
is `None`. Request 3 took exactly 80 milliseconds and
that meets the budget.

### Write a search and its rule

Save this file as `timings.ml` in a new directory.

```ocaml
let too_slow budget (times : int iarray) i =
  0 <= i && i < Iarray.length times && Iarray.get times i > budget

let slow (budget : int) (times : int iarray) =
  Iarray.find_index (fun ms -> ms > budget) times
[@@vox.first too_slow]

let negative ms = ms < 0

let clock_error (times : int iarray) =
  Iarray.find_index negative times

let missing (times : int option iarray) =
  Iarray.find_index (fun t -> Option.is_none t) times
```

Look at `clock_error` first. It passes the named
function `negative` to `Iarray.find_index`. Vox knows
what that standard operation does. You get a first-match
claim even without a contract. The test in `missing`
looks at an option. A recorded zero and a missing
measurement give different answers.

For `slow` we want to say more about the **choice of
test**. A call using `>=` would still be a safe search.
The rule `too_slow` has the arguments of `slow`, followed
by a position. It returns a Boolean. Write it first and
name it with `[@@vox.first too_slow]`.

The guard makes the rule safe to call even with an
invalid position. The implementation reads just the
duration passed to it by the standard library.

```sh
vox check timings.ml
vox model timings.ml --goal slow
```

Look for `Search.Verified` in the generated AnTT. For
any input including the empty array, it establishes
the following facts.

- `Some i` means `i` is in bounds. The rule holds at
  `i` and fails at every earlier position.
- `None` means the rule fails at every position.

Vox proves a local fact at an arbitrary valid index.
The callback and your rule are safe and give the same
Boolean. A library proof connects that fact to the
first answer. You write no induction and no AnTT.

### Try a request exactly on budget

In `slow` change `ms > budget` to `ms >= budget`.
Keep the original rule.

```sh
vox diagnose --module timings.ml
vox diagnose --module timings.ml --run
```

The first command finds an input without executing the
program. A budget of zero and the single duration
`[: 0 :]` are enough. The modified search returns
`Some 0`. Checking the rule at every position gives
`None`. With trusted code, the second command runs the
actual function and independently scans the same array
using `too_slow`.

The automatic proof tries the two tests at every valid
index. A search can stop before it reaches a position
where they differ. When Vox cannot reproduce a failure
from the beginning it leaves a proof open. A proof
obligation at one index alone is insufficient evidence
of an incorrect first answer.

### Use the position

Restore `ms > budget`. Save this interface as
`timings.mli`. The criterion is part of the public
contract.

```ocaml
val too_slow : int -> int iarray -> int -> bool

val slow : int -> int iarray -> int option
  [@@vox.first too_slow]

val negative : int -> bool
val clock_error : int iarray -> int option
val missing : int option iarray -> int option
```

Put the following ordinary caller in `main.ml`.

```ocaml
let report label = function
  | None -> Printf.printf "%s none\n" label
  | Some i -> Printf.printf "%s at %d\n" label i

let () =
  let times = [: 12; 50; 51; 80; 51 :] in
  report "over 50" (Timings.slow 50 times);
  report "over 80" (Timings.slow 80 times);
  report "clock error" (Timings.clock_error [: 1; -3; -4 :]);
  report "missing" (Timings.missing [: Some 0; Some 3; None; None :])
```

```sh
dir=$(vox build timings.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/timings.cmx" main.ml -o requests &&
./requests
```

```text
over 50 at 2
over 80 none
clock error at 1
missing at 2
```

The checked module uses just the standard library.
The caller formats the results and sits outside the
proof. Vox currently accepts a search returned directly
by its function. Calling that function inside another
checked expression requires a separate rule.

[Try the latency example](examples/latency/).

### How much work is there in a search?

Suppose every history has 1,024 readings. A search
can still finish after one comparison. In the
[latency experiment](benchmarks/programs/LATENCY.md)
the first slow reading was among the first eight in
one batch. Searching the histories directly beat
every choice of two or more domains on both systems.

In the second batch every search had to reach the end.
Eight domains on the Mac got through those histories
5.67× as fast as the direct loop. In the guest, four
domains did best at 2.91×. The search, contract and
compiled object stayed the same. Before deciding to
use a pool, check how far your searches usually go.

## Which offer should I take?

You want to accept the first affordable offer in a queue.
Your budget is 30. A negative price marks an invalid quote.

| Position | 0 | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- | --- |
| Price | 40 | −1 | 30 | 10 | 30 |
| Affordable | No | No | Yes | Yes | Yes |

The person charging the account needs **30**. The
person looking up the supplier needs **2**. The two
questions share the same rule. The cheaper quote at
position 3 arrived too late.

### Return a value or a position

Save this code as `quotes.ml` in an empty directory.

```ocaml
let funded (budget : int) (_ : int iarray) = 0 <= budget

let affordable (budget : int) (prices : int iarray) i =
  0 <= i && i < Iarray.length prices &&
  let p = Iarray.get prices i in 0 <= p && p <= budget

let price (budget : int) (prices : int iarray) =
  Iarray.find_opt (fun p -> p >= 0 && budget >= p) prices
[@@vox.requires funded]
[@@vox.first affordable]

let position (budget : int) (prices : int iarray) =
  Iarray.find_index (fun p -> p >= 0 && budget >= p) prices
[@@vox.requires funded]
[@@vox.first affordable]

let withdrawn (prices : int option iarray) =
  Iarray.find_opt (fun x -> Option.is_none x) prices
```

`price` uses the standard `Iarray.find_opt` and
`position` uses `Iarray.find_index`. Each has the same
two annotations.

- `funded` states what a caller must supply. A zero
  budget makes sense. A negative budget does not.
- `affordable` says whether to accept the offer at one
  position. That last argument is an index even when
  the function returns a price.

```sh
vox check quotes.ml
vox model quotes.ml --goal price
```

Vox checks five claims. The generated AnTT for the price
uses `Found.Verified`. It identifies the first eligible
position, rules out any earlier one and proves that the
returned amount comes from that position in the original
array. For an empty queue, or one with no affordable
price, both functions return `None`. Even repeated prices have a well-defined
first position.

The generated model uses an index to express the
guarantee. The native program calls `Iarray.find_opt`
directly. A caller asking for a price can use the result
without reading the array again.

### Lose the exact fit

In `price` change `budget >= p` to `budget > p`.
Keep the original rule and leave `position` alone.

```sh
vox diagnose --module quotes.ml
vox diagnose --module quotes.ml --run
```

Vox can demonstrate the error with a budget of zero
and one free offer. The changed function returns
`None`. A scan using the rule returns `Some 0`.
The second command executes the native code, so use
it only with code you trust. It checks the function's
answer against a fresh scan using `affordable`.

When two positions hold the same price, a mistake
about the chosen position can be invisible in the
returned value. Vox can still ask for a stronger
local proof. It reports a wrong value only when it
can show two different answers on the same input.

### Distinguish a missing quote from an empty search

The last function, `withdrawn`, illustrates what happens
when the array already contains optional prices. It looks
for a missing price.

| Input | Result | Meaning |
| --- | --- | --- |
| `[: :]` | `None` | No offers arrived. |
| `[: Some 40 :]` | `None` | All the prices are present. |
| `[: Some 40; None :]` | `Some None` | An offer arrived and its price is missing. |

The outer option records the success of the search.
The inner one is exactly what was stored. If you need
to identify the withdrawn offer, ask for its position
instead.

Restore `budget >= p`. Save the public interface as
`quotes.mli`.

```ocaml
val funded : int -> int iarray -> bool
val affordable : int -> int iarray -> int -> bool

val price : int -> int iarray -> int option
  [@@vox.requires funded]
  [@@vox.first affordable]

val position : int -> int iarray -> int option
  [@@vox.requires funded]
  [@@vox.first affordable]

val withdrawn : int option iarray -> int option option
```

Use this caller in `main.ml`.

```ocaml
let () =
  let prices = [: 40; -1; 30; 10; 30 :] in
  let print label = function
    | None -> Printf.printf "%s none\n" label
    | Some n -> Printf.printf "%s %d\n" label n in
  print "position" (Quotes.position 30 prices);
  print "price" (Quotes.price 30 prices);
  print "under 10" (Quotes.price 9 prices);
  match Quotes.withdrawn [: Some 40; None :] with
  | Some None -> print_endline "found a withdrawal"
  | _ -> failwith "expected a withdrawn quote"
```

```sh
dir=$(vox build quotes.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/quotes.cmx" main.ml -o offers &&
./offers
```

```text
position 2
price 30
under 10 none
found a withdrawal
```

Only the functions in `quotes.ml` have been checked.
This caller chooses valid budgets and prints the
answers. [Try the offers example](examples/offers/).

### Should I return the offer or its position?

If the next step needs the supplier, a position can be
useful. If you need only the price, returning the item
makes the caller shorter. What does the extra read cost?

[Measure both ways](benchmarks/programs/OFFERS.md) on
1,024 queues with short, late and missing hits. At eight
domains both took about 0.17 ms per batch on the Mac.
In the Linux VM the version with the read was faster in
every direct pair. It reads just once per successful
search, after the two versions have tested the same
offers. Both allocated the same number of bytes at
each setting.

## Can I accept this whole batch?

A sender hands you the sizes of a batch of frames.
An empty frame would be a mistake. Every frame must
fit under the agreed limit, including a frame that
fills the entire allowance. Test the **whole batch**
before accepting it.

| Sizes with a limit of 64 | All valid | Any invalid |
| --- | --- | --- |
| `[: 12; 64; 32 :]` | true | false |
| `[: 12; 0; 32 :]` | false | true |
| `[: 12; 65 :]` | false | true |
| `[: :]` | true | false |

An empty batch has no invalid frame. A batch with
an empty frame has one. Write the two tests to see
how each handles that distinction.

### Give a rule for one position

In a new directory create `frames.ml`.

```ocaml
let fits cap (sizes : int iarray) i =
  0 <= i && i < Iarray.length sizes &&
  let n = Iarray.get sizes i in 0 < n && n <= cap

let invalid cap (sizes : int iarray) i =
  0 <= i && i < Iarray.length sizes &&
  let n = Iarray.get sizes i in n <= 0 || n > cap

let ready (cap : int) (sizes : int iarray) =
  Iarray.for_all (fun n -> n > 0 && cap >= n) sizes
[@@vox.test fits]

let rejected (cap : int) (sizes : int iarray) =
  Iarray.exists (fun n -> n <= 0 || cap < n) sizes
[@@vox.test invalid]

let incomplete (sizes : int option iarray) =
  Iarray.exists (fun n -> Option.is_none n) sizes
```

Start with `ready`. Write the implementation you
want to ship using `Iarray.for_all`. The callback
gets a size. Separately write `fits` and use
`[@@vox.test fits]` to say what the test means.

Why does `fits` get a position? You can refer to other
inputs and look at the same position in each one.
You can also handle the endpoints differently. Here
the rule only needs the original size. The guard
makes reading it safe even when a caller asks about
a position outside the input.

```sh
vox check frames.ml
vox model frames.ml --goal ready
```

Vox checks five claims. Look for `Decision.Verified`
in the AnTT. You can read the two search results as
follows.

| Function | If it returns true | If it returns false |
| --- | --- | --- |
| `ready` | Every position satisfies `fits`. | There is a first position that fails `fits`. |
| `rejected` | There is a first position satisfying `invalid`. | No position satisfies `invalid`. |

Vox establishes the agreement of each callback with
its rule at one arbitrary valid position. A library
proof handles the iteration and the early exit.
The proof contains a witness when a search stops
early. The native function returns just a Boolean.
To display the position itself, [return the first
matching index](GUIDE.md#which-request-was-slow-first).

Each rule stands on its own. Vox checks the two
functions separately. The tests also compare the two
decisions on representative batches. The example
does not ask for a separate proof that the rules
are each other's negation.

`incomplete` looks at optional sizes. For that function
we use the default guarantee. A true result means
at least one entry is missing. A zero inside `Some`
counts as a recorded size.

### Accept a bad frame by mistake

In `ready` change `n > 0` to `n >= 0`. Leave the rule
as written.

```sh
vox diagnose --module frames.ml
vox diagnose --module frames.ml --run
```

A single zero is enough. The changed function returns
`true` and a scan using `fits` returns `false`. The
second command checks the disagreement by running the
program. Use it only on code you trust.

For a short-circuit search, the first answer can make
a later error unreachable. Vox tries to prove the
callback safe at **every** live position. That can
leave a proof open even if the actual traversal never
reaches the questionable operation. Vox checks the
execution from the beginning before reporting a
counterexample.

### Use the Boolean in a caller

Restore `n > 0`. Save this interface as `frames.mli`.

```ocaml
val fits : int -> int iarray -> int -> bool
val invalid : int -> int iarray -> int -> bool

val ready : int -> int iarray -> bool
  [@@vox.test fits]

val rejected : int -> int iarray -> bool
  [@@vox.test invalid]

val incomplete : int option iarray -> bool
```

Put the printing code in `main.ml`.

```ocaml
let () =
  let report sizes =
    Printf.printf "ready %b, rejected %b\n"
      (Frames.ready 64 sizes) (Frames.rejected 64 sizes) in
  report [: 12; 64; 32 :];
  report [: 12; 0; 32 :];
  report [: :];
  Printf.printf "incomplete %b\n" (Frames.incomplete [: Some 12; None :])
```

```sh
dir=$(vox build frames.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/frames.cmx" main.ml -o batches &&
./batches
```

```text
ready true, rejected false
ready false, rejected true
ready true, rejected false
incomplete true
```

The checks cover the functions in `frames.ml`.
The caller prints the results and needs only the
standard library. [Run the full exercise](examples/frames/).

### Does the faster check have a bigger speedup?

Try asking whether all frames fit, then whether any
frame fails. Stop at the same frame in both versions.
Which one would you ship?

[Compare the answers and the times](benchmarks/programs/FRAMES.md).
On the Mac the search for a bad frame sped up 4.22×
at eight domains. Checking that every frame fit sped
up 3.72×. Yet the second version finished sooner,
in 0.115 ms for 1,024 arrays. Its direct version was
already quicker. In the Linux VM it did best with
just two domains.

## Can one check protect every worker?

A dashboard keeps counters in an immutable array. Your
next job adds one to each counter. A single `max_int`
would spoil the batch. You want to check once, then
pass the same snapshot to whichever implementation
is best for that machine.

| Input | May I increment it? | Result |
| --- | --- | --- |
| `[: 3; 1; 4 :]` | Yes | `[: 4; 2; 5 :]` |
| `[: max_int - 1 :]` | Yes | `[: max_int :]` |
| `[: 3; max_int; 4 :]` | No | Caller declines the batch. |
| `[: :]` | Yes | `[: :]` |

### Describe the whole input

Save this code as `counters.ml` in a new directory.

```ocaml
let usable (a : int iarray) = Iarray.for_all (fun x -> x < max_int) a

let increment (a : int iarray) = Iarray.map succ a
[@@vox.requires usable]

let batch pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i -> Iarray.get a i + 1)
[@@vox.requires usable]
[@@vox.same_as increment]

let present (a : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) a

let extract (a : int option iarray) =
  Iarray.map (fun x -> Option.get x) a
[@@vox.requires present]
```

Read the first two functions together. The library
function `succ` can overflow. `usable` checks exactly
the bound it needs. On a successful check, **every**
counter is strictly below the maximum. That includes
the one about to be incremented, whichever position
the loop is visiting.

`batch` uses the same guard. It also promises to
produce the same values as `increment`. The guard
travels with the comparison even when the caller
chooses the number of workers and the grain.

`extract` needs a different guarantee. Every optional
counter must be present for `Option.get` to be safe
at every position. The same `Iarray.for_all` pattern
supplies the proof.

```sh
vox check counters.ml
vox model counters.ml --goal batch
```

The first command checks five claims about this
module and 24 about the scheduler. The second shows
the generated AnTT. Look for `Guard.given` and
`Guard.Cases`. A successful validation supplies a
fact at each live position. Vox uses it to check the
arithmetic, the read and the comparison. No one has
to write an induction for these functions.

`[@@vox.requires usable]` is a promise **by the caller**.
It does not insert a traversal. If you have several
uses of the same unchanged input, you can run the test
once before all of them. The result array is a new
input. A value that used to be `max_int - 1` has just
become `max_int`. Check again before incrementing it
a second time.

### Admit one counter too many

Change `x < max_int` to `x <= max_int` in `usable`.

```sh
vox diagnose --module counters.ml
vox diagnose --module counters.ml --run
```

The one-element array `[: max_int :]` now passes.
Adding one wraps to `min_int`. The second command
executes the code, so use it only with a trusted
module. It first checks the **full native validator**
on the proposed input. It then checks what the
native operation returned.

Other changes fail sooner. A validator using
`Iarray.exists` only needs one harmless counter.
A validator that checks a different array tells us
nothing about the one being incremented. Vox requires
a universal check over the same array argument.

### Put the check at the boundary

Restore `x < max_int` and save the interface in
`counters.mli`.

```ocaml
val usable : int iarray -> bool

val increment : int iarray -> int iarray
  [@@vox.requires usable]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> int iarray
  [@@vox.requires usable]
  [@@vox.same_as increment]

val present : int option iarray -> bool
val extract : int option iarray -> int iarray
  [@@vox.requires present]
```

Put this caller in `main.ml`. Notice where the
validation actually runs.

```ocaml
let show values =
  Iarray.to_list values |> List.map string_of_int |> String.concat " " |> print_endline

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let advance values =
      if Counters.usable values then
        show (Counters.batch pool ~jobs:4 ~grain:2 values)
      else print_endline "would overflow" in
    advance [: 3; 1; 4 :];
    advance [: 3; max_int; 4 :]);
  let read values =
    if Counters.present values then show (Counters.extract values)
    else print_endline "missing counter" in
  read [: Some 7; Some 8 :];
  read [: Some 7; None :]
```

```sh
dir=$(vox build counters.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/counters.cmx" main.ml -o next &&
./next
```

```text
4 2 5
would overflow
7 8
missing counter
```

The caller owns the decision to decline an input.
Only `counters.ml` is covered by this proof. Check
the guard in your calling code just as carefully as
you would check any other API precondition.

[Run the counters example](examples/counters/) to see
the installed checks, including a handwritten proof
of a smaller guarded map.

### Can I use the same check twice?

Suppose two reports start from the same snapshot.
If every counter is below the maximum, both reports can
safely add one. Now feed the first report’s output into
the second. A counter that started one below the maximum
is at the maximum. The first check no longer helps.

[Measure repeated use of the original snapshot](benchmarks/programs/COUNTERS.md).
The caller checked it once before the loop, or again
on every pass. For a direct map the first choice saved
7% of the elapsed time on the Mac and 10% on Linux in
the median pair. In this small computation a direct
map also beat the pool at two, four and eight domains.

## Can I hide the precondition?

Someone will call your library without reading the
chapter about preconditions. Can you make that safe?

Imagine an instrument that sends a batch of readings.
A missing reading invalidates the batch. You want to
accept every complete batch, including an empty one,
and preserve its readings in order.

| Input | Result |
| --- | --- |
| `[: Some 4; Some 0 :]` | `Some [: 4; 0 :]` |
| `[: Some 4; None :]` | `None` |
| `[: :]` | `Some [: :]` |

### Write the public interface first

In an empty directory, save this as `intake.mli`.

```ocaml
val try_advance : int iarray -> int iarray option
val collect : int option iarray -> int iarray option
```

Both functions accept any array of the indicated type.
`try_advance` increments a batch of counters if all
the increments are safe. `collect` handles the instrument.
Neither function requires the caller to make a check.

### Connect the calls

Save the implementation as `intake.ml`.

```ocaml
let valid (xs : int iarray) =
  Iarray.for_all (fun x -> x < max_int) xs

let later (xs : int iarray) i n =
  0 <= i && i < Iarray.length xs && Iarray.get xs i < n

let advance (xs : int iarray) = Iarray.map succ xs
[@@vox.requires valid]
[@@vox.ensures_each later]

let try_advance (xs : int iarray) =
  if valid xs then Some (advance xs) else None

let present (xs : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) xs

let original (xs : int option iarray) i v =
  0 <= i && i < Iarray.length xs &&
  match Iarray.get xs i with None -> false | Some n -> n = v

let copy (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires present]
[@@vox.ensures_each original]

let collect (xs : int option iarray) =
  if present xs then Some (copy xs) else None
```

Look at the last line. The decision is ordinary OxCaml.
On a missing reading, the branch that would use
`Option.get` never runs. On a complete batch, the test
has already established what `copy` needs. The promise
`original` says that the output in position `i` equals
the reading that arrived in position `i`.

The first function makes a weaker promise about the
result. `later` says each admitted counter increases.
An increase by two would satisfy that part of the
specification wherever it fits. Always read what the
predicate says before relying on a proof.

```sh
vox check intake.ml
vox model intake.ml --goal collect
```

The check covers eight claims. Look for the lines
that name `valid` then `advance`, and `present` then
`copy`. The AnTT goal for `collect` says
`Entry.Verified`. It includes the whole decision and
the `original` predicate. Vox generates the proof by
applying the theorem about `copy` on acceptance. It
also checks that the other branch returns `None`.

### Take away the test

Replace the last line with `Some (copy xs)`.

```sh
vox check intake.ml
```

The implementation still has the type advertised in
the interface. The condition protecting `Option.get`
has disappeared. Vox rejects the call. It currently
recognizes a specific pattern here. Use the worker's
own `Iarray.for_all` validator, pass the same arguments
in order to both functions, return `Some` of the
direct traversal on success and `None` on failure.

### Link a client

Restore the last line. Save this code in `main.ml`.

```ocaml
let show = function
  | None -> print_endline "rejected"
  | Some ns ->
      Printf.printf "accepted %d" (Iarray.length ns);
      Iarray.iter (Printf.printf " %d") ns;
      print_newline ()

let () =
  show (Intake.try_advance [: 1; -3; 8 :]);
  show (Intake.try_advance [: 1; max_int; 8 :]);
  show (Intake.collect [: Some 4; Some 0 :]);
  show (Intake.collect [: Some 4; None :]);
  show (Intake.collect [: :])
```

```sh
dir=$(vox build intake.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/intake.cmx" main.ml -o client &&
./client
```

```text
accepted 3 2 -2 9
rejected
accepted 2 4 0
rejected
accepted 0
```

Each successful line begins with the number of
readings. Only `intake.ml` and its interface are in
the check. The client chooses what to print. It cannot
call either private worker through this interface.

[Run the complete example](examples/intake/) to try
swapped arguments, an unrelated check and a worker
that silently replaces readings with zero.

### How much does the last reading matter?

Suppose each batch is missing exactly one reading,
at the very end. The validator does just as many
tests as on complete inputs. What work can it save?

[Try 1,024 batches](benchmarks/programs/INTAKE.md).
The direct Mac driver took 0.355 ms when every batch
was missing its final reading. Complete batches took
2.104 ms. Only on success did the program copy the
readings and the caller check every answer. This
difference matters when choosing how many batches
to hand to each worker.

## Can a parallel call hide the precondition?

A public function accepts a batch of optional readings.
An incomplete batch must return `None`. A complete one
must return **all** its readings in their original order.
You want to be able to switch between a direct call and
a parallel call without changing that rule.

### Use one specification for both versions

Save this interface as `telemetry.mli` in an empty
directory.

```ocaml
val direct : int option iarray -> int iarray option
val collect : int option iarray -> int iarray option
```

Save the implementation as `telemetry.ml`.

```ocaml
let complete (xs : int option iarray) =
  Iarray.for_all (fun reading -> Option.is_some reading) xs

let same (xs : int option iarray) i value =
  0 <= i && i < Iarray.length xs &&
  match Iarray.get xs i with
  | None -> false
  | Some reading -> value = reading

let unpack (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires complete]
[@@vox.ensures_each same]

let direct (xs : int option iarray) =
  if complete xs then Some (unpack xs) else None

let gather (xs : int option iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> Option.get (Iarray.get xs i))
[@@vox.requires complete]
[@@vox.ensures_each same]

let collect (xs : int option iarray) =
  if complete xs then Some (gather xs) else None
```

First read `direct` and `collect`. The decision in both
is ordinary code. Only the successful branch can start
a traversal. Now compare `unpack` and `gather`. Both
use `complete` for admission and `same` for every result.
The second asks for up to eight domains and gives each
one a chunk of 256 positions at a time.

```sh
vox check telemetry.ml
vox model telemetry.ml --goal collect
```

Vox checks six claims in your module and twelve about
the scheduler. The goal for `collect` uses
`Parallel.Admitted`. On success the proof connects
each reading to the answer at its original position.
It also shows that every allowed schedule publishes
that answer. The proof relies on the runtime following
the scheduler protocol. It says nothing about the
order in which domains finish.

For example, when there are 257 readings, the final
chunk contains just one. Even if the second worker
finishes first, its reading belongs at index 256.

### Break the connection

In `gather`, replace `Option.get (Iarray.get xs i)` with
`0`. The validator still runs and every position still
receives an integer.

```sh
vox check telemetry.ml
```

The proof fails. A complete batch can contain a nonzero
reading. The successful branch has to preserve it. The
postcondition on the private worker catches the mistake
before the client receives a checked object.

### Call the library

Restore the original expression. Save this client in
`main.ml`.

```ocaml
let () =
  let show xs =
    match Telemetry.collect xs with
    | None -> print_endline "incomplete"
    | Some readings ->
        Printf.printf "%d readings" (Iarray.length readings);
        Iarray.iter (Printf.printf " %d") readings;
        print_newline () in
  show [: Some 4; Some 0; Some (-3) :];
  show [: Some 4; None; Some (-3) :];
  show [: :]
```

```sh
dir=$(vox build telemetry.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/telemetry.cmx" main.ml -o receive &&
./receive
```

```text
3 readings 4 0 -3
incomplete
0 readings
```

The empty input returns a complete empty array. It
can be useful to distinguish that answer from a batch
with missing data. The client here only prints the
answers. The claims cover the library and scheduler.

[Try the installed example](examples/telemetry/).
Its native tests include complete and incomplete inputs
on both sides of a chunk boundary.

### What does a rejection allocate?

Suppose the very last reading is missing. Do you
pay to start workers who will have nothing to do?

[Check the rejection path](benchmarks/programs/TELEMETRY.md).
The consumer still had to visit all 262,144 readings.
Both entries returned `None` and the allocation probe
recorded zero bytes. With a complete batch the workers
had something to do, but copying a reading was so
little work that the direct map always finished sooner.

## Can a checked caller reuse my pool?

A camera sends many grayscale frames. Each pixel must
be between 0 and 255. For an accepted frame you want
the negative. Black turns white, white turns black and
128 becomes 127. A bad frame should leave the next one
free to run on the very same pool.

### Start with the interface

Save this as `photos.mli` in a new directory.

```ocaml
val direct : int iarray -> int iarray option
val fresh : int iarray -> int iarray option
val reuse : Aurox.Parallel.pool -> int iarray -> int iarray option
```

You can call the first two functions with just an array.
The third takes a pool as well. In all three cases,
`None` means a pixel was outside the allowed range.

Save the following as `photos.ml`.

```ocaml
let pixels (xs : int iarray) =
  Iarray.for_all (fun x -> 0 <= x && x <= 255) xs

let inverted (xs : int iarray) i v =
  0 <= i && i < Iarray.length xs &&
  let x = Iarray.get xs i in
  0 <= x && x <= 255 && v = 255 - x

let loop (xs : int iarray) =
  Iarray.map (fun x -> 255 - x) xs
[@@vox.requires pixels]
[@@vox.ensures_each inverted]

let direct (xs : int iarray) =
  if pixels xs then Some (loop xs) else None

let frame (xs : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> 255 - Iarray.get xs i)
[@@vox.requires pixels]
[@@vox.ensures_each inverted]

let fresh (xs : int iarray) =
  if pixels xs then Some (frame xs) else None

let next pool (xs : int iarray) =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> 255 - Iarray.get xs i)
[@@vox.requires pixels]
[@@vox.ensures_each inverted]

let reuse workers (xs : int iarray) =
  if pixels xs then Some (next workers xs) else None
```

There are two different responsibilities here.

- The library checks its input with `pixels`. On a
  successful check, `inverted` specifies the exact
  negative at each position. All three workers use
  that same specification.
- The pool belongs to the caller. Use it on its owning
  coordinator, inside `with_pool`, with no other batch
  active. This responsibility stays with the caller
  even though the helper `next` is private.

```sh
vox check photos.ml
vox model photos.ml --goal reuse
```

The check covers eight client claims and 24 scheduler
claims. The goal for `reuse` mentions `Parallel.Admitted`
and `inverted`. The scheduler proof includes schedules
that reuse earlier workers. The pool handle itself is
a runtime resource. Vox checks where it goes and
reports the ownership requirement.

### Check the call as written

In the last line change `next workers xs` to
`next workers (Iarray.map succ xs)`.

```sh
vox check photos.ml
```

A white pixel can now become 256 **after** it passes
the test. Vox requires the same immutable input at
both calls. It rejects this change at the call site.

### Keep the same pool

Restore the original call. Save this client as
`main.ml`.

```ocaml
let () =
  Aurox.Parallel.with_pool (fun pool ->
    let show xs =
      match Photos.reuse pool xs with
      | None -> print_endline "invalid frame"
      | Some ys ->
          Printf.printf "negative";
          Iarray.iter (Printf.printf " %d") ys;
          print_newline () in
    show [: 0; 128; 255 :];
    show [: -1; 128; 255 :];
    show [: 255; 127; 0 :])
```

```sh
dir=$(vox build photos.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/photos.cmx" main.ml -o show &&
./show
```

```text
negative 255 127 0
invalid frame
negative 0 128 255
```

The three calls share the same pool. With just three
pixels the runtime can stay on the calling domain.
[Try the native checks](examples/photos/) for frames
spanning multiple chunks. They compare each result to
a second implementation that flips all eight bits of
each valid pixel.

### Should I keep workers between frames?

[Compare a sequence of negatives](benchmarks/programs/PHOTOS.md).
Reusing eight workers saved about 5% on the Mac and
24% in the guest over starting them for every frame.
The direct map still took about 2.6 ms per frame
on both systems and won every pair against two or
more workers. Try timing the whole operation before
deciding. Here only the subtraction runs in parallel.
The caller still checks every input and the driver
compares every output.

## Which error comes first?

A caller passes an invalid ticket number and requests
zero workers. Will the library reject the data or raise
an exception? It matters to a caller that retries a
batch when it receives `None`.

The order here is part of the program. Check the data
before invoking the initializer. Only on acceptance
does the initializer check `jobs`, then `grain`.

| Data | Jobs | Grain | Outcome |
| --- | ---: | ---: | --- |
| `[: max_int :]` | 0 | 0 | `None` |
| `[: :]` | 0 | 0 | Invalid parallelism |
| `[: 0; 9 :]` | 4 | 0 | Invalid parallel range |
| `[: 0; 9 :]` | 4 | 1 | `Some [: 1; 10 :]` |

The empty input passes the data check. It still needs
valid settings. The bad ticket in the first row makes
both settings irrelevant.

### Keep the labelled arguments

In an empty directory, save this as `tickets.mli`.

```ocaml
val direct : int iarray -> int iarray option
val fresh : jobs:int -> int iarray -> int iarray option
val next : Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> int iarray option
```

Save the implementation as `tickets.ml`.

```ocaml
let valid (ids : int iarray) =
  Iarray.for_all (fun x -> 0 <= x && x < max_int) ids

let advances (ids : int iarray) i n =
  0 <= i && i < Iarray.length ids &&
  let old = Iarray.get ids i in
  old < max_int && n = old + 1

let step (ids : int iarray) =
  Iarray.map succ ids
[@@vox.requires valid]
[@@vox.ensures_each advances]

let direct ids =
  if valid ids then Some (step ids) else None

let once ~jobs (ids : int iarray) =
  Aurox.Parallel.init ~jobs ~grain:256 (Iarray.length ids)
    (fun i -> Iarray.get ids i + 1)
[@@vox.requires valid]
[@@vox.ensures_each advances]

let fresh ~jobs ids =
  if valid ids then Some (once ~jobs ids) else None

let batch pool ~jobs ~grain (ids : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length ids)
    (fun i -> Iarray.get ids i + 1)
[@@vox.requires valid]
[@@vox.ensures_each advances]

let next workers ~jobs ~grain ids =
  if valid ids then Some (batch workers ~jobs ~grain ids) else None
```

There is just one rule about data. A ticket number must
be nonnegative and small enough to advance by one.
`direct` checks the rule and runs an ordinary map.
`fresh` passes one setting through to the worker.
`next` uses a pool and passes both settings.

```sh
vox check tickets.ml
vox model tickets.ml --goal next
```

The second command shows the goal for `next`. The
`Parallel.Configured` claim covers rejection, both
configuration errors and success. For accepted data
with valid settings the result has the same length.
Every position contains its old value plus one.

Vox checks which variable supplies each label. You can
reorder the labels at the call. The variables must still
reach their own parameters.

### Swap two integers

In the final line replace `~jobs ~grain` with
`~jobs:grain ~grain:jobs`. The type checker sees two
integers in either case.

```sh
vox check tickets.ml
```

Vox rejects the exchange. The client could ask for four
workers with a grain of 1,024 and get a very different
schedule. An invalid grain could also appear as a bad
worker count.

### Exercise the four paths

Restore the labels and put this client in `main.ml`.

```ocaml
let () =
  Aurox.Parallel.with_pool (fun workers ->
    let show jobs grain ids =
      match Tickets.next workers ~jobs ~grain ids with
      | None -> print_endline "rejected data"
      | Some xs ->
          Printf.printf "accepted";
          Iarray.iter (Printf.printf " %d") xs;
          print_newline ()
      | exception Invalid_argument why -> print_endline why in
    show 0 0 [: max_int :];
    show 0 0 [: :];
    show 4 0 [: 0; 9 :];
    show 4 1 [: 0; 9 :])
```

```sh
dir=$(vox build tickets.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/tickets.cmx" main.ml -o advance &&
./advance
```

```text
rejected data
invalid parallelism
invalid parallel range
accepted 1 10
```

The client catches both `Invalid_argument` exceptions and
prints the runtime messages. The proof distinguishes
the two causes. The text is checked by running the client.
As before, the pool must stay on its owning coordinator
inside `with_pool`, with only one active batch.

[Run the installed example](examples/tickets/) to check
1,247 combinations of input and settings at each capacity.

### Can I tune the schedule without a new proof?

[Compare two grain sizes](benchmarks/programs/TICKETS.md).
Pass 1,024 as the grain instead of 16 for a batch of
262,144 tickets. The runtime now claims 256 chunks
instead of 16,384. The same proof covers both calls.
The larger chunks won every pair at two, four and
eight domains on both systems. For this small amount
of work per ticket the direct map was still quicker.

## Can I check one function in an existing file?

Start with a program that already works. It reads
a volume setting from the command line and prints
the value it will send to a radio. The question
worth proving is what value reaches the dial.

You can keep the whole program in one file. Add
`[@@@vox.only limit]` to select the function you
want to check. Give it an ordinary Boolean predicate
as its contract.

### Pick a function

Save this as `radio.ml` in an empty directory.

```ocaml
[@@@vox.only limit]

let display n = Printf.printf "volume %d\n" n

let nonnegative n =
  if n < 0 then 0 else n

let correct n level =
  if n < 0 then level = 0
  else if n > 100 then level = 100
  else level = n

let limit n =
  let level = nonnegative n in
  if level > 100 then 100 else level
[@@vox.ensures correct]

let () =
  match Array.to_list Sys.argv with
  | [_; value] -> display (limit (int_of_string value))
  | _ -> ()
```

`correct` says what should happen for **every** machine
integer. The dial should stay put for an in-range
request. Below zero you should get zero. Above 100
you should get 100. Checking only that the result
lies in range would let a silent radio pass.

```sh
vox check radio.ml
vox check radio.ml --summary
vox model radio.ml --goal limit
```

You asked for one function. Why does the summary
say three of four functions have a direct claim?

| Source | What Vox checks |
| --- | --- |
| `nonnegative` | The helper called by `limit` is safe. |
| `correct` | Evaluating the predicate is safe. |
| `limit` | The function is safe and its result meets `correct`. |
| `display` | Outside the proof. |
| `let ()` | Outside the proof. This is an initializer. |

The last command shows the AnTT goal that Vox
generated for you. You wrote only OxCaml. Checking
and replaying the proof leave the program idle.

### A quiet radio

Change `then 100 else level` in `limit` to
`then 99 else level`. Leave `correct` alone.

```sh
vox diagnose --module radio.ml
```

The reported request is 101. Your new program returns
99. Both 99 and 100 are legal volumes, but only 100
is right for that request. The diagnostic comes from
the model. You can read it without starting the program.

### Run the whole file

Restore the original line, then link the checked object.

```sh
dir=$(vox build radio.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/radio.cmx" -o listen &&
./listen -7 &&
./listen 35 &&
./listen 113
```

```text
volume 0
volume 35
volume 100
```

The compiler builds the whole source. A change to the
printer invalidates the saved evidence too. The proof
says nothing about command-line parsing, I/O, exceptions
in the initializer or whether the printer shows the
value it received.

### Try your own file

Start with a top-level function whose inputs and
operations Vox supports. Add one `[@@@vox.only name]`
per root. Vox follows local calls and contract names.
If a helper does I/O, move the I/O to the caller so
the selected part can stand on its own.

Keep top-level names distinct and use single bindings.
The usual restrictions on types and module structure
still apply. Include every function with a Vox annotation.
Without a selection Vox checks the file as a whole.

[Run the installed example](examples/radio/) to see the
native and independent results compared on 10,003 inputs.

### Does checking one function change startup?

[Follow a volume control](benchmarks/programs/RADIO.md)
from the typed source to the linked program. The test
gave the initializer a visible effect. Running the checker
left the marker file absent. Running the program created
it. The proof says what the volume control returns. It
makes no claim about the command line or the display.

## Can I check part of a library?

A player advances to the next frame or wraps back to
zero at the end. The library that handles that decision
also offers a printer and a logger. Keep all three in
the public API. Verify the decision and verify that
the player calls it correctly.

### Put the promise in the interface

In an empty directory, save this as `timeline.mli`.

```ocaml
val display : int -> unit
val trace : int -> int
val valid : int -> int -> bool
val follows : int -> int -> int -> bool
val advance : int -> int -> int [@@vox.requires valid] [@@vox.ensures follows]
```

`last` is the largest valid frame number. Frame zero
is valid in a film with one frame. A caller of `advance`
has to establish `valid`. It can then rely on `follows`.

Here is `timeline.ml`. Choose the operation in the
implementation. The contract lives in one place.

```ocaml
[@@@vox.only advance]

let display frame = Printf.printf "frame %d\n" frame
let trace frame = display frame; frame

let valid frame last = 0 <= frame && frame <= last
let at_end (frame : int) last = frame = last

let follows frame last next =
  if frame < last then next = frame + 1 else next = 0

let advance frame last =
  if at_end frame last then 0 else frame + 1
```

```sh
vox check timeline.ml --summary
```

The summary counts six functions and reports four
with a direct claim. Follow where they came from.

| Name | Why it appears in the proof |
| --- | --- |
| `advance` | You selected it in the implementation. |
| `at_end` | The selected function uses this private helper. |
| `valid` | The interface requires it on each call. |
| `follows` | The interface promises it for each result. |

You can also see the two excluded exports and their
locations in the interface. They keep their ordinary
OxCaml types. A client checked by Vox cannot assume
anything about the result of `trace` from its type.

### Check a caller

Save this as `player.ml`.

```ocaml
let next frame last =
  if Timeline.valid frame last then Some (Timeline.advance frame last)
  else None

let wraps frame last =
  match next frame last with
  | None -> frame < 0 || last < frame
  | Some n -> 0 <= n && n <= last && (n = 0) = (frame = last)
[@@vox.check]
```

```sh
vox check player.ml --using timeline.ml
```

There are two ways to get a wrong answer. One is to
call `advance` outside its domain. The other is to
accept the right inputs and skip a frame. The caller
checks the domain. The promise `follows` fixes the
next frame exactly. The additional property `wraps`
checks the meaning of rejection and the boundaries
of the accepted answer.

Try adding `let log frame = Timeline.trace frame` to
the bottom of `player.ml`.

```sh
vox check player.ml --using timeline.ml
```

The compiler accepts the call. Vox points to the
unverified export. Remove the added line. You can
still print the result from a regular application.

### Link all the exports

Save this as `main.ml`.

```ocaml
let show frame last =
  match Player.next frame last with
  | None -> print_endline "no frame"
  | Some n -> Timeline.display n

let () =
  show 4 8;
  show 8 8;
  show 9 8;
  show max_int max_int
```

```sh
dir=$(vox build player.ml --using timeline.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/timeline.cmx" "$dir/player.cmx" main.ml -o show &&
./show
```

```text
frame 5
frame 0
no frame
frame 0
```

The last request exercises `max_int`. Adding one
there would overflow. The test for the end of the
film takes the branch that returns zero first.

The proof covers the selected library code and the
caller in `player.ml`. The display code and `main.ml`
remain ordinary application code. [Run the installed
checks](examples/cinema/) to try a broken contract,
a missing guard and 66,355 moves.

### Where did parallelism help?

[Time the build and the player](benchmarks/programs/CINEMA.md)
separately. Four workers shortened the median repeat
build from 1.64 to 0.92 seconds on the Mac and from
1.49 to 0.81 seconds on Linux. The frame calculation
itself is tiny. A direct loop won 143 of 144 comparisons
with two or more workers. The same checked function
can serve either caller.

## Can CI catch a deleted contract?

Orders of 5,000 cents or more ship free. Someone moves
the boundary by one cent. The test suite checks 4,000
and 6,000. Both totals still get the right fee. You
want the build to catch the error at 5,000.

There is a second way for the error to reach a customer.
A refactor might drop the free shipping rule altogether.
Ask the build for the rule by name, then try both mistakes.

### Give the library a public rule

Start in an empty directory. Put the following in
`rate.mli`. Callers must supply a valid subtotal. The
library promises to return the standard fee.

```ocaml
val valid : int -> bool
val standard : int -> int -> bool
val quote : int -> int
  [@@vox.requires valid]
  [@@vox.ensures standard]
```

Save the implementation in `rate.ml`. Amounts are
integer cents. Look at the two ways of stating the
boundary. The rule starts with the free orders and
the implementation starts with the paid ones.

```ocaml
let valid subtotal = 0 <= subtotal

let standard subtotal fee =
  if subtotal >= 5000 then fee = 0 else fee = 499

let quote subtotal =
  if subtotal < 5000 then 499 else 0
```

```sh
vox check rate.ml --expect 'Rate.quote requires valid ensures standard'
```

Vox compiles the module and generates AnTT terms for
the predicates, the implementation and the obligation.
The two kernels check that the fee satisfies `standard`
whenever the input satisfies `valid`. After checking
the evidence, Vox confirms that the public function
has the exact pair of clauses you asked for.

The command records what you expect to find on review.
It cannot add a missing condition to the program. A new
precondition would exclude some orders. Asking for
`Rate.quote ensures standard` fails because the current
proof already has a precondition.

### Check the cart

Put this in `cart.ml`. A negative subtotal produces
`None`. The cart has a separate property about which
orders get an answer. Notice how little that property
says about the actual fee.

```ocaml
let postage subtotal =
  if Rate.valid subtotal then Some (Rate.quote subtotal) else None

let handles subtotal =
  match postage subtotal with
  | None -> subtotal < 0
  | Some _ -> 0 <= subtotal
[@@vox.check]
```

Save the project as `vox.project.json`.

```json
{
  "modules": [
    "rate.ml",
    {"file": "cart.ml", "using": "rate.ml"}
  ]
}
```

Use the following command in continuous integration.
Your shell passes each quoted rule as one argument.
Keep the command in a reviewed build script or CI job.

```sh
vox check . --summary \
  --expect 'Rate.quote requires valid ensures standard' \
  --expect 'Cart.handles check'
```

All five functions have a direct claim. Both rules get
a confirmation line. With `--json`, look for the two
entries in `expectations`. The rule for `Rate.quote`
lists `Cart.handles` and `Cart.postage` as callers. Both
rely on it. Try the same command a second time.
Vox can reuse audited evidence and still checks the
expectations on this run.

### Lose the guarantee

Remove just the line `[@@vox.ensures standard]` from
`rate.mli`. In the last line of `rate.ml`, replace
`subtotal < 5000` with `subtotal <= 5000`.
Leave the Boolean function `standard` as it was.

```sh
vox check . --summary
```

You still have five direct claims. The price calculation
is safe. The cart still returns an answer on every valid
order. Even the calculation of the intended price in
`standard` is safe. Nothing asks whether that price is
what `quote` actually returns.

Run the CI command again. It exits with status 1 and
`V305`. The caller expected a public result rule on
`Rate.quote` and there is none. Restore the missing
annotation and leave the wrong comparison in place.

```sh
vox check rate.ml --expect 'Rate.quote requires valid ensures standard'
```

Now the failure is `V110`. The rule is present. For
a subtotal of 5,000 the implementation charges 499
cents. The answer should be zero.

### Change the code and keep the promise

Replace the last two lines of `rate.ml` with this
equivalent implementation of the original calculation.

```ocaml
let quote subtotal =
  if subtotal >= 5000 then 0 else 499
```

Save an ordinary client as `main.ml`.

```ocaml
let show subtotal =
  match Cart.postage subtotal with
  | None -> print_endline "invalid subtotal"
  | Some fee -> Printf.printf "%d cents\n" fee

let () =
  show (-1);
  show 4999;
  show 5000;
  show max_int
```

Check the promises before linking the client.

```sh
vox check . --expect 'Rate.quote requires valid ensures standard' \
  --expect 'Cart.handles check' &&
dir=$(vox build .) &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o cart_demo &&
./cart_demo
```

```text
invalid subtotal
499 cents
0 cents
0 cents
```

The build script should run against one fixed revision.
An expectation applies to the `check` command that names
it. A failed expectation does not erase the underlying
proofs. Keep the failure status in your pipeline.

There is one more thing for the reviewer to do. Read
the definitions of `valid` and `standard`. A change to
either definition keeps its name. If someone replaces
the body of `standard` with `true`, the two checkers can
prove that weaker rule. Review the predicates and their
helpers as carefully as the fee. Then
[pin the definitions you read](GUIDE.md#has-the-promise-itself-changed)
with `--review`.

[Open the postage example](examples/postage/) or
[inspect the regression tests](examples/postage/test.t).

### Does a CI expectation add work at checkout?

[Measure the cart](benchmarks/programs/POSTAGE.md).
Vox compares the requested rule with the claims it
already checked. The native program still calls the
same rate function. An order of exactly 5,000 cents
gets free shipping. A negative amount has no quote.
The report separates the build from those two paths
through the running program.

## Has the promise itself changed?

Children under 12 ride free. Riders aged 12 through 64
pay 250 cents. From age 65 the price is 100 cents.
A small change to a helper can let more people ride for
free while the fee still meets its formal specification.

Read the rule once, record its checked definition and ask
Vox to flag a change. This exercise needs Vox 0.7.1 or
later. Check that `vox check --help` lists `--review`.
Work in a new directory.

### Read the price rule

Write `fare.mli`. A client can rely on `correct` when it
supplies an age that passes `valid`.

```ocaml
val valid : int -> bool
val correct : int -> int -> bool
val ticket : int -> int
  [@@vox.requires valid]
  [@@vox.ensures correct]
```

Write `fare.ml`. Start with the predicate `correct`.
It calls `adult`. On the full fare branch, `adult`
calls `standard`. You have to read three definitions
to know what an adult of 35 should pay.

```ocaml
let valid age = 0 <= age

let standard amount = amount = 250

let adult age price =
  if 65 <= age then price = 100 else standard price

let correct age price =
  if age < 12 then price = 0 else adult age price

let ticket age =
  if age < 12 then 0 else if age < 65 then 250 else 100
```

The rule and the implementation both mention 12.
If you change just one threshold, the proof will
fail. What if you also change the rule?

### Check the caller as well

In `gate.ml` decline a negative age at the entrance.
The property `allowed` checks when the gate issues a
ticket. A separate promise specifies its price.

```ocaml
let buy age =
  if Fare.valid age then Some (Fare.ticket age) else None

let allowed age =
  match buy age with
  | None -> age < 0
  | Some _ -> 0 <= age
[@@vox.check]
```

List both files in `vox.project.json`.

```json
{
  "modules": [
    "fare.ml",
    {"file": "gate.ml", "using": "fare.ml"}
  ]
}
```

```sh
vox check . --summary --review Fare.ticket
```

The review lists `Fare.valid`, `Fare.correct`,
`Fare.adult` and `Fare.standard`. Two of those functions
are private. Both still help decide whether the answer
is right. The review leaves the algorithm inside
`ticket` free to change. It covers the public type,
the input rule, the result rule and their definitions.

### Record one decision

The last line of the report gives you a complete
`--review` argument. You can copy it into a build
script after reading the rule, or keep just the digest.
Add `--json` to see the underlying terms too.

```sh
vox check . --summary --review Fare.ticket |
  sed -n 's/.*--review Fare.ticket=//p' > fare.sha256
cat fare.sha256
```

Keep the approved `fare.sha256` in source control.
Use it again on every build. Generating it inside
the build would accept any change automatically.

```sh
vox check . --review "Fare.ticket=$(cat fare.sha256)"
```

The report also names `Gate.allowed` and `Gate.buy`, the
callers that rely on this rule. A review also works on a single file or a selection.

```sh
vox check fare.ml --only ticket \
  --review "Fare.ticket=$(cat fare.sha256)"
```

The extension can keep all of them for you. Approve each rule in
VS Code and run **Vox: Export Approved Rules…**. Put the file in
source control, next to the code or above it, and check it in every build.

```sh
vox check . --approved vox-approvals.json
```

Vox stops at a rule that changed or is gone. Its report also
names each rule that the file doesn't have, such as the first
rule of a new function. In the build that decides what ships,
make that an error too:

```sh
vox check . --approved vox-approvals.json --strict
```

With `--strict`, every rule of a public function has to be in
the file, and the project has to check every source that the
file names. Otherwise a function could move to a new source
under a weaker rule. The message gives the line to add once you
have read the rule. Vox never writes this file, so each new rule
needs a person.

That holds as long as nobody can change the file or the build
without a review. Give both to the people who answer for the rules.
On GitHub, name them in a `CODEOWNERS` file, and require a review
from code owners on the branch that you release from:

```text
/vox-approvals.json   @your-team/owners-of-the-rules
/.github/workflows/   @your-team/owners-of-the-rules
```

On another computer, verify the file and run **Vox: Import Approved
Rules…**. It shows you the rules that the code still has, and you choose
those that you approve. The others are marked as changed or gone.

Another program can read the result of each function. This prints one
verdict on every function as JSON, even if one of them has a mistake:

```sh
vox verdicts fare.ml
```

The format is `verdicts-1`, which
[grotto describes](https://github.com/querygraph/grotto/blob/main/COMMON.md#verdicts-as-data).

### Make the wrong price provable

Save a copy of `fare.ml` outside the set of module
names. Change the price for a full fare and loosen
`standard` so that the new price passes.

```sh
cp fare.ml fare.original
sed -e 's/amount = 250/amount <= 250/' \
    -e 's/then 250 else 100/then 0 else 100/' \
    fare.original > fare.ml
vox check . --summary \
  --expect 'Fare.ticket requires valid ensures correct'
```

The check succeeds. A price of zero is at most 250.
The public names and the rule for admission at the
gate are still intact. Try the reviewed version.

```sh
vox check . --review "Fare.ticket=$(cat fare.sha256)"
```

Expect `V306`. Run the command again. Even if a
previous check left reusable evidence for the new
program, the reviewed contract still differs.
To inspect it, omit the digest and ask for
`--review Fare.ticket`. Leave `fare.sha256` alone.

### Change the implementation safely

Restore the old rule. Use a different order to
decide between the three prices.

```sh
sed '/^let ticket/,$d' fare.original > fare.ml
cat >> fare.ml <<'ML'
let ticket age =
  if age >= 65 then 100
  else if age < 12 then 0
  else 250
ML
vox check . --review "Fare.ticket=$(cat fare.sha256)"
```

The library needs a fresh proof. The gate is compiled
again and keeps its proof. The reviewed contract is the same. You can move a
predicate or edit a comment without replacing the
digest. Rewriting a comparison inside the predicate
can change the digest even when the comparisons are
equivalent. Vox compares typed expressions. Deciding
whether two different expressions have the same
meaning takes a separate argument.

For a property marked `[@@vox.check]`, the function
itself *is* the predicate. A review of `Gate.allowed`
therefore includes `Gate.buy` and its calls into the
library. Try it before changing the price again.
For an intentional rule change, inspect the new terms
and update the saved digest in a separate review.

### Run the gate on a few ages

Save this client as `main.ml`. It can use the library
after the fresh proof succeeds.

```ocaml
let () =
  List.iter (fun age ->
    match Gate.buy age with
    | None -> print_endline "invalid age"
    | Some price -> Printf.printf "%d cents\n" price)
    [-1; 11; 12; 65]
```

Keep the approved digest and the code fixed during the
build. Stop if the contract has changed.

```sh
vox check . --review "Fare.ticket=$(cat fare.sha256)" &&
dir=$(vox build .) &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o gate_demo &&
./gate_demo
```

```text
invalid age
0 cents
250 cents
100 cents
```

The last command runs the native application. It needs
neither Docker nor a proof checker.

[Open the fare example](examples/fares/) or
[try the other edits](examples/fares/test.t).

### What if someone changes the privacy rule too?

In [the TypeSec exercise](GUIDE.md#write-the-search-rule-yourself)
the proof failed when a public search revealed the existence of
a hidden note. Could someone change the rule to allow that leak
and still get a green check?

Use Vox 0.7.1 or later for this exercise. Start in a new directory with a copy of the original
[`privacy.ml`](editors/vscode/example/privacy.ml). Read `correct`
first. When `within` is false, only `Suppress` is acceptable.

```sh
vox check privacy.ml --only search --summary \
  --review Privacy.search |
  sed -n 's/.*--review Privacy.search=//p' > privacy.sha256
```

Keep this decision. Now change the search to disclose a stub
and change the predicate to demand that stub.

```sh
cp privacy.ml privacy.original
sed -e 's/false, Suppress/false, Redact/' \
    -e 's/disclosure within false/disclosure within true/' \
    privacy.original > privacy.ml
vox check privacy.ml --only search --summary \
  --expect 'Privacy.search ensures correct'
```

The proof passes. The new program satisfies the new rule,
which still has the name `correct`. Try the rule you reviewed.

```sh
vox check privacy.ml --only search --summary \
  --review "Privacy.search=$(cat privacy.sha256)"
```

Expect `V306`, even when Vox reuses the proof. Compare the
two files to see which answer became acceptable, then restore
the original and check it against the same decision.

```sh
diff -u privacy.original privacy.ml || test "$?" -eq 1
cp privacy.original privacy.ml
vox check privacy.ml --only search --summary \
  --review "Privacy.search=$(cat privacy.sha256)"
```

The last check should say `Matched`. In a real project, keep
the approved digest where a change to the code cannot silently
replace it. It records which rule you read. You still have to
decide whether the rule protects your readers.

Vox 0.8.0 can do this in VS Code. Verify `search`, click
**Review the rule** in the Vox view, read `correct` and choose
**Approve this rule**. Vox shows the rule once more and asks before
it records your approval. Make the same two edits and verify again.
The proof passes, and Vox reports that the approved rule changed.
**Compare privacy.ml** shows both versions side by side.
The approval stays in VS Code on your machine until you export it
with **Vox: Export Approved Rules…**, for `vox check --approved`.

## Which callers relied on the price I just changed?

A customer with 100 dollars can always pay for one line of
books and one line of pens. The checkout counts on that.
Nothing in the price list says so. If someone raises the
prices, will you hear about it from the build or from a
customer?

Vox proves each file once and gives its callers the rule in
its interface. Follow one rule through four files. This
exercise needs a version of Vox that lists several files
under `using`. Work in a new directory.

### Start with the price list

Write `price.mli`. A line has at most 100 items. The rule
`fair` limits what it can cost.

```ocaml
val valid : int -> bool
val limit : int -> int
  [@@vox.requires valid]
val fair : int -> int -> bool
val line : int -> int
  [@@vox.requires valid]
  [@@vox.ensures fair]
```

Write `price.ml`. Ten items or more get a discount. The rule
mentions only the full price.

```ocaml
let valid quantity = 0 <= quantity && quantity <= 100

let limit quantity = quantity * 50

let fair quantity total =
  valid quantity && 0 <= total && total <= limit quantity

let line quantity =
  if quantity >= 10 then quantity * 45 else quantity * 50
```

### Add two layers

Write `cart.mli` and `cart.ml`. The cart adds two lines and
makes a promise of its own.

```ocaml
val valid : int -> int -> bool
val fair : int -> int -> int -> bool
val total : int -> int -> int
  [@@vox.requires valid]
  [@@vox.ensures fair]
```

```ocaml
let valid books pens = Price.valid books && Price.valid pens

let fair books pens total =
  valid books pens && 0 <= total
  && total <= Price.limit books + Price.limit pens

let total books pens = Price.line books + Price.line pens
```

Write `checkout.mli` and `checkout.ml`. Look at the 10,000
cents in `ready`. Two lines of 100 items at 50 cents cost
exactly that.

```ocaml
val ready : int -> int -> int -> bool
val covered : int -> int -> int -> int -> bool
val pay : int -> int -> int -> int
  [@@vox.requires ready]
  [@@vox.ensures covered]
```

```ocaml
let ready balance books pens = 10_000 <= balance && Cart.valid books pens

let covered balance (books : int) (pens : int) left =
  0 <= left && left <= balance

let pay balance books pens = balance - Cart.total books pens
```

A receipt uses the cart and the price list. Write
`receipt.mli` and `receipt.ml`.

```ocaml
val valid : int -> int -> bool
val nonnegative : int -> int -> int -> bool
val saving : int -> int -> int
  [@@vox.requires valid]
  [@@vox.ensures nonnegative]
```

```ocaml
let valid books pens = Cart.valid books pens

let nonnegative (_ : int) (_ : int) amount = 0 <= amount

let saving books pens =
  Price.limit books + Price.limit pens - Cart.total books pens
```

Save `vox.project.json`. Each file names the libraries it
calls. The order is up to you.

```json
{
  "modules": [
    "price.ml",
    {"file": "cart.ml", "using": ["price.ml"]},
    {"file": "checkout.ml", "using": ["cart.ml"]},
    {"file": "receipt.ml", "using": ["price.ml", "cart.ml"]}
  ]
}
```

```sh
vox check . --summary --review Price.line
```

```text
    4 / 4    price.ml (built)
    3 / 3    cart.ml using price.ml (built)
    3 / 3    checkout.ml using cart.ml (built)
    3 / 3    receipt.ml using cart.ml, price.ml (built)
```

After the review of the rule itself, Vox names its callers.

```text
  Callers that rely on it Cart.total
  Callers above those Checkout.pay, Receipt.saving
```

`Cart.total` calls `Price.line` and its proof uses the rule.
The other two never call it. They rely on what the cart
proved from it.

### Pay for an order

Write `main.ml`. An order of 12 books and 3 pens gets one
discount.

```ocaml
let () =
  Printf.printf "%d cents left, %d saved\n"
    (Checkout.pay 12_000 12 3) (Receipt.saving 12 3)
```

```sh
dir=$(vox build . -j 4) &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o shop &&
./shop
```

```text
11310 cents left, 60 saved
```

### Give a bigger discount

In the last line of `price.ml` change 45 to 40.

```sh
vox check . --summary
```

```text
    4 / 4    price.ml (built)
    3 / 3    cart.ml using price.ml (recompiled, same proof)
    3 / 3    checkout.ml using cart.ml (recompiled, same proof)
    3 / 3    receipt.ml using cart.ml, price.ml (recompiled, same proof)
```

The price list needs a new proof. The other three proofs
only ever knew that a line is `fair`, which is still true.
Vox compiles them again because the optimizer may have
copied the discount into them. The generated AnTT is the
same, byte for byte, so the kernels have nothing new to check.

### Raise the prices

Now change both prices and the rule with them.

```sh
sed -e 's/\* 50/* 60/' -e 's/then quantity \* 40/then quantity * 55/' \
    -e 's/else quantity \* 50/else quantity * 60/' price.ml > raised.txt
mv raised.txt price.ml
vox check price.ml --summary
vox check cart.ml --summary
```

Both pass. Each file does what it says. Then check them all.

```sh
vox check . --summary
```

```text
checkout.ml:6:30: V302 pay needs a proof of postcondition covered.
Vox knows only the rule of Cart.total here, not its definition.
```

The rule now lets two full lines cost 120 dollars. The error is in a
file nobody edited, at the subtraction that could go below
zero. You can restore the prices, sell fewer items on a line
or ask for a larger balance in `ready`. Which one is right
is a question for the shop.

### When a rule says too little

A caller cannot look inside a function that has a rule. Suppose
the receipt has to show that ten books cost exactly 450
cents. The rule `fair` allows less, so the proof fails even
though the program is right. Say it in `fair`, and every
caller can use it.

A function without `[@@vox.ensures]` has no rule to rely on.
Its callers see the definition, as they see `limit` here.
They have to be proved again when you edit it.

[Run every edit](examples/checkout/test.t) with
`make vox-checkout JOBS=4`, or read
[how the proofs connect](ARCHITECTURE.md#machine-calls-across-files).

## Ten squares

Here is a complete client. You can type it into `squares.ml` or use
[the example](examples/vox/squares.ml) in the repository.

```ocaml
module P = Aurox.Parallel

let () =
  let a = P.init ~jobs:4 ~grain:3 10 (fun i -> i * i) in
  Iarray.iteri (fun i x -> Printf.printf "%d -> %d\n" i x) a;
  Printf.printf "sum = %d\n" (Iarray.fold_left ( + ) 0 a)
```

`init` asks for four domains, including the calling domain. A **domain**
is an OCaml execution context that can run in parallel with other
domains. `grain` gives the maximum number of consecutive indices in one
piece of work. With ten entries and a grain of three, there are four
pieces.

| Chunk | Indices | Output values |
| --- | --- | --- |
| 0 | 0, 1, 2 | 0, 1, 4 |
| 1 | 3, 4, 5 | 9, 16, 25 |
| 2 | 6, 7, 8 | 36, 49, 64 |
| 3 | 9 | 81 |

Each worker claims a chunk, evaluates its callbacks and comes back
for more. The runtime can use fewer domains than requested. Even a
single worker is a legal execution.

### Compile an ordinary client

To keep compiler outputs outside the checkout, copy the four examples
to a temporary directory. Keep `demo` set in this shell for the later
examples.

```sh
demo=$(mktemp -d)
cp examples/vox/*.ml "$demo/"
(
  cd "$demo"
  ocamlfind ocamlopt -package aurox -linkpkg squares.ml -o squares
  ./squares
)
```

The first line is `0 -> 0`, the last square is `9 -> 81`, and the sum
is **285**. The two printing operations are in the coordinator after
`init` returns. Moving a print into the callback would make the order
of effects visible.

Set `~grain:1`, then `~grain:100`, and compile again. The first version
offers ten chunks to workers. The second has one chunk and takes the
sequential path. Both have the same result. On ten elements the
parallel overhead can easily cost more than the multiplications.

### Find the end of a chunk

The fourth chunk starts at `3 * 3`. The input has only one element
left. Its upper endpoint is **10**, the first index outside the
array. `P.range` returns an unboxed pair, written `#(lo, hi)` in
OxCaml. Iterating from `lo` through `hi - 1` visits exactly the
indices in that half-open interval. You must pass a valid chunk
number. The [public signature](aurox/parallel.mli) spells out the
argument bounds.

For the empty input there are zero chunks. Any valid positive grain
works, and the callback never runs. This case matters when we turn
the arithmetic into a theorem.

## Two errors and a second batch

The [second example](examples/vox/errors.ml) is the queue from the
opening page. We’ll give the importer a more demanding test. After
the failed batch, use the same workers for another one.

```ocaml
module P = Aurox.Parallel
exception Bad of int

let decode i =
  if i = 5 || i = 11 then raise (Bad i);
  i

let () =
  P.with_pool (fun pool ->
    let run f = P.init ~pool ~jobs:4 ~grain:3 12 f in
    (match run decode with
     | exception Bad i -> Printf.printf "first error = %d\n" i
     | _ -> failwith "expected an error");
    let good = run Fun.id in
    Printf.printf "next batch = %d rows\n" (Iarray.length good))
```

```sh
(
  cd "$demo"
  ocamlfind ocamlopt -package aurox -linkpkg errors.ml -o errors
  ./errors
)
```

```text
first error = 5
next batch = 12 rows
```

The `exception` pattern catches an exception raised while evaluating
`run decode`. Catching it inside `with_pool` keeps the pool available.
If it escapes `with_pool`, the pool closes and joins the workers
before the exception reaches the caller.

### What if two workers fail at once?

Add 7 to the list of bad positions. Suppose one worker fails
at 7 and 11, and another fails at 5. Which exception would a
sequential loop raise? The one at 5. Can each worker send
just one answer?

Yes. Have each worker remember the smallest failing index it
has seen and the exception it caught there. The first worker
reports 7. It can forget 11 because 11 can never win. The
other reports 5. A lock lets one worker at a time update the
batch's answer. Either reporting order gives you 5 and the
same exception you would have caught in the sequential loop.

The first successful callback supplies a value to build the
array. A worker gets a reference to this array under the same
lock. It can then fill its positions without taking that lock
again. Once the batch ends, the caller gets an immutable copy
only if *all* callbacks succeeded. If they all failed, we can
raise the first exception without allocating a result array.

### What must happen before we can reuse a worker?

Suppose the worker for indices 9 through 11 reports a failure first.
The worker for 3 through 5 can still be running. Returning at this
point could select the wrong failure. Reusing the storage now could
also give the next batch a writer from the previous one.

Think of each position as having three states.

| State | Who can use the position? |
| --- | --- |
| Unclaimed | A worker can acquire its chunk. |
| Owned | Only the worker that acquired it can write the outcome. |
| Published | The coordinator can inspect the outcome once the batch ends. |

These are states in the reasoning. The implementation needs no
per-position lock. A worker takes a chunk number by an atomic increment.
Two different live chunk numbers describe disjoint intervals. After
the batch the coordinator can see the whole result in index order or
raise the saved exception. On a single domain it can call the
sequential initializer directly.

The [pool](aurox/parallel.mli) has an abstract type. You can pass it
to `init`, but you can’t hand the library a replacement dispatcher
that quietly skips a job. Keep the handle inside `with_pool`. Only
its coordinating domain may submit work, one batch at a time. The
caller is responsible for those conditions. A worker can read the
same immutable input as another worker. They must never write the
same scratch buffer.

### A stronger test

Change the grain from 3 to 12. Failure 5 may prevent the sequential
path from ever evaluating 11. You get the same two lines. Now change
the first failing index to 0. The reported index should move to 0.
The contract tells us which result is observable. It promises no
particular list of callback invocations.

## One histogram, two schedulers

The [third example](examples/vox/bins.ml) uses the same pattern for
counting bytes. `Histogram.Make` is a functor, an OCaml module that
takes another module as an argument. Here the argument decides how
to schedule the work.

```ocaml
module Count = Aurox.Histogram.Make (Aurox.Scheduler.Pooled)

let () =
  let counts = Count.count ~jobs:4 ~grain:2 "mississippi" in
  Iarray.iteri (fun i n ->
    if n > 0 then Printf.printf "%c %d\n" (Char.chr i) n
  ) counts
```

```sh
(
  cd "$demo"
  ocamlfind ocamlopt -package aurox -linkpkg bins.ml -o bins
  ./bins
)
```

```text
i 4
m 1
p 2
s 4
```

Two workers might both encounter `s`. If each reads a shared count
of 2 and writes 3, we have lost an occurrence. Aurox gives each
range its own table of 256 counters. The coordinator merges those
tables after the workers finish.

### Follow one byte

Here is the entire calculation for the letter `s`.

| Range | Bytes | Local count | Total after merging |
| --- | --- | --- | --- |
| [0, 2) | mi | 0 | 0 |
| [2, 4) | ss | 2 | 2 |
| [4, 6) | is | 1 | 3 |
| [6, 8) | si | 1 | 4 |
| [8, 10) | pp | 0 | 4 |
| [10, 11) | i | 0 | 4 |

The running total never exceeds the number of bytes processed so far.
That observation proves a machine integer bound even in the worst case,
where the entire input consists of one repeated byte.

Now try a grain of seven. The first range contains `mississ`.
The worker reads the four bytes of `miss`, adds one to each of their
counters, then handles `iss` one letter at a time. Both occurrences
of `s` in the first group increment the same counter. The number of
full groups is `(hi - lo) / 4`. The [traversal proof](vox/proofs/Traversal.antt)
shows that every read fits and that the tail begins at the first
unread byte. The result agrees with a one-byte scan.

### Swap the implementation

In your copy of `bins.ml`, change `Aurox.Scheduler.Pooled` to
`Aurox.Scheduler.Fresh`. Recompile. Which line of the histogram
proof has to change?

None. Each scheduler satisfies the same [range contract](vox/proofs/Ranges.antt).
Visit consecutive slices that together give back the input. Publish
the results in slice order. The [histogram proof](vox/proofs/Histogram.antt)
uses those facts. It never mentions the worker mailboxes.

The [ML signature](aurox/scheduler.mli) describes the shape of a
scheduler. A module of that shape can still skip a slice. A new
implementation must establish the range contract before we can carry
over the guarantee. This edition checks the two implementations
included with Aurox.

Run all these examples and the scheduler substitution with a single
command in the checkout.

```sh
dune build @examples/vox/examples --profile release
```

The grain of two makes the arithmetic visible. The command-line
histogram defaults to 65,536 bytes per range. At eight bytes per
counter a private table occupies about 2 KiB before runtime overhead.
Tiny grains can make the tables larger than the data you’re counting.

## Break a formula

We need one chunk per full group of `grain` elements, plus one more
for any leftover elements. You might recognize this ceiling division
formula.

```ocaml
(n + grain - 1) / grain
```

Try it when the input has two elements and the grain is the largest
positive integer. The mathematical quotient is one. On a 63-bit
OxCaml `int`, even the intermediate addition is too large.

Let Vox look for such an input. Put the formula into a file of your
own, `chunks.ml`, and say which arguments make sense.

```ocaml
let positive n grain = 0 <= n && 1 <= grain

let chunks n grain = (n + grain - 1) / grain
[@@vox.requires positive]
```

```sh
vox diagnose chunks.ml --run
```

Expect exit status 1, `V110`, the place of the addition and a
counterexample.

```text
chunks.ml:3:23: V110 chunks with n = 1, grain = max_int fails because 1 + max_int wraps to min_int. Native call produced 1.
```

Vox found a smaller input than ours. `--run` compiles the file and
calls the function with that input. The compiled function returns 1,
which is the right count. That is luck, because the subtraction wraps
back. With two elements the same function returns -1.

### Put the subtraction first

[This version](examples/chunks/chunks.ml) is safe.

```ocaml
let positive n grain = 0 <= n && 1 <= grain

let chunks n grain = if n = 0 then 0 else 1 + (n - 1) / grain
[@@vox.requires positive]
```

Set aside the first element of a nonempty input. The quotient now
counts how many more chunks have to begin. For a positive grain,
`(n - 1) / grain` is at most `n - 1`, so adding one is safe.
The separate empty case makes the subtraction safe too.

```sh
vox diagnose chunks.ml --run
vox check chunks.ml
```

The first command finds no problem now, and the second proves that
`chunks` is safe for every input that `positive` allows. Take the
empty case away, and both still pass, though an empty input then gets
one chunk. Nothing overflows, and no rule says how many chunks there
should be. A type error, a timeout or a failed proof search would tell us
something different from a counterexample. Read the category as well
as the exit code.

### Bring the error into an editor

An editor can start `vox lsp` at the project root and exchange language
server messages over standard input and output. For a terminal test of
the same unsaved-buffer path, run

```sh
sed 's@1 + (n-1) / grain@(n + grain - 1) / grain@' \
  lib/parallel.ml | vox diagnose lib/parallel.ml --stdin --json
```

The JSON says `"proof": false`. The editor has checked an edit.
Only a successful clean replay can produce release evidence.

## Replay a proof from source

The examples so far need no proof assistant at runtime. To examine the
evidence behind the library, we need the same source tree and the
tools that can check it. Here is the route from a clean checkout to
the first result you can independently inspect.

### Who writes the proofs?

When you call `Aurox.Parallel.init`, you inherit the library’s
argument about the workers. You still have to show that your callback
meets its requirements. In the squares example each multiplication
fits because the largest index is nine. If the length comes from a
file, that argument changes.

The **library author** states the contract and supplies a reusable
proof. For example, [the partition proof](vox/proofs/Partition.antt)
explains why the ranges cover the input exactly once. Changing the
way workers claim ranges puts that obligation back on the library
author. The caller can keep using the same result if the contract
still holds.

The **application author** states the extra promise their program
makes. In the TypeSec chapter we’ll ask why a secret match can
never displace a visible one. A scheduler proof can tell us that
results keep their order. It takes a [second argument](vox/proofs/RecallPrefix.antt)
to show which rows are visible.

**Vox** reads the typed program and generates routine proof cases.
For machine operations Vox also generates proof obligations even
without a marker. [An open goal](GUIDE.md#finish-an-open-goal)
can be completed in a companion file with `proof_f` for function
`f`. A separate `law_f` can state an additional property.
Vox enumerates 52 inputs of the TypeSec policy and proposes
reflexivity for each. Each step succeeds only if the computed answer
and the separately written rule reduce to the same term. For more
involved claims, an author writes an induction or another argument in
[AnTT](vox/proofs/). The [Lean arithmetic check](vox/suite/check.lean.in)
also uses existing [LeanOx lemmas](proofs/Scheduler.lean).

An AI assistant can draft a proof, just as it can draft a function.
The same review and kernel checks apply. A kernel can tell you that
the proof establishes the statement. It takes a reviewer to notice
that the statement promises less than a caller needs.

### Add the Lean comparison

The root project checks Lean as well as AnTT. Install the
[Lean toolchain manager](https://github.com/leanprover/elan) and
make its binaries available in this shell. From the Vox root, run

```sh
export PATH="$HOME/.elan/bin:$PATH"
elan toolchain install "$(cat lean-toolchain)"
lean --version
lean proofs/Scheduler.lean
```

This edition pins Lean 4.37.0. The final command checks the partition
laws alone. The Vox replay later adds the connection to the compiled
arithmetic.

Use the AnTT settings from *Getting started from a blank directory*.
For a full checkout, the Lean comparisons are `count_ok`, `range_ok`
and `partition`. They check the number and endpoints of chunks and
how the chunks cover an input. The library, application and command
line programs link no proof assistant.

### Check, then inspect

```sh
vox doctor
make vox-check JOBS=8
```

`doctor` checks that the compiler and AnTT are present and work.
`make vox-check` copies the sources, builds the copy and reads the
library from the compiler’s own typed output. It runs the native
code against the model and checks that 189 deliberate edits are
refused. Both AnTT kernels then check the proofs, and refuse 35
changed programs. Lean and `leanchecker` check the scheduler facts.
It prints a report only if every part has passed. The assembled
model, the changed programs and the logs are in `_build/suite`.

For a shorter tour, look at three contracts.

```sh
vox explain Aurox.Parallel.init
vox explain count
vox explain histogram_ok
```

The first describes the contract for the immutable array. The second
shows the conditions that the histogram client needs. The third prints
the exact elaborated statement accepted for the theorem named
`histogram_ok`. Read the [definition of the theorem](vox/proofs/Histogram.antt)
beside it. `private_access` justifies a byte lookup inside a validated
range. `checked_reduce` accounts for the sum of the finished bins.

### Follow one operation

Start at [`Parallel.chunks`](lib/parallel.ml#L14). A call to
`make vox-check` leaves the model in `_build/suite`.

In `Lib.antt`, find `chunks` and look for the zero test before the subtraction. That
test tells the proof which path may use `n - 1`. A renamed local
variable needn’t change the result. A new definition of `min` with the
same spelling could change it. The inspector uses the compiler’s
resolved identifiers. A comparison of source text alone would miss
that distinction.

### Change the scope

A package author who only wants the library can use the `aurox`
folder by itself. It is an ordinary Dune project that needs no
prover to build. Its scheduler is shared with LeanOx through a
link, so copy it with `cp -RL aurox /path/to/yours`.

`vox check` with a file or a folder checks your own code. The
163 AnTT claims of `make vox-check` are about Aurox, the streaming
reader and TypeSec recall. Three of its claims are also checked
in Lean.

### Reproduce a release

Download the [release files](https://github.com/querygraph/vox/releases/tag/v0.8.1)
and compare them with the published checksums.

```sh
downloads=$(mktemp -d "${TMPDIR:-/tmp}/vox-0.8.1.XXXXXXXX")
(
  set -eu
  url=https://github.com/querygraph/vox/releases/download/v0.8.1
  for file in aurox-0.8.1.tar.gz vox-0.8.1-darwin-arm64.vsix \
      vox-0.8.1-darwin-x64.vsix vox-0.8.1-linux-x64.vsix \
      vox-antt-linux-amd64.tar.gz vox-antt-debian-sources.tar vox-gmp-sources.tar SHA256SUMS
  do
    curl -fsSL --retry 3 "$url/$file" -o "$downloads/$file"
  done
  cd "$downloads" && shasum -a 256 -c SHA256SUMS
)
```

A checksum says that you have the published bytes. For evidence of
your own, check out the tag and follow the same section of the Guide
there. The [release report](https://github.com/querygraph/vox/blob/main/VOX_BENCHMARKS.md#replaying-the-081-downloads)
records the runs on both hosts.

In this checkout `make vox-release JOBS=8` runs every check that a
release needs: the tests of the command, the reviewed proofs, all
examples, the policy, this Guide and the extension. The image with
AnTT can be [assembled again](tools/portable/README.md) from pinned
parts, and `_build/default/vox/dev/dev.exe library FOLDER` makes the
archive of Aurox. A Mac gives the released bytes. On Linux `gzip`
compresses differently, so compare the output of `gzip -dc` there.

## The first visible result

Ask a notebook for the first note about a project. The search index
finds three matches, A, B and C, in that order. A is secret. You have
permission to read B and C. Which note should the notebook show you?

Suppose the index takes one match and then checks your permissions.
You get an empty page. Remove A and repeat the search. Now you get B.
You have learned something about a note you cannot see.

The fix is to count *visible* notes. In our
[TypeSec example](examples/typesec/recall.ml), a decision returns
`Some id` or `None` for each candidate. The workers may decide C
before B. Aurox gathers the decisions in input order. B wins in
both searches.

```ocaml
let search ?pool ~jobs ~grain ~limit ~ceiling rows =
  Aurox.Ordered.filter_map ?pool ~jobs ~grain ~limit (decide ceiling) rows
```

The limit bounds the length of the answer. Every row still gets a
decision, even with a limit of zero. This matters for cost and for
errors. If a later callback raises, the search can fail even after
enough earlier rows have passed.

Run the example from the Vox checkout. Its policy tables are included.

```sh
opam exec --switch=5.4.0+ox -- dune exec --profile release \
  examples/typesec/test_recall.exe
make vox-check JOBS=8
vox explain Recall.decide
vox explain recall_hidden
```

The test compiles a [pinned policy module](examples/typesec/README.md).
It checks 512 combinations of labels and decisions. It then compares
18,432 searches with 2,048 searches over visible rows alone. Try
changing the example to apply the limit before the decision. The
three-note test catches the mistake.

Now make a second copy of B. Ask for two answers. A finishes last.

| Rank | Note | Finishes | Decision | Answer so far in rank order |
| ---: | --- | --- | --- | --- |
| 0 | A | Fourth | Suppress | Empty |
| 1 | B | Third | Reveal | B |
| 2 | B | First | Reveal | B, B |
| 3 | C | Second | Reveal | B, B |

Read the last column from top to bottom. Both occurrences of B
survive. A set of IDs would lose one. Taking the first two workers
to finish would give B and C.

### Follow A through the proof

Give A every advantage except clearance. It belongs to this space,
is out of quarantine, is valid, has yet to expire and is allowed for
this purpose. The first table we consult returns `Visible`. That
sounds final. There is one more question. Can this reader see a
secret note?

The [label table](examples/typesec/verified.ml) compares A's level
with the reader's. A secret note exceeds internal clearance. A direct
lookup might acknowledge the note with a redacted stub. That stub
would tell us A matched our search. So the search passes `false` for
reporting. The [disclosure rule](vox/proofs/Policy.antt) gives
`Suppress`, and the [callback](vox/proofs/Recall.antt) returns
`None` before any limit is spent.

Change that one answer in an unsaved buffer.

```sh
policy=examples/typesec/verified.ml
sed 's/false, false -> Suppress/false, false -> Redact/' "$policy" |
  vox diagnose "$policy" --stdin
```

V103 points at `Redact` and gives the two arguments. In this client,
both `Redact` and `Suppress` map to `None`. Our three-note test alone
would miss the difference. The table has a stronger promise of its
own. Vox checks the 52 branches against independent rules and asks
AnTT to reject the changed disclosure equation.

Read [`recall_hidden`](vox/proofs/RecallPrefix.antt) from the last
line up. The premise is about the inserted rows themselves. Vox
derives that each one yields `None`. Now the [collector's proof](vox/proofs/Selection.antt)
applies. The two answers agree at every limit, including zero.
Existing rows and their order must stay fixed. A search engine
that reranks B and C when A appears needs a different argument.
This theorem assumes total decisions and truthful facts. It says
nothing about the time the search took or what the notebook wrote
to a log.

### Where did three MiB go?

In [Vox 0.2.0](benchmarks/recall/README.md), a search for eight
visible IDs among 131,072 rows allocated about three MiB more at
eight jobs than at one. Why? Look at the
[initializer at the time](https://github.com/querygraph/vox/blob/v0.2.0/lib/parallel.ml).
For each decision it used a word for a slot and two for the outcome
before it constructed the result array. On a 64-bit machine, that’s
24 bytes per row. Multiply by 131,072 and you get exactly three MiB.

We can ask the workers to publish fewer answers. Can they also stop
reading earlier?

## When a full answer can still fail

Imagine three workers. Give the first four rows to one, the next
four to another and the final row to the third. Suppress A again.
Ask for two results.

| Input ranks | Rows | First two visible IDs in this range |
| --- | --- | --- |
| 0 through 3 | A, B, B, C | B, B |
| 4 through 7 | D, E, F, G | D, E |
| 8 | H | H |

C has two visible predecessors in its own range. Wherever that
range starts in the input, C cannot enter the first two answers.
F and G have the same property. Each worker can keep two answers
and discard the rest. The coordinator reads the ranges in order and
applies the limit once more. It gets B, B.

Now suppose C and D are damaged. The first worker already has B, B
when it reaches C. Stopping there would leave D as the only failure.
Try [the fourth example](examples/vox/prefix.ml).

```ocaml
exception Bad of string

let rows = [: "A"; "B"; "B"; "C"; "D"; "E"; "F"; "G"; "H" :]
let read id = if id = "A" then None else Some id

let broken = function
  | ("C" | "D") as id -> raise (Bad id)
  | id -> read id

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let search limit f =
      Aurox.Ordered.filter_map ~pool ~jobs:3 ~grain:4 ~limit f rows in
    List.iter (fun k ->
      match search k broken with
      | exception Bad id -> Printf.printf "limit %d failed on %s\n" k id
      | _ -> failwith "expected a failure") [2; 0];
    print_endline (String.concat ", " (search 2 read)))
```

```sh
(
  cd "$demo"
  ocamlfind ocamlopt -package aurox -linkpkg prefix.ml -o prefix
  ./prefix
)
```

```text
limit 2 failed on C
limit 0 failed on C
B, B
```

The worker records its first exception and finishes the range.
C wins both times because its input index is smaller than D’s.
The third call reuses the same pool with a working reader.
Change `~grain:4` to `~grain:1` and then change `~jobs:3` to
`~jobs:1`. All three lines should stay the same.

### Follow the three paths

[The implementation](aurox/ordered.ml) uses the same visitor for
two destinations. One domain prepends each hit to a list, then
reverses it once. Several domains scanning wider ranges put hits
into private arrays. Empty cells remain `None`. The last range
above needs just one cell. With one row per range, a separate
array for each row buys nothing. The ordinary initializer already
gives us one slot per decision.

```sh
vox explain packed_prefix
vox explain selection_result
vox explain range_hidden
```

[`packed_prefix`](vox/proofs/Packing.antt) allows the coordinator
to ask for any prefix up to the original limit. After finding one
hit in a sparse range, it can ask the next range for just one more.
[`selection_result`](vox/proofs/RangeOrder.antt) compares each of
the three paths with a single sequential traversal. Its result can
be a list or an exception. [`range_hidden`](vox/proofs/RecallRanges.antt)
goes back to the TypeSec example. Even if one search runs on a
single domain and the other uses a pool, adding rows the reader
cannot see leaves the returned list unchanged.

### Measure the change

The measurements used two libraries, built from this checkout and from
the 0.2.0 sources. The [scripts](https://github.com/querygraph/vox/tree/v0.7.2/benchmarks/recall)
are at the tag of Vox 0.7.2.

Look for `mixed-512-8` in the first run. The grain is 512 and
the limit is eight. A group of 512 rows contains exactly eight
visible IDs. Across 256 ranges the workers can publish at most
2,048 hits. Compare that with 131,072 per-row decisions. The
[paired measurements](benchmarks/recall/README.md) include pool
creation, the entire search and a check of every result.

At eight jobs on the development Mac, one sparse search allocated
about 65 KiB, down from 4,134 KiB. On Linux the new version took
17% of the previous elapsed time for the same group of searches.
The grain matters. With one row per range the two versions still
publish a slot for every row, and the new one was slightly slower
on this workload. Try the comparison on your own ranking before
choosing a grain.

## From a TypeSec agent to a Vox proof

The [TypeSec vault](https://github.com/querygraph/typesec) has two
reasonable answers to a public reader. Ask for a listing. A stub
can say that a record exists. Ask which notes contain *espresso*.
A stub would now say that a particular hidden note contains that
word. That is why a content search has a stricter disclosure rule.

For the [VS Code walkthrough](GUIDE.md#run-typesec-inside-vs-code)
you already have these programs. This chapter goes inside
the two agents and into the selector proof. Use a source checkout
to follow the commands below.

### Run the two agents

Install this edition of `aurox` in your OxCaml switch as described
earlier. These agents need Dune 3.22 or newer and the `re` library.
From the Vox root, run the following commands. Skip the clone if
you already have TypeSec 1.1.0 next to Vox.

```sh
opam install 'dune>=3.22' re
git clone --branch v1.1.0 \
  https://github.com/querygraph/typesec.git ../typesec
```

Building the [whole TypeSec package](https://github.com/querygraph/typesec/blob/v1.1.0/oxcaml/README.md)
also needs the development libraries listed there. To try just the
two agents, use the targets below. They run without a prover.

```sh
(
  set -eu
  cd ../typesec/oxcaml
  dune exec examples/memory_agent/memory_agent.exe
  TYPESEC_VOX=1 dune exec examples/vox_memory/vox_memory.exe
  TYPESEC_VOX=1 dune runtest examples/vox_memory vox/test
)
```

The first agent tries a write as a reader. TypeSec denies it.
The keeper remembers “Alice prefers espresso”. An internal lookup
returns the sentence. A public listing has zero hits and one
redacted item.

The second agent works with three records. Newer records rank
first. It remembers C and B, asks for one public text match,
then inserts the internal record A ahead of both and asks again.

The reader already knows A’s ID. The agent calls
`Vault.recall_ids_at` with that ID and checks that the only result
is the same stub the reader saw in the listing. Now the agent asks
for “espresso” instead. The reader gets B and **no stub**. The
agent checks the audit event for each read, including the lookup
that prints no line of its own.

```text
Reader write denied
Public listing returned B, C and one redacted stub
Public text search returned B, with or without A
Internal text search returned A
Inline, fresh and pooled searches agree
```

The agent builds a vault with `Typesec_vox.create_vault`. A
wrong-space read stops before the store. For an authorized text
query, the vault supplies the ranking and its exact visibility
rules. `Typesec_vox.freeze` copies identifiers, labels and five
eligibility facts to an immutable array. The workers receive no
note text. Vox selects the IDs. The vault finds each occurrence in
the same ranking, rechecks the facts and clearance, then returns
the contents and records an audit event.

The example compares the whole reply with a second vault using
sequential selection. A faulty selector that requests a hidden
record fails the vault check. One that simply omits B can still
give an incomplete answer. This is why we prove prefix equality
as well as the absence of hidden IDs. The proof begins with the
ranking the store supplies. The choice of candidates, clocks,
policy, capabilities and audit remain with TypeSec.

### What did the agent pay for?

Suppose the store finds 8,192 notes that match “espresso”. We
want eight answers. Only one note in 64 is public. How many notes
does the vault prepare for Vox?

All 8,192. The first eight public notes are at positions 0, 64,
128 and so on through 448. But `Typesec_vox.freeze` has already
calculated the visibility facts for every candidate before
`Recall.search` gets to inspect the first row.

On both machines the full sequential read allocated about
3,916 KiB. The eight-domain Vox read allocated about 5,071 KiB.
Preparing the array alone used 1,152 KiB. Searching it took
about 11 KiB, including a new pool. The earlier comparison
of two collectors started with the array in hand.

When you choose a backend, [measure the whole query](benchmarks/recall/VAULT.md).
A worker pool can serve another request. The visibility facts
for the current request depend on its space, purpose and time.
A note can expire even when no one has changed the store.

### Start with the wrong answer

Try a mistake that keeps every returned ID the same. From the Vox
checkout run

```sh
file=examples/typesec/recall.ml
sed 's/disclosure within false/disclosure within true/' "$file" |
  vox diagnose "$file" --stdin
```

The program now requests a stub. For an internal record under a
public ceiling, `V104` reports that the rule requires `Suppress`
and the caller gets `Redact`. Both branches in this caller discard
the record. A test of the returned list cannot see the error.

Vox extracts the actual field and parameter identities, reporting
flag, groups of constructor alternatives and return branches from
the native annotation. [The operand proofs](vox/proofs/Operands.antt)
establish the refusal reason and disclosure separately.
[The pattern proofs](vox/proofs/Patterns.antt) show how each
possible constructor reaches a branch. They include the redaction
case, even though the correct search never requests one.

### Read an application proof

Here is the end of [SourceRecall.antt](vox/proofs/SourceRecall.antt).
The author wrote this proof once. Vox supplies the typed decision
and the evidence that connects it to the native program.

```antt
  source_hidden : (err : E) (c : Clearance) (k n m : ℕ) (f g : ℕ → Candidate A)
    (left right : Option (Outcome (List A) E)) →
    Selected (sourceAt err c f) n k left → Selected (sourceAt err c g) m k right →
    InsertDenied c (ranked f zero n) (ranked g zero m) →
    left ≡ right
  source_hidden err c k n m f g left right a b edits =
    via_source err c f n k left a
    ∙ recall_hidden c k n m f g (some (sequential (callbackAt c f) zero n))
          (some (sequential (callbackAt c g) zero m)) refl refl edits
    ∙ sym (via_source err c g m k right b)
```

Take the two input rankings `f` and `g`, with lengths `n` and
`m`. Their common limit is `k`. The two `Selected` premises describe
possible results from our parallel implementation. `InsertDenied`
says that the second ranking comes from the first by inserting
inaccessible occurrences. We must prove `left ≡ right`.

Read the last three proof steps in order.

1. `via_source` connects the first parallel answer to a simpler
   reference search on `f`.
2. `recall_hidden` shows that adding the inaccessible rows leaves
   that reference answer alone.
3. `sym` reverses the second `via_source` equality. We arrive at
   the parallel answer on `g`.

The symbol `∙` joins adjacent equalities. The two schedules need
never agree. A different ranking of the old rows would break the
middle step.

### Check both implementations through Vermod

Vermod offers two ways to check the memory decisions. Both give
the same Rust and OxCaml tables on these inputs.

| Path | What an author writes | What the check does |
| --- | --- | --- |
| slean and LeanOx | Lean functions and laws | LeanOx elaborates and checks the source. slean replays the export. Vermod generates the two host modules. |
| Rattle and Vox | Total Rattle functions, shared AnTT definitions and an OxCaml caller | Rattle proves its contracts and a closed client. Vox checks the typed tables and the arguments, branches and parallel collection in the caller. |

[Rattle and Vox setup](https://github.com/querygraph/vermod/blob/9484a5e5cf72d64d06bd55fc7036d9dcd5ccc104/antt/README.md)
requires the bootstrapped Rattle compiler and Bazel for the Rattle
side. An existing compiler is enough. With the tools ready, go to
the TypeSec root and run

```sh
python3 scripts/verify_modules.py --pair rattle-vox
```

Vermod makes a small Rattle program that would return the number
of any mismatched row and requires a proof that its return value
is always zero. This covers 16 pairs of labels, 32 combinations
of eligibility facts and four disclosure cases. The OxCaml side
uses `vox prove --recall` of Vox 0.7.2 with the very same AnTT specification.
Later versions check a rule about these tables [in OxCaml](GUIDE.md#follow-the-proof).
The extra law says that all three observed tables obey it.
In this run the two AnTT kernels check 81 recall claims and that
one law. No Lean process runs. To compare the two paths, install
the Lean tools as well and pass `--pair both`.

### Which demo should we move next?

The first row is working today. Each later row suggests a specific
next proof. Some require new typed readers or a model of state.
Keep a side effect outside a proof until the model accounts for it.

| TypeSec example | Proposed boundary | First test of the promise |
| --- | --- | --- |
| `memory_agent` and `vox_memory` | Ordered content search on frozen metadata | Insert a hidden match before B. The public prefix stays fixed. |
| `core_capability` | Permission implication on a fixed snapshot | A read permission alone cannot authorize a write. |
| `rbac_agent` | Role expansion with a fixed policy | Add an unrelated role. The decision stays fixed. |
| `odrl_agent` | The precedence of prohibitions in a fixed context | Try a grant and a matching prohibition together. |
| `memory_consolidation` | Join of source labels on a proposed plan | Adding a more sensitive source cannot lower the output label. |
| `graph_policy_schema` | Validation of a decoded policy | Delete a required field and reject the request. |
| `company_graph_grust_sail` | Capability check before a graph update | A refused request produces no update plan. |
| `provider_integrations` | Normalize a provider result | A missing decision cannot become an approval. |
| `did_messaging` | Bind an authenticated sender to the policy subject | Supply a different subject and refuse the request. |
| `typedid_agent_communications` | Decide a route from verified identity metadata | A recipient mismatch prevents delivery. |

For the two messaging examples, authentication is an input to
these proposed proofs. The examples would still rely on their
identity and transport libraries. For all of them, copy the
discipline of the first project. State the rule independently,
name a change that should break it and check that the intended
obligation fails.

## The boundary of a promise

Return to messages 5 and 11. Our array initializer can give each
message a fixed position. A reader with a reusable buffer faces a
harder question. Can it fill tomorrow’s batch while someone still
has a reference to today’s bytes?

The [streaming reader](lib/record_stream.ml) cuts a string on record
boundaries. It gives workers blocks of complete records. A line
longer than a block stays together. While the workers decode a new
batch, the coordinator may still be consuming the previous one in
order. The reader rotates storage only after the relevant borrowers
have finished. It can overlap decoding and consumption without
reordering the caller’s observations.

Suppose an earlier record refers to an undefined name and a later
one contains malformed JSON. If a worker raises as soon as it sees
the bad JSON, the user can get the wrong diagnosis. The decoder
instead represents a malformed record as a value. The coordinator
encounters the earlier error first. The proof uses a total decoder
with specified results and tracks the consumer’s state. It covers
the string source. Channel reads, the meaning of JSON and the
correctness of the decoder remain separate questions.

### A different question for Vermod

The first path in [Verified Modules](https://firstpair.org/read/vermod/)
starts with a Lean function and its laws. The build generates Rust
and OCaml implementations. In the second path, Vox starts with
the OxCaml implementation you will run. It extracts a model from
the native compilation and checks the model against a reviewed
claim. Both directions need a trustworthy translation.

Go back to the notebook. Which part of the answer depends on the
meaning of a security label? Which part depends on the order in
which workers finish? A change to the label hierarchy could change
who may read B. It leaves the rule for gathering decisions alone.

Try the [executable comparison](https://github.com/querygraph/vermod/blob/9fcd4f8c73fbb547e29eabeda0e4aebb821df9c1/examples/recall/ordered_recall.ml).
Find the generated disclosure function. Compare the `first_match` caller
with `matches`, which gives the limit to Aurox. A proof of the policy
leaves the application free to put the limit in the wrong place.
A proof of the gather operation leaves
the policy free to reveal the wrong row. Neither proof tells us if
the search index found every matching note. Those are three distinct
questions a reviewer should be able to ask of the running system.

### Read the trust statement

The compiler and its native annotations, Vox’s translation, the proof
tools and the runtime all matter. In particular, the scheduler model
assumes atomic claims, visibility at synchronization, successful
resource acquisition and a well-behaved callback. Both AnTT kernels
check the selected claims without admitted axioms or native extensions.
The Lean comparison reports its own axiom sets. A change to that list
deserves review.

A proof about an extracted model does not make the entire compiler,
operating system or executable verified. Read the
[architecture and assumptions](ARCHITECTURE.md#vox) before depending
on a result. Check that the required operation is actually among the
reviewed bindings. Keep the exact statement, the assumptions and the
negative example together.

### An exercise for the next contributor

Hand a colleague the checkout and a working switch. Ask them to do
four things before looking at an implementation.

1. Use the public signature to predict which failure wins at 5 and 11.
2. Run the overflow example. Name the first operation that exceeds the
   target’s integer range and the inputs that trigger it.
3. Change the scheduler in the histogram client. Rerun the client and
   count the proof files they edited.
4. Read the proof report. Identify one guarantee a caller gets and one
   condition the caller must still supply.

Record the time to the first useful error, anything they had to guess
and the number of files changed. A good result is an explanation they
can give to the next person. The automated examples test the mechanics.
Only a reader can tell us where the explanation falls short.

### The design we are building

The following pages include the [design and executable plan](VERIFIED_OXCAML.md)
from this edition’s source revision. Use the checkboxes as a record of
what has been built. The ambition in the opening sentence is the goal
against which we measure the work.
