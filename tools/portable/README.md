# Portable AnTT for Vox

Vox checks ordinary OxCaml files on an Intel Mac, Apple Silicon Mac or
Linux x86-64 workstation with glibc. Start with the [VS Code
extension](../../editors/vscode/README.md). Its release VSIX contains
the complete checker. The [download installer](../../GUIDE.md#start-with-the-command-line)
uses the same VSIX from Terminal.
A user with an existing source installation can also download just
`vox-antt-linux-amd64.tar.gz` and set `VOX_ANTT_IMAGE` to the absolute
path to that compressed file.
Use the distribution's `SHA256SUMS` before installing a download.
**Vox: Check Setup** and `vox doctor --editor` both try a small native
compile and an independent AnTT check without reading user programs.

## What runs

The host runs `vox` and its own native OxCaml compiler. There is a VSIX
for each computer that `vox` runs on.
On Linux the C library is a part of `vox`, so it doesn't matter how old
the one on the computer is. The linker warns about functions such as
`getpwnam`, which `vox` never calls.

One Docker image works on all three systems. The [AnTT
overview](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md#L57)
explains the x86-64 Linux scope and overflow requirement. On Apple
Silicon the driver and compiler run natively and Docker runs the
x86-64 binaries under [emulation](https://docs.docker.com/build/building/multi-platform/#qemu).
There is no native ARM checker in this distribution.

[Portable replay](../../vox/kernels/check.ml) checks the archive, layer,
library and executable hashes against the [reviewed pins](../../vox/kernels/portable.json).
Docker loads a single local layer. The content-addressed tag names
the layer, and the command runs the inspected image by ID with pulls
disabled. A different image at that tag fails the check. No Dockerfile,
daemon socket, workspace directory or network access is given to the
proof process. The guest runs as UID 10001 with only a temporary
writable work area. Its lifetime ends with the command. The host's
Docker daemon, compiler, OS and local evidence storage remain trusted.

## Make a VSIX

`make vox-vsix` tests the extension and packages it with a `vox` for
this computer. With `VOX_ANTT_IMAGE` set to the released image it
also has the checker, after a comparison with the [pins](../../vox/kernels/portable.json).
Without the image it uses your own AnTT.

## Assemble a new image

This needs Git, curl, ar, xz, gzip and Docker. `RATTLE` is a clone with the
pinned commit, `ANTT_BIN` the directory with both existing Linux
executables, and `RUST_DOCS` the pinned Rust nightly's
`share/doc/rust`. The [input list](inputs.json) has the digest of
everything that goes in. The Rust notices of this image came from
nightly-2026-08-15 on Intel macOS. This never runs Cargo or builds
Rattle.

```sh
dune build --root . --profile release vox/dev/dev.exe
dev=_build/default/vox/dev/dev.exe
$dev image fetch _build/portable-inputs "$RATTLE"
$dev image build _build/portable-inputs "$RATTLE" "$ANTT_BIN" "$RUST_DOCS" _build/portable
```

Both commands first compare the names that Vox refuses in a program with
the words that AnTT keeps for itself at the pinned commit, and stop if
the two lists differ. `$dev words "$RATTLE"` makes that comparison alone.

With the current pins this gives the released image and source archive
byte for byte on a Mac. The `gzip` of Linux compresses differently, so
there the files inside are the same and the archive isn’t. It does not renew the pins. Review any
difference before updating them. Keep the compressed image beside the
separate `vox-antt-debian-sources.tar` in every distribution. That
archive contains the matching unmodified Debian source and packaging
files for BusyBox, glibc and GCC's runtime. Each source package can be
unpacked with `dpkg-source -x` on its `.dsc` file. The image includes
the Debian notices and common licenses in `/usr/share`, Rust and
AnTT notices in `/usr/share/doc/vox-antt` and the original AnTT
library and third-party notices in `/antt/library.tar`.

The program `vox` has libraries of its own inside. Their licenses are in
[THIRD-PARTY.txt](../../THIRD-PARTY.txt), which goes into every VSIX. GMP is one
of them, so `vox-gmp-sources.tar` must also be beside every release. Look at both when
a library or the compiler changes. `dev site` refuses a release without them.

`dev program` makes the copy of `vox` that goes to others. It takes out the folders
of the computer that built it, and refuses if one is left. For a build between two
releases, set `VOX_COMMIT`, and `vox --version` names it.

## Verify before shipping

Run `make vox-release JOBS=8` on each computer, then `make vox-vscode-test`
with `CODE` pointing to the installed VS Code command for the graphical
test in an isolated profile.

## Reproduce the TypeSec demonstration

[The demo](../../GUIDE.md#run-typesec-inside-vs-code) has a
[source archive](../../editors/vscode/example/typesec.tar.gz) of
TypeSec 1.1.0 with its license. [This script](../../editors/vscode/dev/typesec.sh)
compares it with a TypeSec clone. The graphical test runs the full
demo with `VOX_TEST_TYPESEC=1 make vox-vscode-test`.

To publish the HTML and downloads, use the [site builder](../../docs/start/).
