# Vox for OxCaml

Verify one top-level function without moving it to another file.
The compiler sees the whole module. Vox checks the selected
function, the helpers it uses and the predicates in its contract.
A separate panel names the code outside the proof.

## First check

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

## Setup

Use a Mac or Linux host with VS Code 1.93 or later, Python 3,
OxCaml 5.4.0+ox, Dune and the dependencies in the
[Vox Guide](https://firstpair.org/read/vox/). The VSIX includes
the matching Vox driver. It uses the two external Linux x86-64
AnTT executables and the pinned Rattle source revision.
The extension does not build Rattle or require Lean.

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

## Build locally

From the repository root with Node.js and npm on PATH, run

```sh
python3 editors/vscode/build.py
code --install-extension _build/vscode/vox-0.1.1.vsix
```

The build runs the JavaScript tests and uses the pinned VSCE
packager. Set `VSCE` to a local VSCE executable for offline builds.
The example also works directly from the repository.

```sh
export PATH="$PWD/aurox:$PATH"
vox functions editors/vscode/example/volume.ml
vox check editors/vscode/example/volume.ml --only limit
```

The CLI uses local checker settings from the same tools file
when you have no explicit AnTT environment or per-build record.
The CLI ignores `binDirectories` and never enables SSH from a file.
A regular build has a separate proof identity. To replay a partial
result, supply the same `--only limit` to `vox verify --module`.

To run the complete check, mistake and repair in a new VS Code
profile, set `CODE` to the absolute path of the `code` command
or put it on PATH. Then run `python3 editors/vscode/test_host.py`.
The test uses the same VSIX you just built and a private copy of
the example. It needs both checkers.
