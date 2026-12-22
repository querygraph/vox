# Portable AnTT for Vox

Vox checks ordinary OxCaml files on an Intel Mac, Apple Silicon Mac or
Linux x86-64 workstation with glibc. Start with the [VS Code
extension](../../editors/vscode/README.md). Its release VSIX contains
the complete checker. The [download installer](../../GUIDE.md#start-with-the-command-line)
uses the same VSIX from Terminal, including the Python runtime.
A user with an existing source installation can also download just
`vox-antt-linux-amd64.tar.gz` and set `VOX_ANTT_IMAGE` to the absolute
path to that compressed file. This last option needs the interpreter for the source installation.
Use the distribution's `SHA256SUMS` before installing a download.
**Vox: Check Setup** and `vox doctor --editor` both try a small native
compile and an independent AnTT check without reading user programs.

## What runs

The host runs its own native OxCaml compiler. Three private CPython
runtimes cover the host platforms. Only the selected runtime is installed
into VS Code's storage. The [runtime builder](runtimes.py) takes the
unchanged CPython executable and Python source modules from the
[Astral distribution](https://github.com/astral-sh/python-build-standalone/releases/tag/20260929)
and includes the matching licenses. The editor starts it in isolated
mode with the site directory and bytecode writes disabled.

One Docker image works on all three systems. The [AnTT
overview](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md#L57)
explains the x86-64 Linux scope and overflow requirement. On Apple
Silicon the driver and compiler run natively and Docker runs the
x86-64 binaries under [emulation](https://docs.docker.com/build/building/multi-platform/#qemu).
There is no native ARM checker in this distribution.

[Portable replay](../../vox/portable.py) checks the archive, layer,
library and executable hashes against the [reviewed pins](../../vox/portable.json).
Docker loads a single local layer. The content-addressed tag names
the layer, and the command runs the inspected image by ID with pulls
disabled. A different image at that tag fails the check. No Dockerfile,
daemon socket, workspace directory or network access is given to the
proof process. The guest runs as UID 10001 with only a temporary
writable work area. Its lifetime ends with the command. The host's
Docker daemon, compiler, OS and local evidence storage remain trusted.

## Reproduce a VSIX from a release

Use a clean matching checkout and the VSIX and source archive from
the same release. The recovery tool copies only the fixed payloads
after checking each digest. It never executes downloaded extension code.

```sh
export VOX_BUNDLE_DIR="$PWD/_build/portable"
python3 tools/portable/recover.py "$HOME/Downloads/vox-0.7.0.vsix" \
  "$HOME/Downloads/vox-antt-debian-sources.tar" "$VOX_BUNDLE_DIR"
make vox-vsix
cmp "$HOME/Downloads/vox-0.7.0.vsix" _build/vscode/vox-0.7.0.vsix
cmp "$HOME/Downloads/vox-antt-linux-amd64.tar.gz" \
  "$VOX_BUNDLE_DIR/vox-antt-linux-amd64.tar.gz"
```

Set `VSCE` to a local VSCE 4.1.1 command to package offline.
Without `VOX_BUNDLE_DIR`, `make vox-vsix` builds the extension for
contributors with their own runtime and prover. The release check
requires the full VSIX, matching image and matching source archive.

## Assemble a new set of inputs

Only the packager needs Python 3.11 or newer, Git, curl, ar, zstd,
Docker, Node.js and VSCE. Set `RATTLE` to a clone containing the
pinned commit, `ANTT_BIN` to the directory holding both existing Linux
executables, and `RUST_DOCS` to the pinned Rust nightly's
`share/doc/rust` directory containing `COPYRIGHT-library.html` and
`licenses`. The checked [input list](inputs.json) records the exact
binary digests, release URLs, Debian packages and source versions.
The Rust notices for this release came from nightly-2026-08-15 on
Intel macOS. Preparing a payload never runs Cargo or builds Rattle.

```sh
inputs="$PWD/_build/portable-inputs"
export VOX_BUNDLE_DIR="$PWD/_build/portable"
python3 tools/portable/prepare.py --inputs "$inputs" --rattle "$RATTLE"
python3 tools/portable/image.py --inputs "$inputs" --binaries "$ANTT_BIN" \
  --rattle "$RATTLE" --rust "$RUST_DOCS" --cargo "$inputs/cargo" \
  --output "$VOX_BUNDLE_DIR"
python3 tools/portable/runtimes.py --inputs "$inputs" --output "$VOX_BUNDLE_DIR"
make vox-vsix
```

The scripts do not renew the trust pins. Review any difference before
updating the policy. Keep the compressed image beside the separate
`vox-antt-debian-sources.tar` in every distribution. That archive
contains the matching unmodified Debian source and packaging files
for BusyBox, glibc and GCC's runtime. Each source package can be
unpacked with `dpkg-source -x` on its `.dsc` file. The image includes
the Debian notices and common licenses in `/usr/share`, Rust and
AnTT notices in `/usr/share/doc/vox-antt` and the original AnTT
library and third-party notices in `/antt/library.tar`.

## Verify before shipping

Run `make vox-portable-test` on a workstation with a local Docker
engine and the repository build dependencies. It checks the exact
packaged driver, cold and warm proofs, a broken contract, a repair,
a new proof, the parallel panel and a handwritten law about bands.
Run `make vox-vscode-test` with `CODE` pointing to the installed
VS Code command for the graphical test in an isolated profile.
Check that both machines reproduce every artifact in the release.

## Reproduce the TypeSec demonstration

[The demo](../../GUIDE.md#run-typesec-inside-vs-code) uses a
[source-only archive](../../editors/vscode/example/typesec.zip).
Recreate it from the pinned Git objects in local TypeSec and Vermod
clones. Both upstream licenses travel inside the archive. Use
`--write` only after reviewing a source update, then review
the pin in [the runner](../../editors/vscode/example/typesec.py).

```sh
python3 tools/portable/typesec.py ../typesec ../vermod
VOX_TEST_TYPESEC=1 make vox-vscode-test
```

The graphical test uses a private VS Code profile. It includes the
full eleven-program run and the single-program path, selects the
actual theorem and opens both rejected diffs. The regular editor
test deliberately blocks Dune. This extra run allows Dune and
ocamlfind for the native TypeSec dependencies.

To publish the HTML and downloads, use the [site builder](../../docs/start/).
