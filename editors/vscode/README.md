# Vox for OxCaml

Verify one top-level function without moving it to another file.
The compiler sees the whole module. Vox checks the selected
function, the helpers it uses and the predicates in its contract.
A separate panel names the code outside the proof.

[Start with a new Mac](https://querygraph.github.io/vox/#mac) ·
[Download the complete VSIX](https://querygraph.github.io/vox/) ·
[Use the same download in Terminal](https://querygraph.github.io/vox/#cli)

## First check

Run **Vox: Check Setup** in a trusted folder. You can do this
without opening a source file. Vox compiles a small native
object and asks both AnTT kernels to check a sample declaration.
If a tool fails, **Show Details** opens the Vox output channel.
This check never reads a program from the folder or gives it
a proof status.

1. Open a trusted folder in VS Code. Run **Vox: Open Volume Example**
   from the Command Palette. You can edit this private copy of the
   [volume control](example/volume.ml) without changing the original.
2. Click **Vox: Verify limit** above `let limit`, or put your cursor
   in the function and choose **Vox: Verify Function** from the
   Command Palette. **Vox: Select Function to Verify…** lists the
   functions in the file.
3. Look for **Ensures correct** in the Vox section of Explorer.
   `nonnegative` and `correct` are included. Printing and startup
   are outside the proof. **Vox: Open Generated AnTT** opens the
   generated module beside your code.
4. In `limit`, change `then 100 else level` to `then 99 else level`.
   Verify again. The Problems panel should point to the failure at
   input 101. Restore the line and verify the repair.

During verification the notification and Vox output channel show the
current step. On a fresh check Vox compiles the source, generates AnTT
and runs both kernels. Repeating an unchanged check can go straight
from the source and tool fingerprints to the saved proof record.

Try changing only the number in `display (limit 101)` to 37.
Verify `limit` again. Look for **Recompiled · identical AnTT proof**.
Vox compiled the new buffer and compared every generated AnTT
file and requested claim with the last successful run in this
editor session. The existing proof still applies to `limit`.
The new initializer remains outside its scope.

Change the comparison in `limit` from `>` to `>=`. The result
is still correct. The generated code changed, so both kernels
run again. Cancellation and a worker restart clear the in-memory
proof. Saved evidence for completely unchanged inputs persists.

You can check edits before saving. A check runs on a snapshot
of the editor buffer, adjacent `.mli` and `.antt` files, and the
provider specified in a saved `vox.project.json`. A change to an
input clears the result. Vox keeps local proof artifacts including
these source snapshots in the extension's workspace storage.
It never runs the application to find a counterexample.

**Safety** covers execution in the supported fragment under the
displayed conditions. A result predicate says which answer you want.
Functions without a direct claim have a separate status. A temporary
selection overrides `[@@@vox.only]` for this check. Unselected functions
can still have unproved obligations. Run the whole-file or project
check before shipping.

## Approve the rule

A proof can stay green after someone weakens the rule. Verify a
public function, then open **Review the rule** in the Vox view. Vox
lists each predicate and type behind the promise. Click one to read
it. If this is the rule you want, choose **Approve this rule**. Vox
shows the rule once more and asks. Nothing else can answer for you:
another extension or a task of the project gets the same question.

From then on, **Verify** compares the rule with your approval.
A new algorithm or a comment passes as before. If the rule itself
has changed you'll see **approved rule changed** above the function, even when
the proof passes. **Compare** opens the source you approved
beside the current one. Approve the new rule or go back.

Approvals stay in VS Code on this machine, outside your project.
They belong to one function in one file. Use **Vox: Forget the
Approved Rule** to remove one. To hold a build to the same rule,
choose **Copy the option for a build** and add
it to `vox check`. Vox compares definitions. It doesn't
decide whether two different rules mean the same thing.

## Run the TypeSec demo

[Start with a clean Mac](https://firstpair.org/read/vox/#typesec-from-scratch)
or try the small [search rule](example/privacy.ml) right away.
Choose **Vox: Open TypeSec Policy**, then **Verify search**.
Change `disclosure within false` to `disclosure within true`.
Check again. A search for hidden content now leaves a stub.
Look for the unproved `search false` case. Restore `false` and
verify the repair. This exercise only requires OxCaml and Docker.
You can reopen your copy without losing your work.

In the same OxCaml switch, add the libraries for these programs.

```sh
opam install --switch=5.4.0+ox 'dune>=3.22' re yojson zarith
```

On Linux, install libcurl and GMP development headers first.
The [Mac setup](https://querygraph.github.io/vox/#mac) includes them.

Run **Vox: Run TypeSec Demo** in a trusted folder. Read the public
and internal replies to an espresso search. Open either rejected
edit and compare it with the policy. Both AnTT kernels check four
rules about the released policy tables and the decision on one note,
for every input. The same tables decide in the programs. That a whole
search keeps the order and the limit is tested here, not proved.
Authority, clock, storage and audit remain outside the proof.

Expand **Native execution** to browse the eleven TypeSec programs
and their outputs. Use **Vox: Run TypeSec Example…** for a single
native program without a proof. No TypeSec checkout, account,
external provider or production data is needed. The command builds
the released fixtures in a temporary directory. It never runs the
project open in your editor.

## Install the extension

Use VS Code 1.93 or later, an OxCaml 5.4.0+ox switch with the native
assembler, and a running local Docker engine. In Extensions choose
**Install from VSIX…**, then select the file for your computer from the
[download page](https://querygraph.github.io/vox/#downloads). The development branch also has a smaller build for
contributors who already have the tools.

| Host | Local compiler and driver | AnTT in Docker |
| --- | --- | --- |
| Intel Mac | x86-64 | Linux x86-64 |
| Apple Silicon Mac | ARM64 | Linux x86-64 with emulation |
| Linux x86-64 with glibc | x86-64 | Linux x86-64 |

On Apple Silicon, enable x86-64 Linux container support in Docker
Desktop. This preserves [AnTT's stated verification scope](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md#L57).
Vox uses your OxCaml compiler to create the native annotations and
objects. The extension includes the Vox command, which is one OxCaml
program, both AnTT executables and the exact AnTT library. You can disconnect
from the network after installing it. There is no Rattle bootstrap
or separate Lean, Node, Dune, Findlib or Yojson installation
for this workflow.

Vox looks for the standard `~/.opam/5.4.0+ox/bin` directory and
searches PATH. Put an unusual switch or Docker CLI directory in
`binDirectories` in the optional tools file below. In a remote VS Code
workspace, install everything on the machine running the extension.

The first proof loads a local Docker image. Each fresh check sends
the generated proof, any companion and the pinned library to a temporary
container. It runs with a read-only root, no host mounts and no network.
The image stays in Docker for reuse. Unchanged checks validate local
evidence against the current input and tool hashes. The application
itself runs natively and needs no Docker engine or checker.

## Use an existing checker

**Vox: Checker** defaults to **automatic**. A configured AnTT installation
takes precedence. Choose **bundled** to use the VSIX image without
editing the CLI configuration.

Put machine-local tools in `~/.config/vox/tools.json`, or select
an absolute path with **Vox: Tools File** in user settings.
For a local Linux container, adapt these values.

```json
{
  "binDirectories": ["/home/me/.opam/5.4.0+ox/bin", "/usr/local/bin"],
  "RATTLE": "/home/me/src/rattle",
  "ANTT_CONTAINER": "vox-antt",
  "ANTT": "/home/vox/tools/antt",
  "ANTT_CORE": "/home/vox/tools/antt-core"
}
```

Use absolute paths. Shell expansion is disabled. To connect to a
trusted SSH host, add `ANTT_SSH` with the host alias and set
`ANTT_DOCKER` to the absolute Docker path on that host. This
sends the generated AnTT sources, any companion terms and the
pinned library to the host. Host keys must already be known and
batch login must work. A local container needs neither setting.

CodeLens runs only the navigation parser automatically. Disable
**Vox: Code Lens** to use just the command and picker. Checks
are cancellable. **Vox: Jobs** defaults to two. **Vox: Executable**
can point to a compatible standalone command instead of the
bundled driver.

## The code

The extension is written in TypeScript. The build checks the types and
compiles what goes into the VSIX.

`editors/core` has what every tool needs from VS Code. It holds the links above
functions, the results view, snapshots, approvals and cancelling, and
names no language. Vox shares it with Rox, a verifier for Rust. Change it
in grotto, then run `node editors/vscode/dev/core.ts` with the path of
that checkout. `editors/core.json` has the hash of each file.

[`language.ts`](language.ts) says what is particular to Vox, and
[`protocol.ts`](protocol.ts) decides what counts as a proof.
[`report.ts`](report.ts) has the types of what Vox prints.
[`manifest.json`](manifest.json) has Vox's own commands and settings.
The build makes `package.json` from it.

## Build locally

With Node.js 22.18 or later on PATH and the OxCaml switch, run

```sh
(cd editors && npm ci)
node editors/vscode/build.ts
code --install-extension _build/vscode/vox-0.8.1-darwin-x64.vsix
```

This runs the tests, builds the Vox command and makes a VSIX for this
machine. The name ends with its platform. To put the released checker
inside, set `VOX_ANTT_IMAGE` to the absolute path of
`vox-antt-linux-amd64.tar.gz` first. Without it, the extension uses
your own AnTT.
The example also works directly from the repository.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
vox functions editors/vscode/example/volume.ml
vox check editors/vscode/example/volume.ml --only limit
```

The CLI uses local checker settings from the same tools file
when you have no explicit AnTT environment or per-build record.
The CLI ignores `binDirectories` and never enables SSH from a file.
A regular build has a separate proof identity. To replay a partial
result, supply the same `--only limit` to `vox verify --module`.

To run the complete check, mistake and repair in a new VS Code
profile, run `node editors/vscode/test/try.ts`. Set `CODE` for another
VS Code. The test uses the VSIX that you just built and a private copy
of the example. It fails if the extension runs Python, Dune, Findlib,
Git, Cargo, Lean, SSH or an external AnTT. Set `VOX_TEST_EXTERNAL=1`
to use your own checker instead.
