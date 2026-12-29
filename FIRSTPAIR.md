# The Vox Guide on First Pair

slug: vox
shelf: programming, querygraph
default_edition: full

## Source and publication

Vox owns the [tutorial](GUIDE.md), [programs](examples/vox/),
[design and build plan](VERIFIED_OXCAML.md), [cover and headboard](cover/),
[book manifest](book.build.json) and [typesetting](docs/book/). Both
portraits and the headboard should match the corresponding current
files in `~/icloud/art`. Inspect the lettering at full resolution
before any release. The author's address is `chiefscientist.org`.
When correcting a cover, replace its iCloud art original in place.
Check that the source and iCloud files agree byte for byte. Keep only
the corrected artwork in both locations.

First Pair owns the builder, public [catalog](https://firstpair.org/),
book readers, downloads, uploads and iCloud book delivery. Read
`~/src/firstpair/AGENTS.md` before publishing. Use a clean, pushed
commit of Vox and the standard First Pair toolchain.

## Test and build

Run from the Vox root with the [normal compiler setup](GUIDE.md).

```sh
make vox-guide
make vox-first vox-programs vox-circuit vox-bounds vox-parallel vox-arithmetic vox-station vox-data vox-optional vox-contracts vox-dispatch vox-records vox-album vox-pipeline vox-columns vox-inbox vox-timers vox-pools vox-duals vox-teams vox-settings vox-sensors vox-bands vox-quotas vox-inventory vox-pixels vox-workbook vox-parcel vox-shift vox-meter vox-panel vox-rows vox-levels vox-signal vox-defaults vox-window vox-limiter vox-ledger vox-turnstile vox-exposure vox-probes vox-negative vox-words vox-heat vox-edges vox-latency vox-offers vox-frames vox-counters vox-intake vox-telemetry vox-photos vox-tickets vox-radio vox-cinema vox-postage vox-fares vox-checkout
make vox-typesec TYPESEC=../typesec
for f in vox-cover.png vox-cover-smooth.png vox-headboard.png; do
  cmp "cover/$f" "$HOME/icloud/art/$f" || exit 1
done
"$HOME/src/firstpair/publishing/scripts/build-library-book.sh" --repo-root "$PWD"
```

The first test runs [the lookup exercise](examples/lookup/) with
no proof file before checking the independent handwritten rule.
Keep the safety check, the failing example, its explicit native
replay and the repair together in the Guide.

The test installs an isolated copy of Aurox, compiles each program
and checks its output. It also changes the histogram scheduler.
The additional [cross-repository check](examples/typesec/README.md)
needs a TypeSec clone containing the pinned policy revision. A regular
`vox check` builds the local copy and needs no external TypeSec clone.
The builder validates the excerpts and links, turns each tutorial
section into a chapter and appends the design from the same revision.
Links within the tutorial and design stay inside the book. Source
links point to the exact revision on GitHub. The builder checks
the EPUB thumbnail and first page against the original PNG. It
compares each displayed example in reading order with the manuscript
and resolves local anchors in the EPUB and both HTML readers.
Keep the original VS Code PNGs in `docs/book/screens`. Give each
one a unique caption on a line of its own. The reader checks
compare the captions, alt text, order and PNG bytes in the EPUB,
continuous HTML and chapter files. Check the figures on narrow
screens and in the finished PDF.
Review the PDF, EPUB, continuous HTML and chapter reader under
`docs/book/dist`. Keep generated files out of Git.

## Publish

Run a preflight on both Git checkouts and inspect the dry run.

```sh
cd "$HOME/src/firstpair"
python3 publishing/scripts/git_publish_preflight.py . "$HOME/src/vox"
publish_vox_guide() {
  npm run library:publish -- "$HOME/src/vox" \
    --title "The Vox Guide" \
    --kicker "Verified OxCaml with AnTT" \
    --accent "#085978" \
    --description "Start on a new Mac with VS Code or the command line. Verify an OxCaml function, break its contract and read the counterexample. Run eleven TypeSec examples and follow a vault search into its AnTT proof. Check a project in CI, compare parallel implementations and explore the Vox design and build plan." \
    --source "https://github.com/querygraph/vox" \
    --tags "Vox,OxCaml,OCaml,Aurox,AnTT,Lean,Rattle,TypeSec,Parallel programming,Formal verification" \
    --lang en "$@"
}
publish_vox_guide --dry-run --no-build --no-smoke --no-deploy --no-icloud
```

With authorization to publish, run `publish_vox_guide --no-deploy`.
The pushed First Pair commit deploys through its Git integration. The
flag avoids a second production deployment from the local Vercel CLI.
Confirm the published files and the versioned copies in `~/icloud/books`
match the build. Open the [reader](https://firstpair.org/read/vox/),
[chapters](https://firstpair.org/read/vox/chapters/),
[PDF](https://firstpair.org/vox/pdf/) and [EPUB](https://firstpair.org/vox/epub/).
Check both shelves and the catalog’s cover, source URL and edition
stamp. Verify that both repositories are clean and pushed. Use the
public reader URL in the release README.

## Published editions

[The Vox Guide 0.8.0](https://github.com/querygraph/vox/blob/3ad9f76e/GUIDE.md) installs
[Vox 0.8.0](https://github.com/querygraph/vox/releases/tag/v0.8.0) and
[proves a merge sort](https://firstpair.org/read/vox/#prove-a-merge-sort).
First Pair published it as `0.8.0-3ad9f76e` in
[f746445](https://github.com/firstpair/firstpair/commit/f746445).
It has 447 pages, 930 examples and nine screenshots. The public PDF,
EPUB and iCloud copies matched the build. The software and its tag
did not change.

[The Vox Guide 0.7.2](https://github.com/querygraph/vox/blob/7647e467/GUIDE.md) installs
[Vox 0.7.2](https://github.com/querygraph/vox/releases/tag/v0.7.2) and
[approves a rule in VS Code](https://firstpair.org/read/vox/#what-if-someone-changes-the-privacy-rule-too).
First Pair published it as `0.7.2-7647e467` in
[a54e65a](https://github.com/firstpair/firstpair/commit/a54e65a).
It has 374 pages. The public PDF, EPUB and iCloud copies matched
the build.

[The Vox Guide 0.7.1 in color](https://github.com/querygraph/vox/blob/02e73c78/GUIDE.md)
replaces all twelve screenshots and explains
[where the OCaml colors come from](https://firstpair.org/read/vox/#color-the-ocaml-code).
First Pair published it as `0.7.1-02e73c78` in
[187dc63](https://github.com/firstpair/firstpair/commit/187dc63).
It has 374 pages and 713 examples. The public PDF, EPUB, iCloud
copies and all twelve live screenshots matched the build. The
software and its tag did not change.

[The first Vox Guide 0.7.1](https://github.com/querygraph/vox/blob/v0.7.1/GUIDE.md) follows
[the release tag](https://github.com/querygraph/vox/tree/v0.7.1).
First Pair [published the full edition](https://github.com/firstpair/firstpair/commit/f651c6f1b2f724eaa8347378aa30732aaea7f9ba)
as `0.7.1-e5b7822e`. The 373-page PDF, the EPUB and both readers
keep 713 examples and twelve screenshots. The public PDF, EPUB
and iCloud copies matched the build. It adds
[how to review a changed rule](https://firstpair.org/read/vox/#has-the-promise-itself-changed).

[The illustrated Vox Guide 0.7.0](https://github.com/querygraph/vox/blob/21538b463bbc823e961b9bbecdbc6599262836ad/GUIDE.md)
follows [the Guide revision](https://github.com/querygraph/vox/tree/21538b463bbc823e961b9bbecdbc6599262836ad).
First Pair [published the full edition](https://github.com/firstpair/firstpair/commit/3a88bc241e2a87cd496db2b33345f746a75ee3d9)
as `0.7.0-21538b46`. Five screenshots show [the first check in VS Code](https://firstpair.org/read/vox/#start-with-vs-code).
Seven more follow [TypeSec from scratch](https://firstpair.org/read/vox/#typesec-from-scratch)
through the policy, generated proof and failed edit. The 368-page
PDF keeps every caption and the original pixels on pages 19–32.
The EPUB, continuous reader and 145 chapters preserve all twelve
images and 695 listings in order. We checked the live reader at
320, 390, 768 and 1280 pixels. All 170 public responses matched
the build, 19 links resolved and both iCloud uploads matched
the downloads. The fresh replay from the Guide reproduced all
five archives on the release tag.

The first [Vox Guide 0.7.0](https://github.com/querygraph/vox/blob/v0.7.0/GUIDE.md)
followed [the tag](https://github.com/querygraph/vox/tree/5e6c6037be6e184cc3512dd2f16d5688aa9512eb).
First Pair [published the edition](https://github.com/firstpair/firstpair/commit/acb96c84a1aa2cbb20ad7453f7625e8ba19459e6)
as `0.7.0-5e6c6037`. The PDF had 360 pages. Both HTML readers and
the EPUB preserved 694 listings. All 157 public files and 19 links
passed the live comparison, and both iCloud files matched.

[The Vox Guide 0.6.0](https://github.com/querygraph/vox/blob/v0.6.0/GUIDE.md) follows
[`0.6.0-045e9bfb`](https://github.com/querygraph/vox/tree/045e9bfb77e267ebda5512215476d59ed9e8221f),
the [tagged release](https://github.com/querygraph/vox/releases/tag/v0.6.0).
First Pair published the full edition in
[`9988d2f`](https://github.com/firstpair/firstpair/commit/9988d2fbc2b897fccc15ecfad419744629389a9c).
The PDF has 246 pages. The EPUB, continuous reader and
95 chapters preserve all 487 examples in order. The live
catalog lists Vox under Programming and QueryGraph. All 108
public responses matched the build, including the original
headboard. Both iCloud uploads matched the downloads.

We replayed the [lookup](https://firstpair.org/read/vox/#did-i-read-the-right-item),
[image rows](https://firstpair.org/read/vox/#which-row-contains-this-pixel),
[assertions](https://firstpair.org/read/vox/#can-vox-check-my-assertions)
and [neighboring readings](https://firstpair.org/read/vox/#where-is-the-previous-reading)
with the downloaded command. These exercises and the
[release commands](release/0.6.0.md) ran with Lean disabled.
Both AnTT kernels checked the repaired programs. The
[repository replay](VOX_BENCHMARKS.md#replaying-the-060-downloads)
also checks three scheduler statements with Lean.

[The Vox Guide 0.5.0](https://github.com/querygraph/vox/blob/v0.5.0/GUIDE.md) follows
[`0.5.0-c0be1166`](https://github.com/querygraph/vox/tree/c0be1166538de85e60641a195daff5b2c35b9d78),
the [tagged release](https://github.com/querygraph/vox/releases/tag/v0.5.0).
First Pair published the full edition in
[`8a7b589`](https://github.com/firstpair/firstpair/commit/8a7b58984d66f5cbff9bdc93b8d6cdb26c8abbe2).
The PDF has 187 pages. The EPUB, continuous reader and
68 chapters preserve 375 examples in order. The library
lists Vox under Programming and QueryGraph. Both iCloud
uploads matched the downloads.

We ran the [lookup](https://firstpair.org/read/vox/#did-i-read-the-right-item)
from the public reader with the downloaded command in a
fresh directory. The safety claim passed. Adding the result
condition found a two-item example and reproduced the mistake
in compiled code. The repaired lookup passed both kernels and
reused its evidence on a second check. The diagnostics ran
without the prover tools. The complete exercise and the
[release commands](release/0.5.0.md) ran with Lean disabled.
Read the [two release records](VOX_BENCHMARKS.md#replaying-the-050-downloads).

The previous [0.4.0 edition](https://github.com/querygraph/vox/releases/tag/v0.4.0) was
[`0.4.0-0ad1c29d`](https://github.com/querygraph/vox/tree/0ad1c29d22741ebf3ede70560bc49bb0aeccd53c),
the [tagged release](https://github.com/querygraph/vox/releases/tag/v0.4.0).
First Pair published the full edition in `35bc886`.
Commit `18ec0b3` keeps the library link when a book styles it.
The continuous and chapter readers, EPUB and PDF agree with
the release build. The PDF has 147 pages. Both HTML editions
and the EPUB preserve 294 code blocks in order. All 52 chapters,
their index and the continuous reader return to the library.
The Programming and QueryGraph shelves point at this edition.

The [first counter](https://firstpair.org/read/vox/#getting-started-from-a-blank-directory)
shows which files to write, which claims Vox generates and where
Lean runs. The [second traversal](https://firstpair.org/read/vox/#can-one-pass-replace-two)
introduces a law written in AnTT. The public archive built the
native counter and ran the two TypeSec agents from a temporary
installation. The EPUB and PDF in iCloud Books match the
downloads. That release's draft announcement stayed unpublished.

We followed the commands from the public 0.4.0 PDF in a
fresh checkout on macOS. The installed examples passed.
The replays with one and eight jobs, the packaged driver
and the final verification all passed. The rebuilt package
and proof archives matched the public downloads byte for
byte. See the [replay record](VOX_BENCHMARKS.md#replaying-the-040-downloads).

The previous 0.3.0 edition of [the Guide](https://firstpair.org/read/vox/) was
[`0.3.0-a0128813`](https://github.com/querygraph/vox/tree/a0128813a42bf1533dd0c7d8de348c254a42abb6).
First Pair published it in `a19e06b`. It adds the 40 completed checks,
the [release replay](https://firstpair.org/read/vox/#reproduce-a-release)
and the [cost of an authorized search](https://firstpair.org/read/vox/#what-did-the-agent-pay-for).
The public PDF and EPUB matched the local build and the files in
the iCloud Drive Books folder. The chapter and continuous readers
passed the desktop and phone checks. Both diagrams held their
columns down to 320 px. Commands copied from the PDF fetched all
four release files and checked out TypeSec 1.1.0. The browser
examples ran from the tagged releases with a temporary installation.

[The Vox Guide 0.3.0](https://firstpair.org/read/vox/) shipped from
[4ebed910](https://github.com/querygraph/vox/tree/4ebed9108afc381bb6c2203d893a597efea65b76).
First Pair published `0.3.0-4ebed910` in `d12f1d3`, followed by
the [Verified Modules comparison](https://firstpair.org/read/vermod/#one-rule-in-two-programs)
in `1b1d8a3` and the [TypeSec example](https://firstpair.org/read/typesec/#does-a-hidden-match-take-a-place)
in `42206e1`. Each PDF, EPUB and corresponding iCloud copy
matched its build. The cards, covers, chapters and continuous
readers passed the desktop and phone checks on both shelves.

[The Vox Guide 0.2.0](https://firstpair.org/read/vox/) was built from
[883c6eea](https://github.com/querygraph/vox/tree/883c6eea188b567fc2404a686308e39f4aa055d9).
The PDF and EPUB carry the stamp `0.2.0-883c6eea`. First Pair
published the full edition in `8437e91`. Both public downloads and
the iCloud copies matched the build. Both shelves link to the reader,
including [the TypeSec example](https://firstpair.org/read/vox/chapters/chapter-009.html)
and [the V5 plan](https://firstpair.org/read/vox/chapters/chapter-018.html).

The Vox Guide 0.1.0 was built from
[39967b5b](https://github.com/querygraph/vox/tree/39967b5b7dbcaee14c3b0826c4ca570eece50f5a).
The PDF and EPUB carry the stamp `0.1.0-39967b5b`. The release
README was updated after checking the public reader and the
[Vermod comparison](https://firstpair.org/read/vermod/#the-first-clerk-to-finish).
