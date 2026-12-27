# Publish the Vox download page

The release host is the project site at
[querygraph.github.io/vox](https://querygraph.github.io/vox/).
Serve static files from the root of the separate `gh-pages` branch.
Only the sources of the page belong on `main`. Keep the original
headboard, the VSIX and the image byte-identical to their inputs.

## Local check

From the repository root, make the full VSIX as described in
[the packaging notes](../../tools/portable/README.md).
The following checks use a new temporary directory.

```sh
out=$(mktemp -d)
dune build --root . --profile release vox/dev/dev.exe
VOX_ANTT_IMAGE=/path/to/vox-antt-linux-amd64.tar.gz make vox-vsix
_build/default/vox/dev/dev.exe site _build/vscode "$out/vox" --preview
(cd "$out/vox" && shasum -a 256 -c SHA256SUMS)
sh docs/start/test-install.sh "$out/vox"
npx --yes http-server "$out" -a 127.0.0.1 -p 8080
```

The installer test uses the actual VSIX with a private home and
a local stand-in for the download. It tries a partial transfer,
a damaged archive, a second install and a modified example and
launcher. It also checks that another checkout cannot supply
the driver. It leaves the current account and its tools alone.

Open `http://127.0.0.1:8080/vox/`. Check the installer on a
fresh switch, both editor commands and the CLI. The scripts in a
preview still point to the public release. Give the CLI installer
the downloaded VSIX as a local path to test it before publication.

### Try the first check with a clean Mac switch

The compiler test builds OxCaml once. It uses a different opam
root from your normal switch. Start Docker before the last step.
The path in `out` above must still contain the preview.

```sh
scratch=$(mktemp -d "$HOME/.vox-test.XXXXXXXX")
(
  export HOME="$scratch/home"
  export OPAMROOT="$HOME/.opam"
  mkdir "$HOME"
  sh "$out/vox/mac-oxcaml.sh"
  compiler="$OPAMROOT/5.4.0+ox/bin"
  shasum -a 256 "$compiler/ocamlopt.opt" "$compiler/ocamlc.opt" > "$scratch/before"
  sh "$out/vox/mac-oxcaml.sh" --typesec
  shasum -a 256 -c "$scratch/before"
)
OPAMROOT="$scratch/home/.opam" sh docs/start/test-setup.sh "$out/vox"
```

The last command uses the local Docker socket and the new
compiler in another temporary home. It exercises the setup
check, the volume limit and a small disclosure policy. It
introduces and repairs a mistake in each, runs a native replay
of the broken policy.
It fails if a proof tool of the host or SSH runs through the test
path. The compiler remains in `$scratch` so
you can run the test again without a build. For an existing
Mac or Linux x86-64 switch with the TypeSec dependencies, run
`sh docs/start/test-setup.sh "$out/vox"` directly.

## Release check

Start from the tagged checkout. Make the archive of Aurox with
`_build/default/vox/dev/dev.exe library "$downloads"`, put the three
VSIX files, the image and the Debian sources beside it, and write
`SHA256SUMS` with `shasum -a 256`. Verify the seven files
together with the [normal release checks](../../GUIDE.md#reproduce-a-release).
Build into an empty destination using the actual release folder
in place of `$downloads`.

```sh
out=$(mktemp -d)
_build/default/vox/dev/dev.exe site "$downloads" "$out/vox"
(cd "$out/vox" && shasum -a 256 -c SHA256SUMS)
```

The builder checks the matching release hashes for the VSIX, image
and corresponding sources. It also checks the two installation
blocks in the Guide against `mac-setup.sh.in`. Both TypeSec
paths use `--typesec`. Preview mode permits a separate
editor version and skips external checksums. The embedded command
must still match the Guide. Publish the verified tree,
including `.nojekyll`, on the project branch. Keep earlier
versioned installers and VSIX URLs working for readers of prior
editions. Link the larger Debian sources archive from the same
GitHub release. Check the public site over HTTPS, compare all
downloaded bytes and run the installer with and without the local
archive. Test the final Guide, README and editor links.
