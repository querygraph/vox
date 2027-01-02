# Vox development handoff

## Resume · 2027-01-01 21:15 PST · Paused at V70

Paused at the user's request. No Vox job is running or scheduled by this
session. The design and plan are in `2a5abca`, the first checkpoint in
`840b61a`. Only the Vox documents on `main` are part of this push. The
release stays at 0.8.1. The last full test baseline is `f6f92f2`.

- **Verified so far.** Six paired offline lookups agreed. The comparison
  caught an omitted assertion, a swapped answer and the wrong store.
  The private fixture in `~/work/vox/lineage/clamp` is unchanged. Keep
  the original stores, replies and pending file intact for Rox's editor
  tests. Rox reported a follow-up view showing both checks as unknown
  per assertion. Its tests were pending at the last report.
- **Still unverified.** No live Vox proof or replay was run for the
  fixture. All six answers remain unknown. There is no native evidence
  attached to the history and no public Den change.
- **When work resumes.** Coordinate a free verification slot with Rat.
  Use the checkout build and run the five named questions and replay
  from the private README into new directories. Check the witness for
  the false equality implication, then run the
  [arithmetic exercise](VERIFIED_OXCAML.md#replay-the-starting-point).
  The earlier checkpoint below has the pins and evidence paths.

## Resume · 2027-01-01 · Follow an assertion from a test to a proof

**Checkpoint `2a5abca` on main.** The active goal is
[V70](VERIFIED_OXCAML.md#v70--follow-one-assertion). [The review](DESIGN.md#from-a-test-to-a-proof)
starts with three neighboring assertions in the arithmetic test. V71–V73
cover deriving a helper, finishing a single case and tracking revisions.
The earlier V68, V69, editor approval, opam and trust work below remains
open. The release is still 0.8.1. No push or publication.

- **Baseline.** Reviewed `e9f258a`, with the last full Intel Mac and Linux
  results at `f6f92f2` recorded below. This checkpoint changes documents
  only. Checked the 61 added local references, shell syntax of the V70
  exercise and `git diff --check`. No fresh Vox run or timings this turn.
- **Private experiment.** Rat (corat) and Rox agreed on the clamp cases.
  The local fixture and replay notes are in `~/work/vox/lineage/clamp/README.md`.
  Its workspace is pinned at `6b30a673e566a1123e2329199325f69d1357cf5f`.
  Keep this example private. The pins in `SHA256SUMS` were sent separately
  to both readers. `queries/saved/` has six paired replies from the
  private entries-v1 binaries. `answers.sha256` covers them and the draft.
  The comparison accepted all six and rejected omitted, swapped and
  wrong-store replies. Rat checked all three selector bindings. Rox kept
  editor criteria in `~/work/rox/lineage/editor/followup-20270101/VOX-ACCEPTANCE.md`.
- **Still open.** Both example stores have zero observations.
  `sidecar.pending.json` is frozen with six unknowns and no approvals.
  `workspace/expected.json` supplies expectations only. Keep a checked
  result in a new file. No native adapter or Den write. No live Vox
  process, background task or uncommitted source experiment from this turn.
- **Next check.** Check the Den workload with Rat first. The file-only
  turn was returned at 18:10 PST. The live compiler and Docker proof run
  was held pending a free turn and clearance. The default shell found
  Vox 0.3.0. Use [the checkout build](VERIFIED_OXCAML.md#start-here-today)
  and pinned checker image. Run the five questions and replay per the
  private README, then the [arithmetic exercise](VERIFIED_OXCAML.md#replay-the-starting-point).
  Expect the implication to equality to be refuted. Verify the witness
  against the rule. Proving the negated requirement means exclusion.
  Turn these distinctions into a command test before crediting coverage.

## Resume · 2026-12-30 · The strict mode is on main, and eight answers from the user

**State on 2026-12-30, 23:50.** Rat passed on the user's order to wrap up, so work stopped here. No run of this
session is left, and nothing waits in a worktree except what this list names.
- Vox 0.8.1 is the release, and nothing about it changed: the tag `v0.8.1` is f74a171, the release on GitHub has 8
  files, and the download page serves them (`gh-pages` 4dc84df). The built files are in dev-v8/release-0.8.1-fixed.
- `main` is ahead of the release now, without a tag. The user said yes to merging `joined-strings` into it, so that
  WHY-VOX, DESIGN and ROADMAP show there. So the Guide and WHY-VOX on `main` describe a few things that 0.8.1
  doesn't have: `--strict`, a report that says when it used an earlier result, and the proof that a library has
  alone. WHY-VOX says of `--strict` that it comes with the release after 0.8.1.
- `vox check --approved FILE --strict` is done (79d68a9, f6f92f2). Every rule of a public function has to be in
  the file, and a project has to check every file that the file names. Without `--strict` the report lists both.
  Tests: `vox/command/test/check.t` and the end of `examples/fares/test.t`, which has both ways around an approval
  from finding 2. f6f92f2 passed every check on the Intel Mac and on Linux: unit tests, Guide, `dev words`, suite
  and all examples.
- The release page of 0.8.0 opens with the note about the wrong proof, which the user approved. The page's text
  from before is in session-notes/scratch/0.8.0-notes-before.md.
- grotto has pull request 15 for `approve-asks` (7eae28b): the editor asks before it records an approval. Merging
  it needs the user's word. Vox's branch `approve-asks` (c66093a, worktree dev-v8/approve) is local. It lies on
  f6f92f2 and hasn't been tested since that rebase. After grotto merges, copy the core again with
  `node editors/vscode/dev/core.ts GROTTO`, so that core.json names a commit of grotto's main, run the editors'
  44 unit tests and `node editors/vscode/test/try.ts vox`, then push.
- On Capitola, the settings file `~/.config/vox/tools.json` is in the Trash, and its text is kept in
  session-notes/scratch/capitola-tools.json. The container `vox-antt-61008ed2` in Docker Desktop is removed.
  `vox-apple-test` is still there, stopped. `~/.local/bin/vox` there links to a script from before 0.8.0 that no
  longer runs: install 0.8.1 before the next test there.
- The first OCaml packages for the den. Nothing is published, and each needs the user's yes by name.
  - Aurox is roadmap item 11, unchanged.
  - Oxtail is a new local repository, ~/src/oxtail (547e548, no remote). It has `Varray`, `Byte_vector` and
    `Pair_memo` of LeanOx at 485cf971, byte for byte, and LeanOx's tests of them, which pass with OxCaml 5.4.0.
    `vox verdicts` gives `unknown` for all 30 functions: fields that change, atomic fields, and a constructor with
    named parts. So it is no voxie yet, and its README says so. Oxtail is a working name. opam's repository has an
    `oxbow` and a `varray` already. LeanOx is unchanged and keeps its copies.
  - The first library from opam's repository gets rules of ours beside the author's unchanged code: the user chose
    that. None is chosen yet. The first candidate fell out, since Vox proves none of its 11 functions as they are.
    Notes on it are in ~/work/vox/bin_tree, with a message to its author that the user reads before anything is
    sent. A rule's predicate has to be in the same `.ml` as its function today. So rules beside an unchanged file
    have to be laws in a module of ours that uses the library, with `--using`. Try that on a small library first.
  - A module that is verified only in part counts as a voxie, if its open functions are always listed. The user
    confirmed it. grotto's MULTILINGUAL-ROX-RAT-DEN.md has it as decision 5.
- Next, in this order:
  1. grotto's pull request 15, then Vox's `approve-asks` as above.
  2. The first library from opam's repository, with laws beside it.
  3. The rest of roadmap item 1: the format `approved-rules-2`, and `--strict` in Rox with one paragraph in
     grotto's COMMON.md for both tools.
  4. Roadmap item 2: a witness for `requires`. `vox/translate/trial.ml` already runs small inputs.
  5. The two findings that were run and are still open: a rule that allows no input, and a prepared folder in
     `_build/vox` that passes for a proof.
- The worktree dev-v8/strict and its branch `strict-approvals` are removed. `joined-strings` has their commits.
- After `. oracle/env.sh` the shell variable `S` is a scratch folder. Don't use that name for anything else.
- Next check to repeat: `zsh session-notes/scratch/until-done.sh free.sh zsh session-notes/scratch/native-full.sh`
  on the Mac, and `linux.sh bash /home/vox/vox-linux/natb.sh joined-strings` with a new bundle `nat.bundle` in the
  container.

**State on 2026-12-30, 23:05.**
- Vox 0.8.1 is released: `main` and the tag `v0.8.1` are f74a171, the release on GitHub has 8 files, and the download
  page serves them (`gh-pages` 4dc84df). It has the licenses of the libraries inside and the fix for the wrong proof.
  Every check of its notes ran: unit tests, Guide, TypeSec comparison, suite and all examples on the Intel Mac and on
  Linux; the installer's two tests on both and `test-install.sh` on Apple silicon; the extension's test in VS Code on
  the Intel Mac. After publishing, the files of the release matched `SHA256SUMS`, and the installer from the public
  page gave `vox 0.8.1` in a new home folder on all three. The built files are in dev-v8/release-0.8.1-fixed.
- The release page of 0.8.0 has no warning yet. A draft is in session-notes/scratch/0.8.0-notice.md and in
  ~/work/vox/vox-0.8.1. It waits for the user.
- This branch has `main` merged in, so it is at version 0.8.1. Since the review it has an example for the Guide's
  formula for chunks (`examples/chunks`), names that AnTT keeps and constructors like `None` in a type of the program
  (`vox/command/test/reserved.t`, `dev words RATTLE`), reports that say when they used an earlier result
  (`vox/command/test/store.t`), and eight sentences of the Guide about limits brought up to date.
- Finding 32 is fixed: a library with a type of its own whose proof for callers fails gets the proof that it has
  alone (`Checked.run`, `Translate.unlinked`, `"alone"` in result.json, `vox/command/test/alone.t`). Counts and
  joined strings are for 63-bit integers only (`vox/build/test/width.ml`). The test programs `prove`, `recompile`
  and `reviews` are gone, and finding 33 says what `recompile` guarded. 10e45d0 has all of this and passed
  every check on the Intel Mac and on Linux: unit tests, Guide, `dev words`, suite and all examples.
- `rox-0.3.0` is 2764bf1, the pin of Rox 0.3.0. It has the same fix as 0.8.1, and passes everything on the Intel Mac.
- The editor's question before an approval is written and waits for a pull request. grotto has the branch
  `approve-asks` (7eae28b, pushed, no pull request yet): `approveRule` shows the rule in a question, whoever calls
  it, and an argument answers in a test of the extension only. Both toy tests pass in a real VS Code. Vox's local
  branch `approve-asks` (worktree dev-v8/approve, not pushed) takes that core and passes `true` in test/host.ts.
  The 44 unit tests of the editors and `node editors/vscode/test/try.ts vox` pass with a package built from it on
  the Intel Mac. Don't merge it before grotto's pull request is merged, and then copy the core again with
  `node editors/vscode/dev/core.ts GROTTO`, so that core.json names a commit of grotto's main. Its DESIGN.md will
  conflict with the strict mode's in the paragraph of finding 2: keep both sentences.
- In work, not committed: `vox check --approved FILE --strict` in the worktree dev-v8/strict (branch
  `strict-approvals`). `Result.approved` also finds the rules of the check that the file doesn't name. The report
  names them and the approved rules of sources outside the check. With `--strict` each is V306, and the message
  for a new rule gives the line to add. Tests: `vox/command/test/check.t/run.t` and the end of
  `examples/fares/test.t`, which has both ways around an approval from finding 2. Next there: read the result of
  `dune build --root . --profile release @vox/command/test/check`, promote, run `dev guide`, commit, then every
  check again on the Mac and on Linux.
- Findings that were run and are still open: a rule that allows no input, and a prepared folder in `_build/vox`
  that passes for a proof. After the strict mode, item 1 of the roadmap still has the format that shows what was
  approved, `vox review --entry`, and the same option in Rox.
- On Capitola, `~/.config/vox/tools.json` from the recordings of 21 December sends every Vox there to a container in
  Docker Desktop. Docker's context there is colima now, so that Vox finds no container. The user decides.
- After `. oracle/env.sh` the shell variable `S` is a scratch folder. Don't use that name for anything else.
- Next check to repeat: `zsh session-notes/scratch/until-done.sh free.sh zsh session-notes/scratch/native-full.sh`
  on the Mac, and `linux.sh bash /home/vox/vox-linux/natb.sh` with a new bundle `nat.bundle` in the container.

**State on 2026-12-30, 20:45.**
- A review of all code and documents is written down. [DESIGN.md](DESIGN.md) has the design as it stands and 31
  findings, [ROADMAP.md](ROADMAP.md) the next improvements in order, and [WHY-VOX.md](WHY-VOX.md) is rewritten with
  what the review confirmed. README, AGENTS, GOAL and VERIFIED_OXCAML point to them.
- The review found a wrong proof, which 0.8.0 has. A library that selects with `[@@@vox.only]` and gives a name
  first a constant and then a computed value gave its clients the constant. c171d12 fixes the reader, and
  `vox/command/test/shadowed.t` keeps it. The unit tests, the Guide check and the examples with libraries pass on
  the Intel Mac. All examples and Linux haven't run on this branch since.
- `rox-0.3.0` has the same fix as 2764bf1, with the unit tests, the claims tests and the examples with libraries
  passing on the Intel Mac. The three programs for Rox are being built from it.
- `release-0.8.1` passed every check at 123307d on the Intel Mac and on Linux. The fix is in its worktree and not
  committed yet. Next: commit it with the new section of the notes, build the three packages again, repeat every
  check, then publish. The notes of 0.8.0 need a warning, which waits for the user.
- Findings that were run and are still open: two ways around an approval, a rule that allows no input, a prepared
  folder in `_build/vox` that passes for a proof, `vox prove` that says "checked" for an earlier result, and `V501`
  for `type t = None | Other` and for a function named `unfolding`. Each is in the roadmap.
- Next check to repeat: `dune build --root . --profile release @vox/command/test/shadowed`.

**State on 2026-12-30, 19:30.**
- The post about 0.8.0 is on `main`, with its textpack.
- `release-0.8.1` (aa61735) adds THIRD-PARTY.txt to every package, GMP's sources beside the release, and `dev program`,
  which keeps the folders of the building computer out of the program. 44e840b, without `dev program`, passed the unit
  tests, the suite and all examples on the Intel Mac and on Linux. The packages have to be built and tested again from
  the last commit. The release waits for the user's yes.
- `rox-0.3.0` (6a2e600) is 31b8f1a with the same packaging, for Rox 0.3.0, which needs `vox claims`. `VOX_COMMIT` puts
  the commit into `vox --version`. The lesson about postage passes on the Intel Mac, Linux and Apple silicon.
- The uncommitted trial for counts of two levels in dev-v8/work is too slow. In `vox/command/test/check` the files
  order, least and tags had no answer after two hours, and `same` none after 37 minutes, where it took 40 s before.
  Find which of its changes does that before going on: the trials with small laws didn't show it.

**State on 2026-12-29, 06:15.** Vox 0.8.0 is released: `main` and the tag `v0.8.0` are at be7e90a, with the
downloads on GitHub and the new download page. The branches `joined-strings` and `unirox-pin` are on GitHub too.
- UniRox pins 31b8f1a. The unit tests, the suite and all examples pass there on the Intel Mac and on Linux, and Rox's
  joint test passes with it on Linux.
- 78f845b takes the editor core from grotto's main, where pull requests 7 and 9 to 14 are merged now, and drops unused
  arguments, so that dune's dev profile builds. The unit tests, the suite and all examples pass on the Intel Mac. The
  test in VS Code passed with the new core, just before that cleanup. Linux hasn't run it.
- 73ff4f3 passes the unit tests, the suite and all examples on Apple silicon (Capitola, macOS 26.2). The package
  vox-0.8.0-darwin-arm64.vsix passes test-install.sh and test-setup.sh there. Nobody has tested it in VS Code yet, and
  the notes say so. Capitola is away from 2026-12-29 on.

New on 2026-12-29: counts of the steps on one path into a tree can't overflow (counts.ml). With that, LeanOx's current
`maximum`, which has more shortcuts now and counts with `base`, is safe unchanged if the `.mli` hides `base`. A property that has one case left on a path comes before
those with several (outlook.ml). Both have the full gate on the Intel Mac and on Linux.

That order made one check slow: examples/letters, `same` in general.ml took 240 s of CPU time instead of 115. A sum that
stops at `max_int` is written as a choice, and outlook.ml counted it as two cases. It is one number now, and the second
search only runs if the first one put something off. The gates compare answers, not times, so only the time limit on
Linux showed it. Another part came with ceac634, which lets laws fit values that are only known to be equal: `alike` in prove.ml
asked the arithmetic prover about the results of two calls before it compared their arguments. It asks last now.
With that and one search less (`audit ?made` in store.ml), `same` takes 40 s. In 0.8.0 it took 42.
2d91b62 passes everything on the Intel Mac and on Linux. c9a6c97, with the change to `alike`, passes everything on both too.

New since e5199eb: `subst`, `validate` and `zero` of LeanOx's Level, calls that only check something, and `vox claims`,
where every counterexample has its arguments by name (`Issue.inputs`) and every claim names its tools.

To run all tests again, first see that Docker (Colima) and the container of AnTT run. On the Mac:
`free.sh zsh gate.sh unit`, `suite`, `examples 570` until it ends with 0, all in session-notes/scratch. Then the same on
Linux with a new bundle and `linux.sh bash /home/vox/vox-linux/gate7long.sh`. The Mac needs about 20 minutes with 8
processes. Linux needs an hour when the other containers are busy.

New language work pauses until the shared workflow UniRox passes its joint test (Rat keeps the plan and the answers in
~/src/rat/.git/unirox.md). Vox's part of it is done. Rox takes a counterexample that only Vox checked for `refuted`. Afterwards go on with `subst` and `imax`, see below.

All tests of examples/ depend on the whole folder, so accepting one output runs all of them again, for half an hour.
Run a single one with `dune build @examples/till/test`.

Work branches are pushed as they pass. A release or a tag needs the user's word. The version is in aurox/dune-project, editors/vscode/manifest.json, book.build.json
and the texts. The notes are release/0.8.0.md.

Files: vox-0.8.0-darwin-arm64.vsix, vox-0.8.0-darwin-x64.vsix, vox-0.8.0-linux-x64.vsix, aurox-0.8.0.tar.gz, the
unchanged vox-antt-linux-amd64.tar.gz and vox-antt-debian-sources.tar, and SHA256SUMS. The proof archive and
receipt.json came from the Python tools and are gone. `make vox-release` runs those checks.

- [x] Gate on the Intel Mac and on Linux at a2729aa. Later commits touch the texts and `dev library` only.
- [x] VSIX for darwin-x64 and linux-x64. test-install.sh and test-setup.sh pass on the Mac and in vox-empty, and
      try.ts with TypeSec passes in VS Code on the Mac.
- [x] `dev library FOLDER` makes aurox-0.8.0.tar.gz. It builds and passes its tests after unpacking.
- [ ] VSIX for darwin-arm64: released, still to test in VS Code when Capitola is back
- [x] Rebuild all files from the tagged commit, then SHA256SUMS
- [x] Unit tests, suite and examples on Apple silicon at 73ff4f3
- [x] Timings against 0.7.2 on the Intel Mac, in VOX_BENCHMARKS.md
- [x] "What we checked" in the notes
- [x] First Pair has The Vox Guide 0.8.0 (0.8.0-3ad9f76e)
- [x] vox.rattle.fast shows 0.8.0, checked on 2026-12-29
- [ ] The 0.8.0 post: a draft in dev-v8/blog, branch `blog-0.8.0`, not pushed. The user reads it first

`a ^ b` is on the branch `joined-strings`, not on main, because main stays the release until its tag. The user
decided that it may assume enough memory, as `@` on lists does. pieces.ml gives `^` its length as a count,
templates/pieces.in has the proofs, and `located` in prove.ml learns which of the two strings a character is from.
`String.sub` works the same way, after a test that raises Invalid_argument. `starts_with` and `ends_with` use it, or
look at each character of a constant. Seven laws in moves.ml (`piece`) say that strings made in two ways are equal. For
these, `readable` in prove.ml opens the scan for strings made of the arguments, and lemmas.ml looks inside of them.
The laws take any start and size that are equal to the right ones, so `String.sub ("id-" ^ s) 3 (length - 3) = s` works.
The model has strings up to max_int characters. Explain.too_long keeps those that no computer can hold out of the
examples, and the message says to add a rule about the length. To know the real limit without such a rule, the
theorems would need it as a premise, and a joined string that is passed to a function would have to keep it.

Also on `joined-strings`, at 2f62ff6: other functions can use what a loop makes. Gate at that
commit, 2026-12-27: unit, examples and suite pass on the Intel Mac; on Linux unit and suite pass, and the examples
need another run, because they ran into their time limit. Loops inside another
expression are at ba6b6d7, with the full gate on both systems. After it, at 6045d2d,
searches and folds inside other expressions, also with the full gate on both systems. b90b2e4 names them in
messages as the search in f (`word` in loops_apart.ml), and a law of `about_any` can assume what the claim requires.
It has the full gate on both systems too, and so has b1185cc
with `String.contains`, `index_opt` and `make` (2026-12-27). Next: `init` and `make` with any length, and that a found
position is the first one.

grotto: `verdicts-1` is in its main, and `vox verdicts` writes it. The release has the editor core at 02e33671. The
branch `joined-strings` has 0e80de9, where a tool only reads its own settings.

Build the release files from the tag, with `main` checked out. A VSIX from the branch has the same name.

Equality, on the branch `equal-strings` (worktree dev-v8/work): two strings that compare equal are the same value in
proofs, and so are types with strings. The proof is fixed text, `texts` in exact.ml with templates/texts.in: an induction over the
steps of `bytes·string`. There is no converse, because `a = a` needs the length to be an integer. `equations` in
prove.ml has the case for two plain strings, since proofs look inside `equal·string`. `revisit` now also compares
calls that return integers and Booleans. The search for a law (lemmas.ml) knows a constructor from an equation, matches
`larger x x` when both values are equal, and uses equal arguments before other properties. `compared` ends a path where one
value has two constructors, and says that the parts are equal if the constructor is the same (`take₀…` in exact.ml). With this, `worth l (maximum a b) = larger (worth l a) (worth l b)` for LeanOx's Level is
proved in 6 seconds, and `imax` keeps the worth of `Imax` (12 seconds). For that, `revisit` opens a definition before any
law is tried if the value is known down to its last part (`goes_on` in prove.ml).

`subst` from Level needed three things. A type gives at most 800 sample inputs (`spread` in samples.ml), where a list
of pairs with trees had hundreds of thousands. The law that ties a search to its test is stated for the type of the more
definite one (`about_search` in moves.ml). And a call of a function for any type passes a weaker proof than the
caller has: looser.ml writes that step, with a lemma `looser₀TYPE` where one is needed. So a recursive function that is a
rule keeps its generic form (`generic` in specialize.ml). Laws now match the result of a call up to equality.
That `subst` keeps the worth of a level is proved since 2026-12-29 (worth.t), with the shortcuts for a level inside of a
`Max`, in about 150 s of CPU time. Two things made it possible: properties with one case left on a path come first
(outlook.ml), and a proof takes a function as closed if a property is about it (`closed` in theorem.ml).
Open: the same with the last shortcut of `maximum`.
- With the one that compares `base 0 a` and `base 0 b`, the claim is wrong in the model for a level with max_int successors,
  because the count stops there. It needs a rule about the depth, and a law that `base n a` counts from `n`, for a pair.
  In trials that aren't committed (`session-notes/scratch/counting-2026-12-30`, also uncommitted in dev-v8/work, on 855ed5e), both kernels
  prove that law and that comparing the two counts gives the larger level. `maximum` is safe with
  `[@@vox.requires shallow]`. The whole law with all shortcuts ran out of 25 minutes twice, so the search is too slow there.
  More properties than needed distract it: one that says both directions works better than two.
  Next: run `@vox/command/test/check` on it (not finished yet), compare the time of `same` in general.ml, add tests,
  then the gates. If other proofs get slower, limit the change to `replaced` in prove.ml. Then carry the rule through `subst`.
855ed5e has the full gate on the Intel Mac and on Linux (2026-12-30).
`zero` and `validate` are proved unchanged too. The reader takes `f a; f b` for calls that return nothing, and `if` without
`else` as a result. Left in Level: `normalize`, and what uses it (`predecessor`, `equal`, `geq`), which need `Map.Make`.
1a935bc, f7a0876, ceac634 and e5199eb have the full gate on the Intel Mac and on Linux (2026-12-28). Apple silicon isn't tested.

The nightly cleanup of /private/tmp removed files that were older than three days, so sources and scripts now live
in dev-v8/work and dev-v8/session-notes/scratch. `linux.sh` there runs a command in the container and stops it if somebody
takes the Mac alone.

## Checkpoint · 2026-12-23 · Function groups and no Python, on the local main

All of this is local, nothing is pushed. The user approved the merge of native-vox and everyday-oxcaml into the
local main, and later `mutual-recursion` after its gate. Work goes on in dev-v8/native.

- Functions that need each other: reader/together.ml puts one that doesn't call itself inside the others.
  reader/merged.ml makes one loop of those that all do, if their types agree. reader/copies.ml gives each copy
  variables of its own. examples/till.
- A copy keeps its `requires`, also from the `.mli`, and each call in the group asserts it (`callee` of `Assert`).
  Without that, a call could break the rule unnoticed.
- `Frontend.variable` numbers new variables from 1 lsl 60. `Ident.create_local` could give one the
  number of a variable in the file. No release has that mistake.
- A fuzz of 16,650 functions, many with such groups, found no wrong verdict: 8,750 proved, 5,953 with a
  counterexample, 1,922 open and right as far as known, 25 open and wrong. The numbers can't be compared with
  the older ones, because the programs are others.
- The 87 Python files of LeanOx are gone, with the build rules, Makefile targets and four files that only
  served them. The originals are in ~/src/leanox. The Git history keeps them.
- `dune build @examples/check` already failed before in examples/typesec/vault and test/aot (needs `lean`).
- The checker runs in the container vox-ox9-0nxaq3pg. After a restart of Colima, run `docker start` on it.
- dev-v8/session-notes (ignored by Git) has the scripts and probes of the session.
- `fst` and `snd` are read as a match on the pair (`part` in pure_expr.ml).
- A `.mli` can show modules, and clients use `Oven.Heat.set`. reader/submodules.ml has one table of names for
  implementations, signatures and compiled interfaces. Aliases and constants use it too.
- A client that only used a constant of a library failed with "no checked calls to". Fixed (`idle` in
  translate.ml), it checks with copies.
- Linux at 63e63db, in the container: units, 163 claims and all examples passed, except two that expected the
  colours of a terminal. examples/test.sh sets TERM=dumb now. The switch there needed `cmdliner` and `spawn`.
  RATTLE has to be a Git checkout, and DUNE_BUILD_DIR must not reach the suite.
- The extension at 63e63db: 24 tests passed, and it works in a real VS Code with the TypeSec lesson.
- Abstract types in a `.mli`: `reveal` in submodules.ml takes the definition from the implementation, and
  Aliases does the same for clients. reader/hidden.ml marks the functions that such a type reaches
  (`reach` in the report). Their counterexamples say that maybe no program makes the value, and aren't run.
  examples/alarm. There is no rule for all values of a type yet, and `(x :> int)` is refused.
- `vox diagnose --run` gave V501 for a function that a module inside the file hides or gives an abstract type.
  Fixed by the same marks. A library whose functions take or return lists gave V501 in its clients. Fixed in
  `connection`, but nobody has checked if 0.7.2 has that mistake.
- Linux at 29a8f3c: units, examples and suite passed, except diagnose.t and projects.t, which ended with
  "Broken pipe" when `head` had read enough. vox.ml now exits with 141 then.
- A type can be in a list, option, tuple or type of the module inside its own definition, as in JSON.
  translate/nested.ml writes the types without that, blocks.ml sorts what needs each other into `mutual` blocks,
  companions.ml guesses the same property for the other types of the block, and induction.ml proves properties by
  induction with equations. examples/redact. Refused: arrays of itself.
- Types that need each other work too. reader/type_groups.ml keeps them together, and together.ml leaves functions
  on them as they are. record_match.ml turns fields into a pattern, so that AnTT sees that they are smaller.
- Proofs split a smaller part again where a pattern does, as `Not (Not e)` and `a :: b :: rest` do (`deep` in
  splits.ml), and know that `not` goes to the parts of `&&` and `||`.
- `=` works on types that contain themselves (equality.ml). Constructors can have names that AnTT uses.
- `vox diagnose --run` also tries larger values at random, the same in every run, and makes a failing one
  smaller (trial.ml, `reduce` in diagnose.ml).
- The extension at 69a3b3c passed its 24 tests and works in a real VS Code on the Intel Mac.
- The native Linux `vox` needed glibc 2.38. vox/command/dune links it statically on Linux now. It starts on Debian 12
  and Alpine. The offline installer test passed on Linux.
- Empty machine: container vox-empty, a plain Debian 12 with the compiler built by the commands of the Guide.
  docs/start/test-setup.sh passed there with the new Linux VSIX. The container is stopped, not removed.
- Rox 0.2.0 is out.
- Integer arithmetic works on nested types, types joined with `and`, and records that contain themselves.
  `Layouts.t` is a list of blocks of types. A definition in resolved.ml has its `group` and `structure`, and `Again`
  names the function that it calls. Model.block and Theorem.prove write a group at a time. Groups.plain names the
  nested types, and authored.ml leads back to the author's types for counterexamples and for the comparison in
  meaning.ml. examples/thread.
- `let x = y in` gives no second name to a variable any more. That changed the text of 29 recorded proofs. Both kernels
  accept the new ones (recheck.exe).
- 480 changed programs with arithmetic on trees (session-notes/scripts-1223/amutate.py): each one that was proved
  passed 20,000 random trees in a program without Vox, and each of the 190 counterexamples of the longer run failed there.
- Properties on plain data use the ones before them (rewriting.ml, `rules_for` in data_module.ml). Every row tries
  the old proof first, so nothing that was proved is lost. shared.ml makes one function of all `@` in a module.
  The reader writes `List.rev` as `rev rest @ [x]` now, and knows `List.rev_append`. examples/filter is a small
  compiler. Property 107 in modules.jsonl was never accepted by AnTT, on purpose.
- Properties can have conditions (premises.ml). `given₀p` takes proofs of them, and `Prim.search` finds the rows.
  examples/boxes is a sort with a full rule. Open: conditional equations as rules. Laws about records work
  (examples/boxes/tickets.ml): Rewriting knows fields, and Induction adds `bool₀short`, laws that never change
  an order. With the ones that do, AnTT sorted two equal sides differently. Samples also tries inputs of which
  one is a part of another (`meetings`), so that a search finds something.
- Rox answers per function and withdraws a failed rule. Vox refuses the whole check. A row for COMMON.md is on the
  local branch one-rule-helps-another of a grotto clone, not pushed.
- The arithmetic prover uses earlier properties too (lemmas.ml, `suppose` in prove.ml, `property` in theorem.ml).
  examples/seats is a search tree and a sort by price, and the rule about neighbors works there. Translate merges
  the copies of `List.mem` for the whole module, but not of functions that compute, because guessed rules differ.
  If both provers fail, the first problem is shown. A part of a pattern that the program builds again is that part
  (`Resolved.rebuilt`), and AnTT accepts the call if the constructor is written out.
- If AnTT refuses a property on plain data, Checked.run asks once more with `~moved`, and the arithmetic prover takes
  the property with all that it needs. If that fails too, the first refusal is shown. result.json has `moved`,
  because the audit of a saved proof translates again. `Lemmas.deeper` adds one more level of cases. Rules about
  neighbors are proved that way.
- Joins writes the laws of `f (a @ b)` for `map`, `filter`, `rev`, `exists` and your own functions (arity 0), and
  `lift₀`, which moves a test out of an argument. 400 random functions (session-notes/scripts-1223/walks.py
  and walks2.py) gave no law that AnTT refuses. `turned₀` is the other order of `&&`
  and `||`. Open: `exists` of `b @ a` against `a || b` with two lists, because AnTT sorts a
  function and its cases differently, and `Prim.first_of` can't take a second pass.
- Specialize copies generic functions, one for each closed type, if the module has no libraries and no proofs by
  hand. Before, a generic function on lists of integers gave V501 next to arithmetic. `func.generic` has the
  author's name. A small function on `int` only prefers the arithmetic prover now (`needing ~kept`), and `instead`
  in a proof is the problem to show if the kernels refuse it. Splits.preferred picks the argument for an induction,
  and Joins.twins says that two appends are the same. laws.py makes random equations between generic functions.
- Next, for arithmetic: laws like that (`worst (a @ b)` needs `worst l >= 0` before it, `total (a @ b)`), `=` on such types, groups without a structure.
- Counts reads `1 + length rest` in an author's function on a list like that of `List.length`: it stops at `max_int`.
  counts.py (scratch) makes random functions and checks that Vox accepts none that can exceed the length. Guesses
  looks at the results of the author's recursive functions too (`answers`), and `Program.stated` leaves those rules
  out of reports. Counts that a function carries along (`go (n + 1) rest`, `List.fold_left`) are included if nobody can start
  them with a large number (`starts_small`); carried.py tests those. A call of one is a count for its caller too (`Passed`).
- Counts.totals lets a sum of up to four counts (`size a + size b`, `size a + 1`) stop at max_int, also through a
  variable (bound `Total`). A sum over a list of lists isn't one: the lists can share their elements.
- Following the body of a generic function puts the caller's types in place (`Resolved.instantiate`). A function with two
  type parameters, used in one with a single one, gave V501 (`A₁` is not in scope).
- Moves also learns `go n l = n + go 0 l` for a count that is carried along (`about_start`, under the function's own
  `Requires`), and then has `go 0` as the count. Two counts that agree get one law (`about_same`), and the rest is only
  about the first. Guesses looks for facts about an inner function's copy for a type at the function that calls it
  (`inner`). countlaws2.py (scratch) mixes direct counts, `go` and `fold_left`. Next: carried sums.
- Moves has a `combine` for these laws: `Sum`, `Larger` or `Smaller`. A program without a comparison of numbers only gets
  the first (`chooses`). `about_start` takes the starts that the program uses, and `about_starts` is for others, as
  in `x :: rest -> fold_left max x rest`. A count of what `List.map` returns can agree with one that is known. maxima.py
  (scratch): 141 of 141 true laws proved, all 39 false ones refuted.
- Vox reads the definition of a function that counts its steps as an equation. borrowed.ml and its copies are gone.
  grown.ml writes the body again as the proof that one more step changes nothing, templates/steps.in has `unfolded` (read
  the definition once) and `agree` (two numbers of steps that are enough have one result). In prove.ml, `readable` allows
  it only for arguments of the property itself, `unfold` does it, and `steadily` gives a call inside the steps of the
  outer one. Its proof is the function's theorem for any number of steps (`counted`). theorem.ml's `by_steps` also proves
  a property that way, with the reason of the function (ending.ml), and lemmas.ml uses the property for whatever is
  smaller (`Smaller`). A short quicksort without a rule is doors.ml now, 5 properties before the last one.
  Laws and lemmas now also look at the functions of earlier properties about the same function (`Samples.near`).
  7a137bf broke lanes.ml, a generic function, and its test.t was accepted with the V302. The commit after it is right.
  When you accept new output, look for proofs that became a V302 (weaker.py in session-notes/v68-probes/steps).
  Compared with the build before on 413 saved programs: 9 more proved, none lost, 7% more time in all. The 9 take 13 to
  25 s instead of failing in 4 to 6. Random sorts (sorts.py 3 40): 27 of 32 true laws, 24 before.
  Generic functions and those with `requires` work too: `known` and `evidence` in prove.ml build the proof that a call has
  a result, for an ordinary call and for reading a definition. A call may also
  have constants among its arguments (`readable`). Groups work, because the reader makes one loop of them (merged.ml),
  and all their functions share it, so a property can be about several of them. For one about `items` alone, `Moves.about_any`
  proposes the same for any value of the constant that the loop starts with, here the number of the function. The law
  assumes the rule that Vox guessed for the loop. For
  `sorted (upto low high)`, `Moves.about_first` compares the first element with the arguments, and with what `upto` puts in
  front of a list (`bounds`). It also tries the first element of a list argument, as in `take n l`, and
  `about_itself` says that a value equals itself. `Theorem.gaps` keeps why each function ends (`endings`), or no law could read a definition.
  Vox looks for the first property without a proof, with the user's own `--cases` (`open_` in machine_module.ml). A larger
  budget there once hid that the real proof ran out of cases. `Moves.add` helps that property with three kinds of laws,
  one after another, and then looks for the next one. If nothing helps, it stops, because that is the error to report,
  unless the author has proofs of their own. `Theorem.memory` keeps how many cases each proof took, so that a search
  doesn't repeat what has a proof.
  Open: `List.length (drop n l) = List.length l - n` has no proof, because a count stops at `max_int` (counts.ml), and
  there it is false. No run has such a list, but saying so in a claim is a decision about what claims assume.
- A function can call itself on parts split by position (`sort (take half l)`). `Guesses.shorter` proposes how the length of
  a result depends on an integer (`given`), and limits of a count such as `List.length`. Randomly: 27 of 27 that end.
- `List.length (sort l) = List.length l` for such a sort needs the laws for `merge` and for the split. The guess about a
  count is now that it is the length of the list, or `max_int` (`Guesses.shorter`, `Largest_integer`). Two weaker guesses
  before that split the proof at every call, and made it 29,000 lines long. A law about any
  list now also helps a property about `int list`: `Specialize` copies it for the types of the functions that it is
  about, and `Shared.is_instance` sees that a `List.length` for integers is the general one. That is a second attempt,
  only after a V302, so other programs cost the same.
- A V201 at column 1 of a property with "consistent scalar types" was a law of `Moves` with a wrong type: the call that a
  `measure` builds had the general type for a list of integers. Its type now follows from its arguments.
- No message in 458 saved programs names a law that Vox wrote.
- A rule that matches on a list, for a function that calls itself, made the search endless: the rule gave the constructor,
  `Prove.learn` then read the definition, and that called the function again. `Prove.enter` now knows if it is `inside` one.
- A cram test runs its commands one after another, and one that is stopped starts again from nothing. The test of
  `examples/letters` had grown to 102 of them, so it is four files now. Start another file at about 25.
- `vox verdicts FILE.ml|DIR` prints one verdict on every function as `verdicts-1`, a format to share with Rox
  (`vox/command/verdicts.ml`). The page that describes it and its shared cases are a proposal for grotto, on the local
  branch `verdicts-as-data`, and need a pull request that the user agrees to. Until then the Guide doesn't mention it.
  The rules of a function come from the source (`Outline.rules`), so that they are there when nothing was proved.
- `vox claims REQUEST.json --out DIR` answers a request in Rat's form `engine-request-1` (claims.ml), for the shared
  workflow UniRox. The folder has nothing of the time or the place in it, so a replay is a new check that has to give the
  same folder. No saved result is used, and both kernels run. A statement carries the source of its predicates and the
  digest of the approved-rule format. A witness says that only Vox checked it. A function that Vox can't read is
  `unknown`, and the exit code is 2. If a tool fails there is no folder at all. claims.t has the example, examples/postage/rate.ml.
- When the whole program has no proof, `vox verdicts` asks about each function alone, several at a time.
- `--only NAME`, and so the editor, left out the properties in front of a function, and then refused what the whole file
  proves. If one function has no proof, `Checked.run` now tries again with them (`Focus.about`). They become a part of
  what was checked. If that doesn't help, the first answer stands.
- `List.concat`, `List.flatten` and `List.concat_map` are supported (reader/lists.ml, `joins`).
- translate/apart.ml: a property about plain data had no proof if something else in the module counted the same
  lists, because the prover for arithmetic took it. After V302 or V402 it now gets copies of the functions it needs.
  Only for modules without libraries and laws files. command/test/apart.t.
- `List.sort`, `stable_sort`, `fast_sort` and `sort_uniq` are read as insertion sorts, with `insert` as the helper.
  Only for comparisons that reader/orders.ml knows: `compare` on integers or characters, or on the same part of both
  elements, written there or in a named function (`order` of a `fn`). A part needs `stable_sort`. The reader's test
  compares them with the compiled library, also the order of equal elements. command/test/sorting.t.
- Moves guesses `f (insert x l) = f (x :: l)` and `f (insert x l) = f l`, for the author's own insertions too.
- `left` in lemmas.ml kept a guessed law from using itself where not all calls of its left side occur. In its own
  induction it now may (`loose`), after all else. Used earlier, that loses `general.ml` in examples/letters/sorting.t.
- So insertion sorts such as examples/boxes, seats/prices.ml and boxes/tickets.ml need no helping properties.
- The 458 saved programs didn't show that loss, so run the examples too before you trust such a change.
- Equal lists can take each other's place. translate/exact.ml writes two theorems for each function behind `=`: it is
  true for the same value, and only then. `revisit` in prove.ml uses them for the calls that were made before: equal
  arguments give equal results (`alike`), an equal value with a known constructor lets a call follow its definition
  (`news`), and `=` on equal values is true (`settled`). lemmas.ml only asks for it when no property is left. An
  earlier version did it after each property and lost nine programs with `merge`. command/test/equal.t.
- An answer has an `origin`, the steps with an equal value that led to it. A function doesn't take such a step for the
  same argument twice in a row of them, so this ends.
- Moves guesses that two insertions can change places (`about_order`), and then that a sort doesn't depend on the order
  of the elements. So `sort (List.rev l) = sort l` and `sort (a @ b) = sort (b @ a)` need no help. Proved as well: a list in
  order stays as it is, and `n < 1 || List.concat (chunks n l) = l`. Sorting twice needs the two properties in equal.t.
- Fixed: `=` on lists of lists ("expected an earlier function") and of records was refused next to integer arithmetic.
- `List.take`, `drop`, `take_while`, `drop_while`, `find_map`, `split` and `is_empty` are in reader/lists.ml. Copies of
  `take`, `drop` and `nth_opt` are shared now (`is_safe` in shared.ml): they compute, but never need a rule.
  command/test/parts.t.
- `List.find`, `assoc` and `nth` are the `_opt` function and a match that raises (`partial` in reader/lists.ml), so they
  share what Vox knows about it. `about_search` and `about_place` in moves.ml say when a search finds something. Vox
  tries them for any function that may raise, not only for properties. Copies of `find_opt`, and of functions that only
  compare strings, are shared now. Also new: `List.rev_map`, `find_all`, `Option.join` and `equal`. Not yet: `fold_left2`
  (two values to keep), `partition_map`, `merge`, and `String.make`. `String.map`, `mapi` and `init`
  are loops like those of `Iarray`.
- Other functions can use what a loop makes (`makes` in program.ml): `Iarray.map`, `mapi`, `init`, those of `String`, and
  a `for` loop that fills a private array. `Direct.finish` turns a loop's plan into a program for the whole array, which
  needs every element to be safe. `Direct.made` gives a proof about the rest of the program what it needs: the array, what
  holds for each element, the length, that an element is what the callback computes there (`told` in prove.ml), and that
  the same arguments make the same array. So a law about equal strings needs no lemma of its own for a loop: the law of
  `about_any` in moves.ml says the same from any position on, and induction reads the callback at each position. A
  promise such as `r = loud s` gets that law too (`as_property`). Proved: `loud (loud s) = loud s`, `back (back s) = s`,
  `back (a ^ b) = back b ^ back a` for short strings.
  Not yet: a loop of another module, parallel work, and a loop whose `requires` tests each element. The interpreters
  list at most 4096 elements (`Native.made`), so an open claim that is only false for a huge string has no hint about that.
- A search or a fold inside another expression becomes a function that calls itself with the next position (`walk` in
  loops_apart.ml). So do those that are the whole body of a function that others call, or of a property. A search for a
  position promises that it is in the array and passes the test (`found`), because the author reads the array there.
  Nothing else in Vox knows about these functions, apart from one group of laws: `about_walk` in moves.ml says what a test
  tells about `a ^ b`. command/test/searches_inside.t.
- `String.make`, `contains` and `index_opt` are read as `init`, `exists` and `find_index` with one character
  (`with_character` in reader/traversal.ml). Vox doesn't know yet that a found position is the first one.
  `make` has the limit of `init`: its length is that of an array or a string. command/test/letters.t.
- `a = b` now gives the same value for types with three or more constructors too. They share the answer `false`
  (`Share` in exact.ml). Still open for types that contain a string.
- A survey of LeanOx asked the reader about each of its 1,918 functions with only what that one needs: it reads 52.
  The types stop nearly all others: those of another module, `Map.Make`, mutable fields, `Z.t`, `format4`, arrays.
  Start with lib/level.ml, which all others need: six of its eleven functions are read, and command/test/levels.t proves
  that `positive` is right. Open: that `maximum` and `imax` keep the worth of a level. All cases of `maximum` are proved
  alone, except `a = b` because of the string. Together they aren't, even with an int in place of the string: after a test
  such as `a = Zero || a = b`, no attempt combines the equation with a property about `larger x x`.
  `validate` (a function called only for its exception), `Map.Make` and `List.assoc` come next.
- An induction can now keep a call that it opens (`opened` in prove.ml, `Both`). Before, `scan (a ^ b) p` was only its
  definition, and a law about the call said nothing. This is the last thing that `property` tries, so older proofs stay.
  `about_any` opens helpers and can also put the new value in place of the constant everywhere (`every`).
- Not yet: the same laws for folds, whose running value is spelled differently on both sides, and a search in a constant
  that is joined to other strings, as in `has '"' ("\"" ^ s)`.
- `for_all2` can answer before it sees that a list is longer. command/test/searches.t.
- `Fun.negate`, `flip` and `const` are read in place (`adapted` in reader/pure_term.ml), also as a callback. An argument
  that `const` drops is still evaluated, so it can still fail. `Option.compare` is in choices.ml.
  `List.for_all2` isn't there on purpose: it can return false before it sees that one list is longer, so a test of the
  lengths in front, as for `map2`, would refuse calls that raise nothing.
- Fixed, a wrong proof (never released; since 1f3062e): Vox read `Char.compare` as an answer of -1, 0 or 1, but the
  library returns the difference of the codes. `Char.compare 'a' 'c' = -1` had a proof. Most uses were refused by a second
  mistake ("unbound or polymorphic local variable"), which hid the first one. The new reader/test/basics.ml compares all
  that Vox accepts from `Option`, `Result`, `Int`, `Bool`, `Char`, `Iarray` and `String` with the compiled program. A new
  library function needs a line there or in shelf.ml. An array that a function returns is compared
  position by position.
- Fixed: a guess about a copy of `List.nth_opt` came from only one of the functions that share it, and Vox blamed another
  one ("the invariant is false before a round"). `shared` in guesses.ml: such a copy gets no guess about its arguments.
- `List.filteri`, `find_index` and `remove_assoc` are in reader/lists.ml, `Option.to_list` in choices.ml, and `List.cons`,
  `Fun.id`, `Bool.not` and `Bool.to_int` in pure_context.ml. `List.init` and `for_all2` aren't supported.
- A guessed rule could stay without a proof if the search had stopped before it. Then Vox blamed the program: "the
  invariant is false before a round". `patient` in prove.ml goes on, and `settle` in guesses.ml asks for it when only
  something else has no proof. Nobody has checked whether 0.7.2 has this. The proof was refused, never wrongly given.
- Properties help with preconditions, assertions and branches that raise now (`help` in prove.ml, which is `Lemmas.truth`).
  Before, they only helped with a result. `using` has the property whose definition is being read: only those before
  it help there, otherwise the search runs for ever. `Later` keeps mistakes after the test out of the search.
  All 505 saved programs keep their verdict, and one that took too long has a proof. command/test/helps.t.
- `List.equal`, `compare_lengths`, `compare_length_with`, `combine` and `map2` follow a second list, which is what they
  keep. `combine` and `map2` compare the lengths at the call. `for_all2` may answer before it sees that one list is
  longer, so it can't work that way. In Vox a list may be too long for `List.length`, so
  `List.length a = List.length b` doesn't say that they are equally long.
- `Char.chr`, `lowercase_ascii` and `uppercase_ascii` are `character` in reader/pure_expr.ml. command/test/characters.t.
- `=` on two strings: `strings` in translate/equality.ml writes `equal·string` and the loop `bytes·string`. exact.ml can
  have no theorem for them, since arrays with equal cells needn't be the same value. `about_equality` in moves.ml has the
  laws instead: itself, turned, through, cells, past. They assume the rule that Vox may have guessed for the loop.
  `reads` in lemmas.ml finds the position for cells. command/test/strings.t.
- Samples of strings and arrays were all the same element if there were 5, 10, ... elements to choose from (samples.ml). So
  Vox said V302 for some false properties where it now shows a counterexample.
- A law of Vox's own that the path already tells is skipped (`known_already` in lemmas.ml), so `most_laws` is 16 now
  instead of 32. That gave up sooner on a hopeless property: 12 s instead of 68 s for `ebb3078393`. Properties of the
  author aren't skipped, because no program needed it yet.
- Faster search: an order keeps the last values that satisfied all its facts (translate/witness.ml), and asks the solver
  only if they don't answer. The proofs are the same byte for byte. Saved programs on the iMac Pro: 3,258 s before and
  2,958 s after, for 511 of them. The merge sort `34b532670d` searches for 17 s instead of 34 s. `goal.anchors` grows
  during a proof, so read it again for each question. A hash of old questions was no faster, except for that one.
- Exact has no theorems for records and tuples, generic types and types in groups yet. Those are proved as before.
- The function list now has each member of a `let rec .. and ..` group, so the editor can check one of them.
- Tried and dropped: not to use such a rule for the calls that a law brings. It halves a proof and wins no program.
- `Resolved.rebuilt` took `[ l ]` or `(n + 1) :: put 0 []` for the matched list after `_ :: _`, because it compared unnamed
  parts as equal (since d86a85f, in no release). `Model` writes the program for AnTT from these cases, so AnTT judged another
  program: V501, an endless search, or claims about the wrong program. A part now has to be the variable with its name.
- `Cases.faithful` (cases.ml) now compares the cases of every function with its body, on every check and without inputs, so
  such a fault gives V501 even if only a rare input shows it. `Meaning` had only run the body. `change_meaning.ml` changes
  one operation of the cases at a time, and all 452 changes are noticed. What `Model` writes as text is still only compared
  by the proofs themselves, which follow the body.
- That text was tested with 380 random programs. The compiler ran each one, and its results were stated as properties. No
  text gave another result. `vox/command/test/facts.t` keeps 14. They found that a pair
  with an unused name gave V501 (`Bind` in model.ml now writes its type), and that `let none = [] in` gave V201
  (`Constants.replace` now writes such a value out where it is used, with the type of the use).
- Laws about tests (moves.ml, `Both`, `Either`, `about_kept`): `f (a @ b) = (f a && f b)`, or `||`, and `f l` implies
  `f (filter g l)`. Only for a property or an `ensures` that has no proof without them, so a failed proof takes 1 or 2 s
  longer. `Lemmas.left` read the wrong side of an equation between tests.
- A function that never ends gets an example, "sort with letters = [...] never ends", if a call leads to one with the
  same arguments (`Native.repeats`, `Explain.endless`). `Issue.native` says why `vox diagnose --run` has nothing to run.
  A loop whose arguments change forever, such as `n - 2` from an odd number, runs into the limits of integers instead.
  Not yet for functions inside others, for loops, or for merged and generic functions.
- Merge sort and quicksort end: guesses.ml proves how long the lists in a result are (`shorter`), with the new node
  `Depth`. Lemmas now ranks an instance by the calls it covers less those that would be new, and doesn't count a call
  with unknown arguments. That took random sorts (sorts.py, scratch) from 3 proved of 40 true laws to 29. No false one was
  proved. Samples got single elements and mixed lists of 4 and 5.
  smaller.ml also tries the program's own constants, so an example says 10000 instead of `max_int`.
  Open: the length of a filtered list needs its own law, sorts that split
  with `x :: b, a` don't always get laws about `List.mem`, a split into halves by position (`take n`, `drop n`).
- Laws about functions that count their steps: `zipper b rest`, `digits (n / 10)`, `down (n - 1)`, a merge sort with
  a depth limit. Earlier properties now help to prove an `ensures` too (claims.ml). `Lemmas.instances` keeps 300 ways at
  a time, which took that merge sort from 30 s to 4 s before the kernels. steps.py (scratch): 100 laws, no false one
  proved, each false one V110.
  Also refused: `let f = List.for_all p in f a && f b` next to arithmetic.
- Functions that take two lists apart together: `merge`, `zip`, `all2 test`, the shared elements of two sorted lists.
  `structure` in resolved.ml has several `places`: every call passes on a part of the first argument, or the same first
  one and a part of the second, which AnTT accepts as structural. `Lemmas.structures` takes the cases for a property
  from what its calls get, also `merge a []`, `merge l l`, either side of a `=`, and two functions together
  (`zip a b` and `zip b a`). The data prover has the same in descent.ml, for functions that take a test. A call that
  swaps two lists ends because their depths together get smaller, but laws about it need an `ensures`. The generated
  `=` on lists can go to the arithmetic prover now. merges.py (scratch): 260 laws, no false one proved, all false ones
  V110; what is left needs another law first, such as the length of a merge.
  `Lemmas.instances` has a budget of steps, because `diagnose --run` could search for hours in a long property.
- A function argument can have several arguments: `sort ( <= ) l`, `count (near 5) 3 l`. The reader writes a function
  that still waits for arguments as `fun x y -> f x y` (`waiting` in pure_term.ml), which `apply` completes for named
  functions, operators and those of List alike. A made-up test differs from its usual answer for one value of any
  argument (`Native.except`). `vox diagnose --run` asks the arithmetic prover for examples of properties on plain data
  after its own runs (`example_of_data`). pairs.py (scratch): 360 laws, all true ones proved, all false ones V110.
- Several totals from one function (`{ parcels; weight; heaviest }`): guesses.ml compares parts of an argument or a result
  (`step list`, at most 3 levels and 6 integers), and counts.ml has a `result` with a count or not for each part, also
  for a tuple or a record that is carried along. The search for guesses goes on after a wrong one as if it held, which
  halves the rounds. Its budget is 10,000 paths now, and it takes constants from called functions too. A polymorphic
  function that returned `int option` gave V501, because `answered` in prove.ml lost the bound. sums.py (scratch)
  compares with brute force: 480 laws, no false one proved and no V501. What stays open there is false for lists of
  over 1000 elements, or a sum of sums without a limit, or `count + 2`.
- A test as an argument next to integers, as in `hits (fun x -> x > 3) l`: `Apply` in resolved.ml is a call of the
  argument, whose result is an opaque value named by its text. callbacks.ml makes a copy of `hits` for each `fun` that is
  passed to it (`hits·with1`, inside the caller), with the variables of the `fun` as arguments. `cheap limit` alone is
  read as a `fun` too, if its arguments are names or constants. Lemmas looks through functions that aren't recursive, so
  laws about such a caller work. A property that AnTT refuses gets the copies as well (`moved`), and a counterexample
  from there wins. Refused: functions that return integers, the callback of a fold over an array, `fun`s in a module with a hand proof or a library. Only properties get the second prover after AnTT refuses,
  so a wrong `ensures` on plain data still gives V302 (the Guide, a screenshot and test-setup.sh show that). tests.py (scratch) compares with brute force: of 180 laws,
  105 true ones proved, 54 false ones with a counterexample, 21 open that are false only for long lists.
- Apple Silicon (2026-12-24): commit a194a3e builds natively and passes the unit tests and the suite. AnTT runs in an
  x86-64 container there, so each example takes 15 to 70 s. cmdliner and spawn came from their sources in `vendor/`.
- Collects does this for lists in the prover for plain data: `more₀go` (`go (y :: a) l = go [] l @ (y :: a)`) and `split₀go`
  (`go [] (a @ b)`), or the other way around if `go` ends with `List.rev acc`. `Joins.ignores`: AnTT can't settle an
  argument that a function only passes on, so a rule gets it from the property's arguments (`Rewriting.fill`). An
  induction is on the argument that most functions take apart (`Splits.inductions` with `preferred`). One more attempt
  goes without the author's properties (`stated`). collects.py (scratch) makes random functions of this kind: about 95%
  proved, never V501. Generic properties don't get these laws, as with Joins.
- Flags does this for a truth value (`stays₀`, `begins₀`, `goes₀`, `split₀`). `shown₀` and `opens₀` take the list `x :: l`
  from the row (`Joins.fill ~opened`), because AnTT can't find `x` once `p x` has been computed. The other arguments
  come from the property too, with its constants (`Induction.values`). AnTT's laws shorten a test, so there is a rule
  for the short form as well (`Flags.shorten`). flags.py (scratch): 266 of 270 true laws proved.
- Moves learns laws about each count f, one after another (`learn`, `Theorem.gaps ~known`): `f (a @ b) = f a + f b` for
  each join (`Counts.total`), or moved, empty, swapped and alike if there is no sum, as for a largest element; then same
  for a function that turns the list (`f (List.rev l) = f l`). Then the same for f of a map or filter, unless f doesn't see
  that function. Moved is first, because `rev_append` needs it for empty.
  Lemmas takes uses of properties in turn (`waiting`), those that fit more calls first. It gives a law of Moves only to a
  property that calls all its functions, where its whole left side occurs (`left`). It matches `x :: b` only with a list
  that has an element. All uses of `List.length` share one copy (`Shared.is_length`). Guesses also looks at copies of
  generic functions (`top`). countlaws.py (scratch) makes random equations. Open there: counts that stop early, after a
  map or filter that makes the order irrelevant.
- A recursive call with a known constructor (`f []`, or `f rest` where `rest` is empty) gave V501. The proof now
  follows the definition there (`computes` in prove.ml), like AnTT does.
- A rule that several copies of `List.length` share is copied before Vox adds a guess to it. That gave V501 Not_found.
- Samples uses the constants of all functions that a property calls (`Samples.reach`), so `if n = 77` in a helper is
  found. `diagnose --run` runs the properties also if a proof is missing (V302, V402), with `search_all`.
- d5dcc48 passed everything on Linux, and b492e74, with the same code, on the Mac.
- 460 changed programs with nested types (mutate.py) got no wrong verdict: 106 proved without a counterexample,
  107 with one. Cases that nothing reaches gave V501, and are left out now (`reachable` in equations.ml).
- `flip (flip t) = t` isn't proved if the function for the list doesn't call the one for the tree.
- 0b1f3b8 (nested types) and 2f15cbd (types joined with `and`) passed everything on the Mac and on Linux.
- Branch new-core has the editor core of grotto's pull requests 10 to 13 (776136f), which are still open. It adds **Import
  Approved Rules...**. Don't merge the branch before they are merged. Then run dev/core.ts with grotto's main, because
  core.json has to name a commit that is there. test/host.ts imports what it exported: once with the same rule, and once
  with a weaker one, which must show as changed. That test in VS Code passes on the Intel Mac with this core, and with
  7 and 9 to 14 merged together in a local clone, which had no conflicts (2026-12-27).
- The editor core comes from querygraph/grotto now (core.json names 6543422, which is in its main). Change it there by
  pull request. Its `setup` and `example` replaced Vox's own commands. Unit tests can't see two commands with one
  name, so run test/try.ts in a real VS Code after each new copy. It passed on this Mac, with TypeSec.
- Still open: `(x :> int)`, timings and Apple Silicon.

## Resume · 2026-12-22 · 0.7.2 released, V67 and the shared editor done

Vox 0.7.2 is public at tag v0.7.2 on 9d4f134f. 0.7.1 is at e5b7822e.
Pages has 0.7.2 and the narrated video. First Pair has the 0.7.2 Guide,
built from 7647e467, at a54e65a. Leave the 0.7.0, 0.7.1 and 0.7.2
tags, assets and versioned Pages files unchanged. No release
job is live.

**Review the Rule** in VS Code shipped in 0.7.2,
a short release without the example suites or Apple Silicon. The editor request takes an
optional `review`, and `reviews.compare` does the comparison.
The shared `approvals.ts` keeps approvals in VS Code's global storage.
`test/host.ts` approves the TypeSec rule, weakens it and
expects V306 with a passing proof.

V67 is done and merged to the local main, not pushed. Its record is
in the checkpoint below.

The user decided on 2026-12-22 to replace all Python, in Vox with
OxCaml and in Rox with Rust, in a DRY way that stays aligned. That comes
before V68. Rox has done its part. Vox's is on the branch native-vox, in
the worktree dev-v8/native, not merged or pushed.

- The command, the reviewed proofs and the TypeSec lesson are committed
  at ee8efb9. VERIFIED_OXCAML.md lists what was compared and what went away.
- After that, every example got a test.t, and vox/dev builds and checks the
  Guide, the download page and the checker image. All 60 example tests, the
  unit tests and the suite pass on this Intel Mac. The packaged extension
  passes in a real VS Code, with TypeSec.
- dev-v8/python is the last Python version, for comparisons. Don't edit it.
- An example's test.t needs AnTT: dune build --profile release @examples/examples.
- Still to do: a Linux and an Apple Silicon executable, an install on an
  empty machine, and the timings on both hosts.

V68 is under way on the branch everyday-oxcaml, on top of native-vox in
the same worktree. Nothing is pushed.
- Done: folds that keep a Boolean, option or record, = and <> on
  options, tuples, records and variants, a type and a function with one
  name, and cases that follow a match into tuples and lists.
  examples/summary and the end of examples/programs/test.t show them.
- A contract or property that compares two integers that both vary, in
  records, now uses the prover for arithmetic if its module stands alone.
  A hand proof about such a function has a new goal, so say so in the
  release notes. Libraries keep the old translation.
- replay_modules.exe --accept FILE prints the recorded cases again with
  what the translator says now. Review the difference before keeping it.
- All unit tests, examples and the suite passed on this Intel Mac on
  2026-12-23. Neither Linux nor Apple Silicon has run this branch.
- Strings and characters can be read, matched, scanned and compared with
  constants. A char is a scalar with values 0 to 255. A string's length is
  bounded by max_int and not by the array limit. examples/names shows it.
- A module can use the types of its libraries, with contracts, `open`, project
  files, reviews and replays. The caller's proof has copies of what it
  uses (translate/imported.ml). examples/accounts shows it. A library
  without claims of its own is accepted if another module uses it.
- Enumerations and record patterns work next to machine arithmetic
  (translate/decide.ml, layouts.ml, Prove.distinguish).
  examples/crossing shows them. translate/meaning.ml compares the resolved
  program with the typed one before each proof. It found nothing in the
  recorded modules, and it catches a mistake that this work had made.
- Constants can be inside patterns, and names can have primes. A general
  rule can serve a function on particular types, also in plain data.
  An unexpected exception in Vox is V501 with exit code 2, not a crash.
- Records, options, tuples and constructors with arguments nest in each
  other next to machine arithmetic. examples/receipt shows it. translate/eliminators.ml
  writes the AnTT for each type, and templates/tuple.in has the pairs.
  Counterexamples now say Some 0 and not Some (0). The model text of a match on
  an option changed, so mention hand proofs that name Choice in the release notes.
- Named constants, other names for types, types joined with `and`, any label, Int.equal
  and mod came from ordinary programs that Vox refused. examples/clock shows them, and
  VERIFIED_OXCAML.md has the refusals that remain. Quotient and remainder
  have facts about q * y + r (Prove.divide). Certificates add up constants
  as they double. The search for a counterexample now also tries likely inputs (samples.ml).
  Quotient.antt changed, so mention hand proofs that name it in the release notes.

Correction: the message of commit `12eea30` says that all unit tests passed. They did not. The
local gate script printed the status of `tail`, which hid that `vox/command/test/diagnose.t` still
expected `Some (0)`. The script now reports the real status, and this checkpoint passes with it.

- Types with parameters, `result`, the functions of Option and Result, functions as arguments,
  inner functions and `a * b` when both vary are accepted. examples/pizza and
  examples/board show them. The reader unfolds functions (reader/pure_term.ml, choices.ml),
  translate/multiples.ml has the facts about products and quotients, and
  translate/scope.ml has the names in a proof. test/native_meaning.ml compares each
  operation with the compiler's. Digits.antt has every number that a proof mentions.
- A hand proof in a module that relies on a library's rule could not be accepted before: its
  goal said Type 0 and is Type 1. Fixed, and worth a line in the release notes.
- Arrays, strings and characters can be inside declared types, options and tuples, and a string
  constant is a value. A function that returns a string or a chosen array can have
  `ensures`, about the whole result. examples/badges shows them. Machine.Cells is the
  condition, translate/characters.ml spells constants, Fragment.result says what a rule is about.
  A native replay prints strings and arrays up to 64 long, and only the length of others.
- Optional parameters and unit are accepted (reader/pure.ml `filled`, translate/standard.ml).
  A module with types of its own can call an arithmetic library. It gets copies of what it uses, as
  with shared types. Settings.entry decides what a validated call is, from the worker's loop.
- A function on integers can call itself. AnTT gets it with a number of steps (model.ml, `steps₀_f`),
  and one without steps left has no proof. theorem.ml `measures` lists what may get smaller, and
  `by_steps` proves the theorem for any number of steps by induction. templates/recursion.in shows that
  `plenty` steps are always enough. Every caller sees only the rule (prove.ml `finished`, `again`).
- So can a function on a list or a tree next to integers. Resolved.structure finds those that AnTT can
  define by cases. The others count steps, with Eliminators.depth added. Prove.learn uses such a
  definition when the constructor of an argument is known. Translate.attempt tries the prover for arithmetic
  first and then the one for data (Groups.either). smaller.ml shortens a counterexample.
  examples/setlist shows all of it, with a sort and a search tree.
- Recursive functions inside others, and those of List, are read as functions of their own
  (`lift` in reader/lifted.ml, reader/lists.ml). func.inside names the function around them, and reports leave them
  out. `keep` turns the invariant of a fold into a precondition and a rule. examples/basket.
- `raise`, `failwith` and `invalid_arg` as values become Resolved.Unreachable. Only the last step of a parallel
  callback keeps `invalid_arg` as an outcome (Resolve.reply, and `reply` in native.ml). examples/rota.
- `while`, `for`, `List.iter` and references are read by reader/statements.ml: `run` takes what follows as a
  continuation, and `loop` lifts a function whose exit runs it. Counter and Fill still take the loops over
  arrays that they know; Counter falls back to this through `attempt`, which leaves nothing behind.
  examples/shelves.
- A lifted function is told what is known around it (reader/facts.ml, and `relevant` in lifted.ml).
  `once` keeps one function for each loop, although what follows a `for` is read twice. When you change the reader, also
  try reader/test/random_programs.ml with other seeds. It found a leak, an exponential reading and a missing constant.
- Vox guesses rules for loops and inner functions when a proof fails (translate/guesses.ml, called by
  `guessing` in translate.ml). `Prove.t.quiet` stops at a gap without looking for an example, and spans with a
  negative line mark the guesses. Of 16,650
  random functions (seeds 10 to 120), 10,626 have a proof instead of 9,987 and 5,517 a counterexample instead
  of 4,947, with no wrong verdict. 507 are still open.
  A recursive function that called a library had no proof before, because `recurring` left out the promises.
  Next for it: rules about `mod`, and more relations.
- A refusal first tries samples of the whole outer function and reports whatever goes wrong there, not only
  at the place where the proof stops (`try_samples` in explain.ml).
- Submodules are lifted by reader/submodules.ml, called first in reading.ml. `Text.dotted` and `Text.undotted`
  change the names for people and back. examples/oven. A module in a `.mli` is the next part.
- The Guide linked single files with `link.args0`, which only projects have. `dev.exe guide` now refuses that. The
  examples' test.sh finds the objects by itself, so it did not notice.
- Next: the open rows of that table, and timings on both hosts.

Shared editor core
- Rox is the Rust counterpart, in ~/src/rox, built by another session.
  Its editors/core has everything in the extension that is not about
  a language, and COMMON.md has the ideas both tools share.
- Both extensions are TypeScript, and so is every other script for Node or
  a browser. Write no JavaScript. Run `npm ci` in editors once. Node then runs the sources
  directly, and the build compiles what goes into the VSIX.
- The core lives in Rox. editors/vscode/dev/core.ts copies it whole from a clean
  checkout to editors/core, and editors/core.json has the revision and hashes. A test fails if
  the copy was edited. Don't edit ~/src/rox from here.
- Vox is public and Rox is not. Ask the user before pushing the copy.
- The core exports approvals in the format approved-rules-1. The editor
  never reads them back. `vox check --approved FILE` holds a build to them (report/approved.ml),
  and both tools run the shared cases in editors/core/test/cases.

Limits
- A library of pure data keeps its old in-run protocol, with one
  library and no dependencies.
- The kernels check each module's theorem. The step to one theorem
  about the whole project is by construction.

Open points
- The public 0.7.1 VSIX passed the volume and TypeSec exercises
  on Intel and on Capitola, the Apple Silicon host. The four logs
  start with publicVsix71. Nothing remains open there.
- The TypeSec movies were filmed again on 2026-12-22 with Vox 0.7.1
  and syntax colors. The kit is Vox-TypeSec-0.7.1 beside the 0.7.0 one
  in iCloud. RECORDING.md has the steps and tools/recording the scripts.
  Nothing was posted.
- The recording kit for 0.7.1, with OCaml in color, is in
  ~/icloud/books/Vox-TypeSec-0.7.1. RECORDING.md has the steps
  and tools/recording the scripts. The narrated video is on YouTube. The blog
  textpack is in docs/blog/vox and iCloud. Nobody posted the blog.

Use the existing AnTT executables in vox-ox9-0nxaq3pg.
Keep rattle-build and LeanOx untouched. Do not run builds
on SUSE. Logs are relative to _build/verified_oxcaml/dev-v8.

## Checkpoint · 2026-12-22 · The editor core shared with Rox

The VS Code extension uses the core at Rox 86e47c6. Vox keeps only its
adapter, its sources and its own commands. These passed on this Intel Mac
- 23 editor unit tests and 6 tests of the editor request.
- The packaged extension in a real VS Code, with a counterexample, a
  repair, a cancelled check, the review of a rule and its export.
- The TypeSec panel in a real VS Code, before the export test was added.
- test/portable.js on the self-contained package.
Not run on Linux or Apple Silicon. The full gate was not repeated, since
only the editor and its request to the driver changed after V67.

## Checkpoint · 2026-12-22 · V67 · Follow a promise through the project

Every command uses the generated interfaces. A machine module can use
several libraries, listed in vox.project.json or with a repeated
--using. Each library is proved once in its own evidence folder and the
caller records the digest of every interface it relies on.
vox/replay_store.py keeps kernel runs, so a private edit recompiles the
callers and reuses their proof. --expect and --review name direct and
indirect callers. Follow a price through four modules in examples/checkout.

Both full gates passed at 4b2987de, on the Mac and on Linux, with the
release tests, every example and, on Linux, the vault comparison. The
logs are gate67b-mac.log and gate67b-linux.log in dev-v8. Later commits
change only notes, the measurement report and one indentation.

The first round, on 9e660ee1, failed only in data, pipeline, workbook
and checkout, the same on both hosts.
- workbook found a real error. A hole in a library's proof was
  refused with V501, not V302, when its caller had no laws.
- checkout compiled its mixer without the interfaces of Aurox.
- data and pipeline did not expect the new list `recompiled`.

The gate does not run test/portable.js on the packaged extension. On
V67 it still expects new kernel runs after a restart, where Vox now
reuses them. The branch shared-editor corrects the test and passes it.

A private edit saves little waiting. Read benchmarks/programs/LAYERS.md.

## Checkpoint · 2026-12-22 · V67 · Use the interfaces in every command

The project file accepts a list of libraries, sorts them and names
the files of a cycle. A library with claims of its own is checked
once, even when the project file leaves it out. verify --project
refuses a caller whose recorded interface differs from the one its
library proved. In examples/checkout two lower modules accept higher
prices and the checkout two layers up is refused. Its mixer project
covers a worker and generic functions.

49 of the 51 unit test files passed. test_editor and test_replay
wait for the reader from the gate. The workbook then showed that
verify --project rebuilt the link order by name and could refuse a
valid project. Plan.modules now gives the build and the check one
order. test_projects passed with a new test for it. The other unit
files have not run since that change.

These example checks passed with both kernels before the fix: teams,
sensors, duals, records, postage, station, cinema, dispatch, window
and checkout without its mixer project. fares passed after it.
After the fix, workbook, station and checkout were cut off by a time
limit of 117 seconds. None had failed. The workbook had passed
offline verification and its native runs. Run all three again with
a longer limit. checkout has not reached the mixer in its own script,
though that project passed by hand.

circuit has no complete pass yet. Earlier runs stopped because the
scratch wrapper hid a test compiler, then because the driver was
edited during the run. circuit and dispatch were running again at
this commit. Do not edit vox/ while an example check runs.
layer_cost.py has not run yet.

The workbook now counts 138 generated claims, one more than before,
for the rule that Shelf offers. tools/v67 is gone.

## Checkpoint · 2026-12-22 · V67 · Name the result a caller may use

A checked program has one result. Promise.keep combines that
with the contract proof, so a caller gets a named answer, its
range and its rule. Both kernels accept a caller that relies on
two equal calls agreeing and refuse one that assumes a value the
rule leaves open. Remove Lawful, machine_law and laws.py.

## Checkpoint · 2026-12-22 · V67 · Carry a contract to any caller

A caller is a theorem about every function that meets a
library's interface. chain.py checks three handwritten layers
separately and linked. A private change leaves the files above
it alone. A rule weakened to true is refused in the middle.

Lawful proves monotonicity and the conjunction of two results
for 18 scalar operations, then turns a contract proof into
Meets. machine_law follows the compiled body. laws.py passed
70 laws in 25 example modules in both kernels with no axioms
and refused a law with one literal changed. Eleven modules
were skipped, seven of them outside the scalar fragment.

## Checkpoint · 2026-12-22 · Vox 0.7.1 · Release the predicate review

release71-mac and release71-linux ended with GATE PASSED and
exit 0 before anything was published. All five archives match
across hosts. The proof files and checker image are identical
to 0.7.0. verify_release.py passed on the staged files and
test-install.sh passed with the final VSIX. 67 unit tests in
five modules passed with the inspector from the gate. The
seven public files, eleven Pages files, PDF, EPUB and iCloud
copies matched after publication.

## Checkpoint · 2026-12-22 · V66 · Measure a review

Twelve pairs per contract and host compare a named rule with
its approved digest on a reused proof. Paired wall ratios run
from 0.994 to 1.017. Both hosts computed the same digests.
[The report](benchmarks/programs/FARES.md) includes the load
from another container during the Mac build trial. Every round
is kept. test_predicate_report.py refuses reordered, missing
and altered samples. clients66c and linux66b passed the 16
installed groups. privateVsix66a passed 16 tests and the
portable editor check.

## Checkpoint · 2026-12-22 · V66 · Follow a predicate through the library

Recover the result rule and its transitive environment
from both audited captures. Compare typed terms across
all contexts. Resolve references before dropping local
names and positions. Keep public identities and order.

compile66a exercised the shipping example. unitFares66a
passed 107 tests. objects66a compared seven claims and
both measured workloads. faresPack66a needed the native
example in the Guide. faresPack66b and fares66a checked
11,003 ages, three changed rules, a bad ticket price,
proof reuse and a replacement implementation. readFare66b
ran all 14 steps in the Guide with the portable image.

Ignore location and compiler identity changes when an
assertion or private loop moves. lookStability66a exposed
that issue. Walk chains of helpers and types iteratively.
longCheck66c checked 1,251 functions and all 15 focused
tests. privacy66a showed how a weaker disclosure rule
passes an ordinary proof and fails a pinned review.
walk66a ran both tutorials in empty directories. It checked
all twelve shell blocks, V306 twice in each example and
the restored privacy rule. testPredicate66a checked the
measurement harness on two pairs before collecting data.

main66a and linux66a passed 163 application and three Lean
scheduler claims, sa66a 101 standalone claims. Both vault
comparisons passed. All three used input 4aed3941.

## Checkpoint · 2026-12-22 · Vox 0.7.0 · Publish the illustrated Guide and fix both regressions

Report misplaced signature attributes in the interface and
implementation attributes in the implementation. Cover both
exact spans. The rebuild test now replaces the compiler the
installed reader uses, keeping size, timestamps and path fixed.
The full fixed replays on macOS and Linux reproduced the same
five archives. The proof archive, checker and Debian sources
kept their public hashes. The updated package and extension
are development builds.

buildIll77, testFinalReader77, pdfFinal77, dry77 and publishIll77
passed. publicCheck77 matched all 170 responses and 19 anchors.
Its follow-up expected the cover to be the first numbered PNG.
With twelve new figures the EPUB assigns that role to file12.
publicRead77 found the cover through the manifest and verified
the first spine entry, 695 listings and all twelve images in both
readers at four widths. cloud7art77 and kit-cloud77 confirmed the
two edition files, 22 recording files and the ZIP.

## Checkpoint · 2026-12-22 · Vox 0.7.0 · Illustrate VS Code and the TypeSec walkthrough

Use twelve original PNGs from VS Code with the downloaded VSIX.
Five show installation and a volume check. Seven cover TypeSec
through the generated proof and failed unsaved change. Compare
captions, bytes and code in reading order. illustratedHtml77c
checked 695 listings and eyeProbe77 checked four screen widths.

The local guide-screen-070 folder holds the captures and edits.
Both 1080p videos are silent for narration. The 336.5 seconds span
seven chapters and 65 timed captions. Check both 10,095-frame
decodes, the PDF and the prompter. kit-cloud77 confirmed the 22
files in iCloud books/Vox-TypeSec-0.7.0 and its ZIP. Keep the
files together for offline playback. No video was posted.

## Checkpoint · 2026-12-22 · Vox 0.7.0 · Record the public replay and V65 timings

Preserve the public tag. Record the post-release proof comparison
and both failing example suites separately. Rebuild tables from
the original V65 measurements at 7b592274. All rows matched.
The release activity overlapped measurements. Both proofs and
all 1,412 vault cases agreed across hosts. After publication
we downloaded every file, checked its digest and ran the CLI.
The offline mutation checks rejected each altered artifact.

## Checkpoint · 2026-12-21 · Vox 0.7.0 · Ship the editor and Guide

Version the VSIX, Aurox, the CLI, checker image and
Guide together. Release the tested files first. Reserve
the replay receipts for the completed cross-host checks.
The isolated Intel host logged the same warning on
shutdown as the controls. Its extension tests passed.
The isolated Apple Silicon host exited normally.

## Checkpoint · 2026-12-21 · V65 · Keep a promised result

Check each --expect against the audited claims of every
occurrence of a public function. Compare the domain and
result clauses. Safety, an author's law and an excluded
definition cannot discharge an expectation. Keep the names
review separate from reviewing the body of a predicate.

postage65a reported both Rate.quote occurrences and all
five direct proofs. postage65b found the enclosing driver
during a nested source test. The isolated postage65c run
reported V305 for the absent contract and V110 for 499 at
5,000 cents. cart65a passed 18,434 native cases and both
repairs. unit-postage65a passed four checks. objects65a
validated five statements and both native trials.
reader-shipping65a ran all twelve steps from the Guide
with the portable image and driver. guide-preview65a
needed the saved negative cases report. The second run
passed with the report in place.

The staged 0.7.0 editor ran on Intel Mac, Apple Silicon
and Linux. See guiRehearse70, capTest070, vmRehearse7za
and linuxTrial7f. Keep the five pinned inputs for the
clean release builds.

Make now builds frequencies.exe once before installing
the examples. Concurrent requests to build the same Dune
target had blocked on the Mac or failed on Linux. With
the shared prerequisite, make -j5 passed all six suites in
fastCases7mac and fastCases7linux. Each suite still has
its own installation, proof directory and exit check.
The full gate must run all 56 on each host.

main65a and linux65a passed 163 application and three Lean
scheduler claims, sa65a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 056fdce5.

## Checkpoint · 2026-12-21 · V64 · Measure a verified caller across an interface

clients64c and linux64b passed for
cinema, radio, dispatch, station, contracts, arithmetic, optional, data, teams, album, tickets, inbox. Mac and Linux timed
9bf12818 separately in timeMac64a and timeLinux64a.
All 325 checks through V64 passed. Four workers cut
repeat build time. The direct loop won 143 of 144
pairs with two or more workers. Retain every round.
Photos used 0.76 CPU at the start.

After lockTrial7 showed Dune contention, the V65 pilot
built the client executable once. Both fastCases7mac
and fastCases7linux passed. Only source/Makefile inside
the CLI changed. See fastRepackMac7 and fastRepackLinux7,
editorKit070jtest and guiRepack7j. Use the new retained
kit for comparison with the final release.

## Checkpoint · 2026-12-21 · V64 · Check part of a library

Compile the interface before the implementation.
Read both signatures and typed bindings together.
Keep contract dependencies from the interface and
reject excluded obligations. Surface every export,
including unchecked operations, in the report.
Check imports by the signature UID and selected name.

compile64a passed. cinema64a needed an int annotation
on a local equality. cinema64b checked six claims in
the selected library and client and rejected a call to
an unchecked export. library64a passed all seven cases.
cinema-pack64a and objects64a passed 66,355 calls and
four rejections. unit-cinema64a passed 155 tests. reader-trial64a
combined two draft scripts. b passed the four sources
including the omitted logger and link. guide-makers64a
passed 2,196 links.

main64a and linux64a passed 163 application and three Lean
scheduler claims, sa64a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input cd2aaa16.

## Checkpoint · 2026-12-21 · V63 · Measure a selected function in an executable

clients63c and linux63b passed for
radio, arithmetic, contracts, optional, tickets, photos, ledger, words, parallel, window, limiter. Mac and Linux timed
e79ffe93 separately in timeMac63a and timeLinux63a.
All 320 checks through V63 passed. Direct beat every
parallel run of at least two workers. Photos used one
CPU at startup. A transfer overlapped the last three
slower Linux rounds. Kept every original sample at
the user's request. The repeat timeLinux63b was
already running. It ended without replacing any
data in RADIO.md.

## Checkpoint · 2026-12-21 · V63 · Check part of an existing file

Follow explicit roots using typed identities and
local contracts. Check the annotations against the
complete original source. Record exactly what was
selected and outside, including top-level effects.
Report omitted functions in the total count. Link
the same object whether or not the selection is used.

compile63b, partial63b, radio63a and objects63a passed.
unit-focus63b passed 117 checks. radio-pack63a looked
for the diagnostic envelope on a flat proof failure.
radio-pack63b passed, including 10,003 native calls,
an absolute initializer marker with a positive control,
a changed root with the same dependencies and four
rejections. reader-trial63a checked the new walkthrough.
guide-makers63a checked 2,171 links.

main63a and linux63a passed 163 application and three Lean
scheduler claims, sa63a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input d75e810e.

## Checkpoint · 2026-12-21 · V62 · Measure two schedules under one contract

clients62c and linux62b passed for
tickets, photos, telemetry, intake, counters, frames, pools, limiter, window, heat, edges, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, settings. Mac and Linux timed
146adb49 separately in timeMac62a and timeLinux62a.
Twenty-one installed clients passed on both hosts.
Larger chunks won every pair with at least two domains.
At eight the paired ratios of small to large were
1.214 and 1.176. Allocations matched at every limit.
Direct was faster at two, four and eight domains.
See TICKETS.md. All 315 checks through V62 passed.

## Checkpoint · 2026-12-21 · V62 · Validate before inspecting settings

Retain typed application labels in canonical argument
order. Check every binding including the pool, and keep
the data guard independent. Generalize the branch theorem
to distinguish normal rejection, either scheduler error
and an accepted list on every legal schedule.

compile62a and ast62a passed. A Homebrew path change
exposed the system Python during the a trials. Use
uv CPython 3.15.0 on the Mac. unit-labels62b passed.
label-call62b found a tuple that needed nesting.
label-call62c and tickets62a passed including both
labels, a pool and all setting errors. unit-labels62c
passed 209 tests. tickets-pack62a checked 1,247 calls
per capacity. reader-trial62a and objects62a passed.
guide-makers62a checked 2,152 links.

main62a and linux62a passed 163 application and three Lean
scheduler claims, sa62a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input d0b6b2da.

## Checkpoint · 2026-12-21 · V61 · Compare fresh and reused workers on accepted frames

clients61c and linux61b passed for
photos, telemetry, intake, counters, frames, pools, limiter, window, heat, edges, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, settings. Mac and Linux timed
91d718d2 separately in timeMac61a and timeLinux61a.
The pool won 11 of 12 pairs at eight domains on the
Mac and 12 of 12 in the guest. Fresh over reused time
was 1.051 and 1.310 at the median. Direct won every
pair at two, four and eight domains. See PHOTOS.md.
The direct controls differed by less than one percent.
All 310 milestone checks through V61 passed.

## Checkpoint · 2026-12-21 · V61 · One pool for a sequence of frames

Read a first pool parameter on the public function and
the first argument of the guarded call. Require the same
binding. Retain both locations and the dynamic ownership
requirement in the audit. Reuse the admission theorem
with the schedule that includes reused batches.

compile61a passed. ast61a ran outside the source tree.
ast61b identified the pool and data by binding. The
admit-pool61a and photos61a checks passed both kernels.
unit-guarded-pool61b passed 204 tests. photos-pack61a
compared 219 calls at each capacity and rejected six
unsafe edits. objects61a, reader-trial61a and
guide-makers61a passed, including 2,129 links.

Caught a benchmark name collision with V49 before
promotion. Registered photos as oneframe. Added
checks for both pairs. pairs61b, objects61c and
guide-makers61c passed.

main61a and linux61a passed 163 application and three Lean
scheduler claims, sa61a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 858204fc.

## Checkpoint · 2026-12-21 · V60 · Measure a rejection before starting parallel work

clients60c and linux60b passed for
telemetry, intake, counters, frames, offers, latency, limiter, window, heat, edges, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, settings. Mac and Linux timed
761bb037 separately in timeMac60a and timeLinux60a.
Both entry points returned None and allocated zero bytes
after checking 262,144 readings with a missing final value.
On complete inputs every paired comparison favored direct
execution. On Linux, rejected calls to collect consistently
took twice as long as direct rejection even at capacity one.
The timing does not establish a cause.

The 0.7.0 VSIX assembled from the V60 checkpoint plus
the staged V61–65 changes matched the existing rehearsal.
See candidateFrom60.project and repackFrom60. SHA-256
b1f8c18cc915deac9d429158b2577f9623b919eeee6d39469879d570469ebf71.
All site files matched too. Compare the actual release
build and downloads again. Development after V65 remains
private until after the tag.

The staged 0.7.0 VSIX passed both isolated VS Code
hosts in guiRehearse70 and capTest070. Verified the
policy, an unsaved error, a repair and reopening. Eleven
TypeSec examples passed and both kernels checked the 82
claims. Both rejected edits and the proof opened.
Rechecked the native vault alone. On Intel, VS Code
1.93.0 logged a utility worker termination after the
extension host exited successfully. Empty controls in
guiControl70a and b without Vox reproduced the message,
including with a short path. No Capitola setup changed.

## Checkpoint · 2026-12-21 · V60 · Validate a parallel call

Share the branching rule with direct callers. For a
fixed initializer, require a success at every live
position. Induct on the remaining length to recover
the complete list, each callback's value and its
position predicate. Use the scheduler theorem to
identify that list with every permitted observation.

compile60a, admit60a, admit-simple60a, admit-pair60a
and admit-branch60a passed. An explicitly checked
result rules out any reachable exception. A branch
that the guard excludes passed both kernels.
unit-admit60b passed 173 tests. telemetry-pack60a
used a polymorphic failing branch in one negative
test. b pinned its result type and passed all four
rejections. Compared both public calls to lists for
68 batches at each capacity. reader-trial60a passed
without Lean. guide-makers60a checked 2,107 links.

objects60a hit an explicit zero in the allocation
record for the rejected batch. alloc-probe60a checked
the raw output at all capacities. Accept a real zero,
reject missing and malformed samples. objects60b
and seven tests in allocation-tests60a passed.

mixed-schedule60b also tested a separate initializer
with labelled arguments. It exposed a name conflict
between the Boolean decision and schedule checks. Use
Entry.Validator in Parallel. telemetry-pack60c passed
both kernels for the original and mixed modules.

main60a and linux60a passed 163 application and three Lean
scheduler claims, sa60a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input f10755b8.

## Checkpoint · 2026-12-21 · V59 · Check both outcomes of the public validation

clients59c and linux59b passed for
intake, counters, frames, offers, latency, limiter, window, heat, edges, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, settings, workbook. Mac and Linux timed
eb5279ae separately in timeMac59a and timeLinux59a.
Each host passed twenty installed groups. Removing the
last reading keeps all 262,144 input checks but skips the
copy and output check. The median direct pair cost 5.95×
as much for acceptance on Mac and 8.96× on Linux. Across
independent batches Mac scaled to eight domains. The VM
did best at four on success and two on rejection.

## Checkpoint · 2026-12-21 · V59 · Validate the caller

Resolve both typed calls and require the unchanged
arguments in order. Keep the worker private behind an
interface. The Entry proof consumes the actual decision.
A failed validation yields None. The other branch
preserves the worker's value and predicate at every
position, reusing its checked theorem.

compile59a and entry-kernel59a passed.
The first caller in try-call59a passed. try-public59a
accepted a signature with hidden helpers. try-exact59a
exposed a missing type for an indexed result applied
under Guard. Added Guard.at to p58 and p59. try-exact59b
passed eight claims with both kernels, including the
original reading at each position.
intake-pack59a compared 13,237 public calls and rejected
seven edits. reader-trial59a used the installed command
with Lean blocked. unit-entry59b passed 168 cases.
objects59a, guide-makers59a passed including 2,085
links.

main59a and linux59a passed 163 application and three Lean
scheduler claims, sa59a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 5b8491e9.

## Checkpoint · 2026-12-21 · V58 · Validate one immutable snapshot once

clients58c and linux58b passed for
counters, frames, offers, latency, limiter, window, heat, edges, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, settings. Mac and Linux timed
7fb4babb separately in timeMac58a and timeLinux58a.
The median paired saving over repeated validation was
7% on the Mac and 10% in the guest for a direct map.
Two, four and eight domains took longer than the direct
path in every pair with either validation policy.

The resume section now points to the release runbook.
Two independent local copies include the command texts,
state and recovery steps. A fresh reader restored every
entry and compared each one with the running session.
They are development records, outside the release.

## Checkpoint · 2026-12-21 · V58 · Use one validation for every worker

A universal guard ranges over the actual immutable input.
Its checked evaluation guards the original result promise.
Derive the whole implication from the local validator
and each worker at a valid position. On native replay run
the real validator and require its success first.

guard-kernel58a needed a typed predicate. b passed.
guard-simple58a and guard58a proved the increment and its
parallel replacement. guard-trial58a found an overflow in
each implementation, a call to Option.get on None and
a different value from the reference. It rejected an
existential test and a check of another argument.
guard-demo58a, guard-manual58a and objects58a passed.
unit-universal58b passed 160 cases. counters-pack58a
compared 880 batches at each of four capacities.
reader-trial58a ran with Lean blocked. guide-makers58a
verified 2,062 links.

Added Guard.at to type a position-dependent result before
applying it to an index. try-exact59a exposed the missing
type and try-exact59b passed after the fix. Checked the
exact promise directly in counters-pack58b, then repeated
reader-trial58b, unit-universal58c and guide-makers58b.

main58a and linux58a passed 163 application and three Lean
scheduler claims, sa58a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 2c166f1a.

## Checkpoint · 2026-12-21 · V57 · Compare two ways to accept a batch

clients57c and linux57b passed for
frames, offers, latency, meter, limiter, window, edges, levels, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, dispatch. Mac and Linux timed
2ebe0331 separately in timeMac57a and timeLinux57a.
Frames.ready won every direct pair on both systems.
On the Mac the eight-domain medians were 0.115 ms
for acceptance and 0.132 ms for negated rejection.
The faster version had the smaller speedup.
Two domains gave the best acceptance median in the VM.

checkWorkloads7a also checked all nine remaining pairs
with the staged 0.7.0 driver on macOS. Each matched the
expected answers directly and at 1, 2, 4 and 8 domains.
These checks precede the per-revision measurements.

## Checkpoint · 2026-12-21 · V57 · Prove the meaning of a batch decision

Use the stopping bit to turn Iarray.exists and
Iarray.for_all into two instances of a checked search.
A stop supplies the first decisive position. A miss
explains the predicate at every position. Allow an
independent Boolean rule in OxCaml. Always replay
from the start before claiming a discrepancy.

decision-kernel57a needed a nested pair. b needed a
plan in the shared safety proof. c passed both
kernels. decide57a shadowed a marker. trace57b and
decide57b passed after the rename. decide-trial57a
distinguished reached errors and an unreachable
one. unit-decisions57b passed all 152 cases. Used
frame_sizes.ml because packets.ml was already taken.
frames-pack57a checked 43,131 answers, both wrong
Booleans, the replay limit, stale proofs and signatures.
reader-trial57a used a blank directory with Lean blocked.
objects57a and guide-makers57a passed. The latter checked
2,038 internal links.

introRender56 checked all 13 onboarding listings in
both reading modes and the EPUB (626 blocks) against the
site and VSIX. It checked the PDF commands too. reader56Type
exercised both setup paths, the policy and its links at
four sizes. Shorten the table headings for narrow screens
and name both arguments of disclosure in the lesson.

main57a and linux57a passed 163 application and three Lean
scheduler claims, sa57a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 44279bf3.

## Checkpoint · 2026-12-21 · V56 · Measure a lookup and walk through the vault

clients56c and linux56b passed for
offers, latency, limiter, window, edges, levels, arithmetic, ledger, station, panel, parallel, words, negative, optional, defaults, dispatch. Mac and Linux timed
68a62dc6 separately in timeMac56c and timeLinux56c.
The first two attempts overlapped a nightly process in
the VM. See review-timing56a and review-timing56b. Waited for the CPU
work to finish. One transfer was still active when the
Mac proof costs started. The nightly container exited
before Mac native timing. Near the end of Linux a new
process used about one guest CPU. inspectLookup56 compared object
hashes after rebuilding (Mac 95f34cb8, Linux 67b3aa4b).
Both use the same Iarray source, 9b6f9563.

The setup page offers a single copy of the TypeSec
compiler commands. Match both paths to the Guide. Use
the exact file name privacy.ml for native replay. See
simFixed7e.project. testSiteFix7t passed all 12 copy
buttons plus interrupted and damaged transfers. tsIntro7.py
checks 13 examples. testDirectPaths7 on Intel and
capSimRun7e on Apple Silicon passed the full demo, the
generated contract and both failure paths. The latter
also checked the release examples. capSim7pack matched
simPack7e (b1f8c18c). The Linux API passed vmRehearse7za
without access to host Python, opam or Git during proof
checks. The first harness assumed Git was absent.
linuxTrial7f ran the CLI with prebuilt local AnTT.
preflight7gArt verified the iCloud artwork.

Eight domains gave 4.42x and 4.48x direct on Mac. In the
VM, locate won all pairs through four domains. See
finalReview56 for the matching regenerated tables.

## Checkpoint · 2026-12-21 · V56 · TypeSec from an empty folder

The editor and CLI now teach the same search rule.
Use the product type in the source when translating a
match into an AnTT elimination. The untyped wrapper failed
in privacy7a. The explicit pair passed in b. Check a true
policy, an unsaved leak (V302), native replay (V110)
and recovery. Reopening and reinstalling keep user edits.
guiV65d and d2 needed to wait for the new active editor
and the lens provider. guiV65d3 passed on Capitola.
fullArm7d and fullIntel7d passed. packEditor017fixed
checked downloads, eleven copy buttons and the new VSIX.
guiIntel17fixed passed the policy and all eleven programs
with both checkers. The Intel GUI still logged a worker
exit on shutdown after the successful tests.

At 0f2f24a3, arithmetic and optional both failed in the
installed clients on Mac and Linux. See v56-original.
The native result printer lost the bool instantiation
for a free scalar. Preserve it for concrete replay only.
discardOrig56 reproduced the failure. replayCheck56d
pointed at a missing reader. e passed all 22 option tests
and three native V110 probes for None, an invalid index
and Some false. Repeat all installed checks before timing.

main56a and linux56a passed 163 application and three Lean
scheduler claims, sa56a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 88a78363.

## Checkpoint · 2026-12-21 · V56 · Return the item at the first hit

Use the same induction for Iarray.find_opt. Identify the
retrieved item by a checked read in the original buffer.
The first positions must agree. An observable mismatch
also needs distinct answers, even when two positions
hold equal values. Check both layers of a nested option.

found-kernel56a passed. find-opt56a rejected an optional
item. b passed all eight claims after preserving the
outer return type. found-trial56a and b checked duplicate
positions, two prices, None, Some None and Some (Some
true). unit-found56b passed all 144 tests. quotes56a,
objects56a and offers-pack56a passed. A hand proof went
stale after changing either test. The caller compared
27,447 answers. reader-trial56a used the wrong fixture
path. b ran the full chapter with Lean blocked.
guide-makers56a verified 2,015 internal links.

main56a and linux56a passed 163 application and three Lean
scheduler claims, sa56a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 60fd3970.

## Checkpoint · 2026-12-21 · V55 · Where the first match occurs

clients55c and linux55b passed for
latency, edges, ledger, window, negative, signal, optional, dispatch, station, probes, turnstile, parallel, words, levels, arithmetic, defaults, limiter. Mac and Linux timed
de864d50 separately in timeMac55b and timeLinux55b.
The Colima restart cut timeLinux55a short. Repeat
both trials against de864d50 on the 16-vCPU guest.
For early hits every multi-domain run lost to direct
execution. Full scans gained 5.67x on Mac at eight
domains and 2.91x in the guest at four. The earlier
Mac trial gave the same choice of direct or parallel
in each pair. Never combine their timings.

## Checkpoint · 2026-12-21 · Install Vox on two clean Mac switches

Run the CLI test from docs/start beside the installer
tests. It starts in a private home under a second checkout,
blocks host Python and proof tools and checks both the
counterexample and the repair. The installed application
must reproduce the two TypeSec mistakes, eleven native
outputs and 82 claims in both kernels with no axioms.

Intel and Apple Silicon compiled 5.4.0+ox from the pinned
repository in separate empty opam roots. On Intel both
assembler checksums matched. Both compilers kept their
original hashes when the setup script ran again. The
0.1.6 preview from 5f9db01 has the same bytes on each
architecture. Its command is still 0.6.0. On Intel,
fullIntel7c and intelGui16a exercised the new switch.
On Capitola, fullArm7c and guiV65c also checked a staged
V65 package in private CLI and editor homes. The public
downloads still need checks from the final release.

## Checkpoint · 2026-12-21 · Editor 0.1.6 · Keep the packaged driver

A preview built from later sources lived under an older
checkout. The same VSIX reported different command versions
in two directories. Its project rule test lost the parser
when the enclosing checkout rejected new manifest fields.
The file watcher was working. Keep it unchanged.

Use Python's isolated mode to distinguish the command in
the VSIX from the source and Dune development launchers.
The TypeSec exercise uses one extracted copy for the
reviewed diagnostics and both kernels. A first attempt
used two source roots and failed to reproduce V104.

On Capitola, candidate016Stage.path passed 16 JS and seven
Python tests, the Guide build input and both launch modes.
cliNested16 verified volume, V110, eleven examples, V104,
V103 and 82 claims under an enclosing decoy checkout. The
earlier installed launcher and settings were left alone.
guiIso68b ran the real editor on the same nested path as
the earlier failure. The saved project rule, pending rule,
veto and repair passed, followed by the full TypeSec demo,
proof source, rejected edits and a native-only rerun.
The later project feature remains outside 0.7.0.

## Checkpoint · 2026-12-21 · Editor 0.1.5 · Run TypeSec from VS Code

The release preview includes a Mac setup script, the two paths
through the Guide and a static download site built from a VSIX.
A single download supplies Python, the command and the checker
to both paths. The release builder compares their identities.
The CLI failure tests keep an existing launcher and user edits.
Apple Silicon bootstrapped 5.4.0+ox in an empty opam root and
ran a good contract, a counterexample and its repair. Intel
bootstrap is paused during the 16-core LeanOx work.

The editor runs pinned TypeSec 1.1.0 and Vermod sources with
the current Aurox. Compare the native examples independently
of the policy proof. Open the two actual bad edits and jump
to the source_hidden declaration. Use the same OxCaml library
path in Dune as in the proof command, even when the login
shell exports another opam switch. Bound the Docker setup
requests and allow interactive cancellation of the proof.

site7integrity checked 7 Python and 16 Node tests, the source
archive and the Guide. packEditor15a, gui15a and cliEditor15a
passed on Capitola. The real extension host checked all eleven
native replies, opened both diffs, inspected one of 82 AnTT
claims and reran just the vault without displaying the proof.
This is a preview. Release 0.7.0 and First Pair follow V65.

## Checkpoint · 2026-12-21 · V55 · Return the first match

Iarray.find_index visits the prefix in order. Prove
the first hit and rule out all earlier ones, or exclude
every hit. An optional first marker names the criterion
in ordinary OxCaml. Check a companion at one live
position and lift the argument to the whole search.

search-kernel55a needed matching clause arities. b passed
for both theorems. search-trial55a and latency-pack55a
found both directions of a threshold error, overflow
and a zero divisor. A disagreement beyond the first
match left an obligation open without a counterexample.
The client checked 27,447 searches and rejected stale
code and edited proofs. unit-search55b passed all 136
tests. reader-trial55a used a fresh directory and a
blocked Lean. objects55a checked both workloads.
guide-makers55a checked 1,994 internal links.

Separate work outside the release. next69.project
transform69b reused a capture directory. c needed two
test annotations. d passed six transform and 124
related unit cases. seatPackage69a's identity bug
accidentally made index polymorphic. b kept the int
annotation and verified all four intended witnesses,
840 pairs of batches per domain setting and the native
objects. objects69a exercised both benchmark workloads.
compare68e checks the later editor changes against the
stronger test of the generated definition.

main55a and linux55a passed 163 application and three Lean
scheduler claims, sa55a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input a3325406.

## Checkpoint · 2026-12-21 · VS Code · Recheck the definition

candidate014 rebuilt the exact VSIX on Capitola.
install014 verified all 17 extension files and the
manifest in the installed copy, then stopped on a bad
test assumption. The type of the declaration stays
the same when the implementation changes from > to >=.
verify014b compared the generated module bytes instead.
The new portable test requires equal statement types,
different code and a run of both kernels after the edit.
It also checks that a different startup call leads to a
different native object and the same proof module bytes.
Passed on compare014Intel, compare014Linux and compare014c.

Capitola tested both existing and bundled checkers.
Single bundled samples on the installed extension
in verify014b were 8.501 s fresh, 0.210 s unchanged,
0.770 s after editing a caller and 6.294 s on the changed
definition. Both checkers rejected 99 at input 101.
No settings changed and no forced window restart.

timedEditor14Mac and timedEditor14Linux ran separately.
Eight pairs each at f61ea412 and 683e5f7c.
The caller edit won all 16 pairs with median ratios
0.536 and 0.606. All other request ratios agreed to
within 1%. table014 matched each report table and
rejected six altered copies of each measurement file.
All 725 internal links checked.

Later experiment in next69.project. transform69a passed
the option, traversal and search tests and both kernels
for the seat index. Keep separate from the next release.

## Checkpoint · 2026-12-21 · VS Code · Recompile the changed caller

An unrelated initializer edit changed the native object
and left every generated term intact. trialSession68a
placed 63 to 64% of the edit time between kernels and the
final audit. This interval also includes local checks.
pilotReplay69a reduced the median edit time from 5.732 to
2.905 seconds in two busy pairs. proof69aSilicon dropped
from 6.260 seconds in bound68bSilicon to 0.797 seconds.

Bring the reuse work forward independently of the later
project rules. First compare the full build key as usual.
If only implementation sources differ, compile and compare
the exact generated files and requested claims. Check
the original log and every new statement with the same
policy. Only a successful local publication and audit can
populate the one-entry history in this live editor process.
Never persist the session entry or share it with CI.

first014a passed 22 Python tests and 13 extension tests.
fast014aIntel passed the isolated VS Code profile, including
the unsaved edit, cancellation and restart. The extension
host exited successfully before the system utility warning.
The same package 7fc4858f passed headless on Intel, Linux
and Apple Silicon. The comment edit took 0.802 seconds on
Capitola and the changed goal took 6.448. firstCost014
matched all objects and statements in a two-pair rehearsal.
The final VSIX also includes the updated documentation.

precheck7c omitted staged chapters and stopped on a
missing cross-reference. precheck7d added V53 to V65
before preparing the release copy. cross7d matched
the Intel and Linux VSIX b4da7e6e. bundle7dIntel,
bundle7dLinux and bundle7dSilicon passed on those
bytes. preflight014 also applied the eleven steps to
the new V54 baseline. Source, tools, Aurox and editor
matched the staged tree. No public release.

editor014bIntel also ran a new isolated VS Code profile.
It verified the changed initializer and completed all
assertions. A utility process warning followed the
successful extension host exit. The installed driver
in editor014bSilicon measured 8.587 s fresh, 0.232 s
on repeat, 0.787 s on an edit to the comment, 6.234 s
for the changed goal and 8.690 s after a restart.

Separate later project rules experiment under
staged68d.project. pilot68d missed the native reader.
pilot68e built it, then passed 33 driver and 15 Node
tests and two rounds of the six-request exercise.

Both platforms built the same VSIX, SHA-256
6fe3a33ed2902293502458a30e7c7e27150c96b6e3f7e452c4390b919f1ce4d5.
editor014bIntel, editor014bSilicon and editor014bLinux
passed with this exact package.

mainEditor14a and linuxEditor14a passed 163 application and three Lean
scheduler claims, saEditor14a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 35d65367.

## Checkpoint · 2026-12-21 · V54 · Compare the complete signal

clients54c and linux54b passed for
edges, heat, words, negative, limiter, window, defaults, exposure, parallel, teams, probes, rows, settings, first, optional, pools, meter. Mac and Linux timed
a393dfd9 separately in timeMac54a and timeLinux54a.
The two-domain pool finished ahead of fresh workers
in 23 of 24 pairs across both hosts. Each direct
reference won every multi-domain comparison. get54
matched allocations, inputs and statements. All six
report tests and 1,003 links passed.

## Checkpoint · 2026-12-21 · V54 · Compare each written answer

Reference.Filled checks the sequential replacement.
Reference.Slices ties disjoint writes to the reference.
AllSlices retains invalid settings before giving this
guarantee for accepted calls. Check a hand proof at one
slot and bind the direct plan in the conclusion.

rises54a checked all 34 claims without axioms.
unit-replace54a had two obsolete test expectations.
Check the reverse replacement as a supported case
and inspect the generated goal in the proper module.
unit-replace54c passed all 111 tests. trialRises54a
stopped on changing inputs. b confirmed four native
witnesses. firstDiff54a found a proof failure at slot 4
and a native difference at slot 0 in a different range.
edges-pack54a ran 1,152 schedules at each of four
capacities, checked the replay budget and rejected
both edits to a handwritten proof. objects54a matched
the two callers. reader-trial54a exercised the Guide
from a blank directory. guide-makers54a checked 1,969
links on top of the current V44 tree.

Future editor work in p68.project. unitRules68a passed
15 extension and 51 driver tests. selectGate68a checked a
library, its caller and changes to the manifest and a
private predicate. uiGate68a and vmGate68a exercised
the selected rule. unitRules68b passed the two added
path tests. bound68bIntel, bound68bSilicon and bound68bLinux
used ce2fda78. The editor, command and Linux tests passed.
The isolated Intel profile logged a utility process exit
after the extension host passed and exited normally.
There is no change to Capitola's installed extension.

### Earlier scratch trials

This is the record that previously accompanied the resume
section. Its temporary tool choices have been superseded.

p45 checks standard array traversals.
See reader-trial45a for the split lesson. p46 proves
agreement with a direct traversal. reader-trial46a passed
the chapter including a short handwritten proof. See
limiter-pack46a, objects46a and manual-pack46a.
guide-makers46a checked the listings and links.

The p47 sandbox now has a typed Iarray.fold_left reader
(compile47a) and an independent induction (fold-kernel47c).
a and b needed a typed pair and a nested tuple. c passed
both kernels without axioms. group47c, manual47b,
ledger-pack47b and reader-trial47a checked recurrence,
hand proof and ledger. An empty label hid the second
addition of [-1, min_int] in trial-fail47a. b fixed it.
objects47b lifted a stale two-domain driver limit.
guide-makers47b and unit-fold47f passed after staging the
diagnostic search to fix recursion in step-fault48a.

p48 accepts a scoped counter in a complete for loop,
with an optional transition rule shared by both forms.
See compile48e, iteration48b, step-fault48b and
gate-pack48a. 24,553 turnstile pairs passed. The weak
invariant allows 0 -> 2 at the second step, moved rejects
it at capacity 2 with [false, true]. gate-pack48b adds the
minimum. unit-counter48c passed 94 after correcting the
fixtures and distinguishing a prefix from an index.
objects48a, reader-trial48a and guide-makers48a passed.
p49 passed fill-kernel49d on both kernels after a
reserved word, an explicit unfolding step and a nested
pair. compile49b, copy49a, picture49a, faults49a,
film-pack49b (a missed its directory), reader-trial49a
and objects49a passed. 526,336 levels confirmed.
unit-fill49b passed 101 tests after correcting the name
of the property diagnostic. guide-makers49a passed
1,873 links. p50 passed predicates50a, names50a, mixed-names50a,
separate50a, desk50a, instances50a and sensor-fault50a.
unit-instances50a used p49. b needed a fixture index
annotation. c passed 165 tests. probe-pack50a hit V202
before V301. b isolated both, passed 39,858 probes.
reader-trial50a, objects50a and guide-makers50a passed.
p51 proves a direct map equal to a private fill. 169 tests,
4 automatic and 24 hand assisted claims on both kernels.
See reader-trial51a and guide-makers51a. p52 accepts disjoint
writes via Scheduler.map. 203 tests and words-pack52a,
objects52a, reader-trial52a and guide-makers52a passed.
guide-makers52b had the old GOAL text, c verified 1,935
links across the combined V44–52 preview. p53 tests
configurable ranges. See unit-config53a,b and
configured53a. heat53a found the outer checkout in the
working directory. b required the type of the threshold.
heat53c, heat-native53a, objects53a and reader-trial53a
passed. heat-pack53a checked an alias instead of the
stored goal. b passed and guide-makers53a verified 1,957
links. compile54a is ready for references in range fills.
errors44a reproduces the generated module error and
stages the diagnostic and regression test for V45.
rises54a verified 34 claims, including private
and parallel replacements. unit-replace54a still
expected a rejection and inspected an unfolded
goal in the wrong module. retest54b fixed the
former. trialRises54a caught changing sources.
trialRises54b confirmed four native witnesses.
unit-replace54c passed all 111 after checking the
actual manual goal. edges-pack54a, reader-trial54a, firstDiff54a
and objects54a passed. guide-makers54a checked 1,969
links. p55 from guide-makers54a studies first matches.
search-kernel55a needed the same arity in both
clauses. b passed for verify and correct. compile55a
and search55a passed all four claims. search-trial55a
reproduced two wrong first answers, an overflow
and a zero divisor. A different later match gave
an open proof with no fictitious failure. Nine unit
cases passed in unit-search55a.
unit-search55b passed 136 tests. latency-pack55a
verified all 27,447 native searches. reader-trial55a
and objects55a passed. guide-makers55a checked 1,994
links. compile56a and found-kernel56a are ready for
searches that return the element.
find-opt56a initially rejected optional cells. b proved
all eight claims after preserving nested results. Both
found-trial56a and b confirmed the distinction between
None, Some None and Some (Some true). quotes56a and
unit-found56b passed all five claims and 144 tests.
reader-trial56a used the wrong fixture path. b passed
with Lean blocked. offers-pack56a compared 27,447
answers and checked a companion proof. objects56a and
guide-makers56a passed. p57 starts from this preview.
decision-kernel57a needed a nested pair. b needed an
explicit plan in the shared selfCheck proof. c passed
both kernels. compile57a passed. decide57a shadowed a
marker. trace57b and decide57b passed after the rename.
decide-trial57a checked both wrong Booleans, the reached
division by zero and assertion, and an unreachable bad
callback. unit-decisions57a passed all 25 searches.
frames-pack57a checked 43,131 answers. reader-trial57a,
objects57a and guide-makers57a passed, including 2,038
links. unit-decisions57b passed 152 tests. p58 builds
on the combined preview. guard-kernel58a needed an
explicit type for a predicate. b passed. guard-simple58a
and guard58a proved an increment and a replacement
under a universal precondition.
guard-trial58a reproduced a wrap at max_int, an
overflow in a protected batch, a missing reading and
a different output. A guard on another array and an
existential guard failed. guard-demo58a, guard-manual58a
and objects58a passed. unit-universal58b passed 160.
counters-pack58a passed including 880 guarded batches
per capacity. reader-trial58a used the completed package
with Lean blocked. guide-makers58a checked 2,062 links.
p59 is based on that preview.
The first caller in try-call59a passed. try-public59a
accepted a signature with hidden helpers. try-exact59a
exposed a missing type for an indexed result applied
under Guard. Added Guard.at to p58 and p59. try-exact59b
passed eight claims with both kernels, including the
original reading at each position.
reader-trial58b, counters-pack58b and
unit-universal58c passed after the strengthening.
The installed test checks the exact promise on the
guarded traversal too. guide-makers58b passed all
2,062 links and four negative listing checks.
intake-pack59a compared 13,237 public calls and rejected
seven edits. reader-trial59a used the installed command
with Lean blocked. unit-entry59b passed 168 cases.
objects59a, guide-makers59a passed including 2,085
links. p60 starts from this preview.
compile60a, admit60a, admit-pair60a, admit-simple60a and
admit-branch60a passed, as did unit-admit60a. The second
task in objects60a may be a zero-allocation rejection.
Review the raw reading. Longer checks under p60 include
telemetry-pack60a and unit-admit60b.
alloc-probe60a confirmed an explicit zero on rejection.
objects60b and seven allocation tests passed.
unit-admit60b passed 173 tests. telemetry-pack60a used
an ambiguous type in one negative case. b passed. It
compared both calls to lists on 68 batches per capacity.
reader-trial60a and guide-makers60a passed including
2,107 links. p61 used that preview.
compile61a passed. ast61a ran outside the source tree.
ast61b identified the pool and data by binding. The
admit-pool61a and photos61a checks passed both kernels.
unit-guarded-pool61b passed 204 tests. photos-pack61a
compared 219 calls at each capacity and rejected six
unsafe edits. objects61a, reader-trial61a and
guide-makers61a passed, including 2,129 links.
p62 starts from this preview.
compile62a and ast62a kept the argument labels and
pool bindings in p62. The shell lost python3 during
a Homebrew change. All further Mac work uses local
uv CPython 3.15.0 first on PATH. unit-labels62b passed
22 checks. mixed-schedule60b found a Decision name
collision and label-call62b needed a nested tuple.
Retest in telemetry-pack60c, label-call62c, tickets62a.
telemetry-pack60c confirmed the fix, including the mixed
schedule. guide-makers61b passed.
label-call62c and tickets62a passed including both
labels, a pool and all setting errors. unit-labels62c
passed 209 tests. tickets-pack62a checked 1,247 calls
per capacity. reader-trial62a and objects62a passed.
guide-makers62a checked 2,152 links. p63 starts there.
compile63a, partial63a and partial63b passed in a
single executable with a named root and unchecked
initializer. unit-focus63a passed 15. Reserved the
develop benchmark for V49. p61 now uses oneframe.
Added pair checks. pairs61b and objects61c passed.
guide-makers61c and guide-makers62b rebuilt with the
new name. compile63b and objects63a passed.
unit-focus63b passed 117 checks. radio-pack63a looked
for the diagnostic envelope on a flat proof failure.
radio-pack63b passed, including 10,003 native calls,
an absolute initializer marker with a positive control,
a changed root with the same dependencies and four
rejections. reader-trial63a checked the new walkthrough.
guide-makers63a checked 2,171 links. p64 starts there.
compile64a passed. cinema64a needed an int annotation
on a local equality. cinema64b checked six claims in
the selected library and client and rejected a call to
an unchecked export. See p64. Exercise further after timing.
render49b.brew and render49b.versions failed after
Homebrew changes. Pin a local copy of First Pair's
locked tools under firstpair-pinned-49. Include its
bin, ghostscript/bin, groff/bin, pandoc/bin, poppler/bin,
typst/bin, uv/bin and the pinned CPython on PATH before
/usr/bin:/bin:/usr/sbin:/sbin. Standard verification passed.
library64a passed all seven cases. cinema-pack64a and
objects64a passed 66,355 calls and four rejections.
unit-cinema64a passed 155 tests. reader-trial64a
combined two draft scripts. b passed the four sources
including the omitted logger and link. guide-makers64a
passed 2,196 links. Draft p65 holds an expectations
reader. Next prioritize editor function selection.
Pause probes during timing.

main54a and linux54a passed 163 application and three Lean
scheduler claims, sa54a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input ec55d4c1.

## Checkpoint · 2026-12-21 · V53 · The cost of passing the settings

clients53c and linux53b passed for
heat, words, negative, exposure, parallel, settings, rows, teams, duals, pools, probes, meter, limiter, arithmetic, window, turnstile. Mac and Linux timed
4c3d1029 separately in timeMac53a and timeLinux53a.
Both runs verified the same six application claims
and 30 scheduler claims. At two and four domains the
paired ratios of fixed and configurable time stayed
within 1% of one on each host. The direct control won
every comparison with more than one domain.

In the V67 pilot, preRules67c passed 41 tests after
preparing the native inspector. rulesGate67b verified the
build output, the gate and offline report. reprice67a
kept the last complete selection when the fare changed.
receipt67a passed the two-round benchmark rehearsal.
These sources are under the path in p67.project.

## Checkpoint · 2026-12-21 · V53 · Follow the scheduler arguments

Each setting can come from a positive literal or the
corresponding labelled parameter. Erase just the labels
supplied and preserve all other argument numbers. Check
the order of failure, including empty arrays. Keep the
argument names in native replays. The initializer checks
jobs first and the range scheduler checks grain first.

unit-config53a passed 128 tests. unit-config53b passed
the extended slice group. configured53a checked a mixed
module. heat53a found the outer checkout. heat53b exposed
a polymorphic comparison. c checked an explicitly typed
limit and 36 claims. heat-native53a ran 896 schedules at
four capacities. objects53a matched the two measurements.
reader-trial53a reproduced all Guide steps without Lean.
heat-pack53a compared an authored proof against an
unfolded statement. Check Code.Goal_all and its exact
stored definition instead. heat-pack53b passed all
checks and guide-makers53a checked 1,957 internal links.

23b7cfb8 produced the same 0.1.3 VSIX b9dd3d3c on both
Macs. candidate013 used the isolated editor and the full
portable suite. install013b matched all 17 files. It
verified a fresh proof of limit and checked the saved
evidence using automatic and bundled checker settings.
Both sets of statements agree. No settings changed.
ui-i65c, guide-preview65c and prebook7b reconciled
the later work and previewed the release instructions.
These runs did not create a public tag or book edition.
cross7b independently packaged the rehearsal on Intel
and Linux. Both 0.7.0 archives have SHA256 prefix
691000252520d841. bundle7bIntel, bundle7bSilicon and
bundle7bLinux passed the complete portable suite.

main53a and linux53a passed 163 application and three Lean
scheduler claims, sa53a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 4f0fdb23.

## Checkpoint · 2026-12-21 · Check the setup before the first proof

Vox: Check Setup runs the same probes as vox doctor
--editor. Compile a fixed source to an object and
bytecode. Run a separate AnTT judgement through both
kernels with the normal negative controls. Avoid
touching the user's source or results.

An editor can ask for progress messages. Show which
tools are active and make the fast repeat visible.
Keep a check pending through the audit. Never accept a
message combining progress with a proof. Keep the
original protocol for clients that request one reply.

setup-driver7a ran with the image, rejected a nonlocal
Docker socket and used a local container. setupguiIntel7a
and setupgui7a exercised the command before opening a file.
phase-build7a passed 18 Python and 13 extension tests.
phases7aIntel, phases7aLinux and phases7aSilicon used the
same 0bc5581d preview. Both Macs ran the actual editor in
an isolated profile, including cancel and retry.
The Mac host sometimes logged a utility process exit on
shutdown after a successful extension host exit. All
editor test assertions and the profile marker passed.
smoke013a and b compared five checks from the 0.1.3 driver using
the original protocol. The final b9dd3d3c also
runs all five setup tests in the regular proof suite.
ui-i65b reconciled these changes through V65 in isolation.

The release-shaped pilot b9dd3d3c matched the separate
preview build byte for byte. gui013b ran 18 tests and
the full editor exercise. vmcheck013b tested the same
VSIX with only the OxCaml switch and assembler on PATH
alongside Node and the system tools.

mainEditor13a and linuxEditor13a passed 163 application and three Lean
scheduler claims, saEditor13a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input b6925590.

## Checkpoint · 2026-12-21 · V52 · Measure the cost of disjoint writes

clients52c and linux52b passed for
words, negative, exposure, turnstile, ledger, limiter, window, parallel, pools, sensors, settings, meter, rows, defaults, teams, probes, contracts. Mac and Linux timed
690450d7 separately in timeMac52a and timeLinux52a.
The direct map beat both parallel variants in every
pair at two, four and eight domains on both systems.
At two, the range workers beat the initializer in 12
of 12 pairs per host. Each range version allocated
16,464 bytes more at that setting.

Archived the inactive V22 to V42 scratch outputs,
checked all 42 paths and the archive digest and kept
sources in place. See archiveVox22to42a and
retiredVox22to42a. Proof records are restorable.

## Checkpoint · 2026-12-21 · V52 · Disjoint writes in a parallel fill

Check an actual Scheduler.map and both ends of the loop.
Require one local array and one store per branch. Publish
exact native objects with an extra scheduler unit only when
used. The proof carries the direct result theorem through
every permitted interleaving. It assumes well-behaved loops,
completion and independent writes to distinct indices.

unit-slices52b passed 203 tests. words-pack52a ran 2,119
arrays at each of four capacities and a fresh batch with an
AnTT proof. reader-trial52a repeated the Guide commands
with Lean disabled, including an extra iteration, a missing
store and a wrong answer at the second character. objects52a
confirmed the 34 statements and both benchmark entry points.

The compiler-only path now builds Scheduler after Parallel.
The integration rehearsal wordsUI52a compared all fourteen
files with Dune and interpreted the interfaces, then proved
and reused a selection of mark on the staged V64 reader.
Keep the reader's order and include only the needed files
in each client's evidence.

expectPortable65a rejected a checked direct map because an
excluded worker imported Parallel. Keep whole-object native
dependencies in linkRuntime, separately from the claims.
The first two selections52 runs needed Dune's explicit root
and the opt-in reader. selections52c passed 17 tests and
three selection replays, then linked and ran an unselected
range call in an ordinary program. selectRuntime52a ran 2,
26 and 32 claims for the three functions with the same 14
files for linking. ui-i65a rehearsed the integration.

render51b-old-tools stopped when the First Pair lock
changed. The current /usr/local tools matched the new
lock. The rerun kept all three cover files identical to
the iCloud sources.

main52a and linux52a passed 163 application and three Lean
scheduler claims, sa52a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 6b2a7220.

## Checkpoint · 2026-12-21 · V51 · What the copy costs

clients51c and linux51b passed for
negative, probes, exposure, turnstile, ledger, window, limiter, defaults, optional, arithmetic, contracts, rows, parallel, signal. Mac and Linux timed
b1ba84c1 separately in timeMac51a and timeLinux51a.
The direct map halved allocation to 2,097,160 bytes.
The loop won all twelve Mac pairs with a median time
ratio of 0.765 and an instruction ratio of 0.893.
Linux split evenly (1.002). The pool lost every pair.
The portable editor rehearsal also covered a direct
selection and a parallel selection from the same file.
See stageBundle65a and selections52c before promoting
the V52 link and scope fix.

## Checkpoint · 2026-12-21 · V51 · Replace a private loop

Let a checked immutable traversal name a reference. Share
the predicate with parallel comparisons. Derive pointwise
agreement using the original's Direct.Verified, which is
also part of Fill.Verified. Include parallel rules only
when needed. Check that each traversal has a proof.

against51a, distinct51, objects51a and reader-trial51a
checked a camera and photo negatives. The first comparison
fixtures picked the wrong runtime. unit-reference51b used
direct fixtures. The hand proof for a Boolean reference
needed the bound on its ignored input and a nested pair.
manual51c passed. The incorrect negative returned 254 for
a white second pixel and the replay found exactly that
difference at index 1 with [0, -1].
unit-reference51c passed 169 and negative-pack51b ran
192 replacements per domain count. guide-makers51a
checked 1,912 links.

Capitola pulled 350a448 and built the portable VSIX
e7cf292c byte for byte. install012 updated the installed
editor to 0.1.2. installedBoth confirmed identical
statements and no axioms with the preexisting local
checker and with the supplied image. No SSH proof host
was used. Existing settings are unchanged.

main51a and linux51a passed 163 application and three Lean
scheduler claims, sa51a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 77e4ca3d.

## Checkpoint · 2026-12-21 · Carry the checker in the VSIX

The release VSIX needs an OxCaml switch and a local Docker
engine. AnTT is the existing pair, 61008ed2 and 388fc89b,
with library 37b0de2f. Portable3test fixed tmpfs permissions
for UID 10001 after adding executable BusyBox links and
libresolv. The image 9eed10cb uses one Linux x86-64 layer.
Its Debian sources are 01659881. See debInfo2, extraDeb1,
debArchives1, muslDeb, getFullVoxRuntimes, portable3proof
and recreatePortable. The last reproduced all five assets.
Keep the files in portable-vox/bundle for VOX_BUNDLE_DIR.
Never check the binaries into Git or rebuild Rattle.

The direct reader compiles the modules together. Across
five alternating pairs readerTimeB measured medians of
1.698 versus 3.033 s with two jobs and 1.696 versus 1.783
with eight on the Intel Mac. The first serial file build
lost at eight jobs in readerTimeA. compareWrapper1–4
found the build path in the annotations. The comparison
now requires byte equality of all nine files, the same
typed report as Dune and a UTF-8 round trip. See unitBare1.
bare1 and bare2 hid other tools. Two kernels checked
limit, press and the author's law_next without axioms.

mainBare1 verified 230cd9a3 using the image. linuxBare1
verified d1c78dc9 using native tools. Both passed 163
AnTT checks and three separate Lean checks. saBare1
passed 101 library claims, daa055b7. No AnTT axioms.
vxBare1 checked all of panel.ml while expecting only
press. vxBare2 selected press and checked both examples.
portableDownload1 reproduced VSIX e7cf292c and rejected
a changed archive. offlineProof1 allowed local reuse
without a Docker daemon and refused both a remote
endpoint and evidence with a corrupted image.

guiBare1 and guiBareB passed clean VS Code profiles on
Intel and Apple Silicon. The latter measured 9.264 s for
the first proof and 0.252 s for a repeat. The same build
passed the headless Linux client in linuxVmI inside
Ubuntu 24.04 using a relocated switch without Dune,
Findlib or opam. The private test tree on the VM is
/home/alexy.guest/vox-test.KZq288Dm. Earlier linuxVmA–H
located libatomic, runtime-launch-info, ld.conf and seq.

## Checkpoint · 2026-12-21 · Reuse the editor reader and overlap controls

mainEditor1 and linuxEditor1 passed 163 AnTT and three
Lean checks. saEditor1 passed 101 AnTT checks in the
installed library. Neither AnTT result had any axioms.
The same VSIX 8ee14edc ran in the two desktop profiles.
On Apple Silicon, candidate011 took 8.80 s cold, 0.46 s
unchanged and 0.74 s to reject the unsaved error.
The headless edited proof took 6.01 s. Native medians
for the control group improved 7%, 10% and 19% with
two, four and eight jobs. See nativeControls2, overlap5
on the editor host, workerUnit2 and controltest2.
A failed control still fails the entire check. Both
platforms keep the two kernel results and empty axiom list.

## Checkpoint · 2026-12-21 · Bring the VS Code checks into Vox

Merge the selected-function interface and editor after
the V50 paired report. ui-suite2 checked and replayed
ce042670 and ui-focus5 used that exact inspector. Both
hosts ran the packaged editor. The V50 Guide needed the
matching simdjson and simdutf libraries added to the
private First Pair pin. The system installation is unchanged.

## Checkpoint · 2026-12-21 · Run the VSIX on ARM and Intel

The two desktop hosts verified the selected limit, opened
Code.antt, rejected 101 on line 12 after an unsaved edit,
and reused the proof after a repair. The saved file
stayed unchanged. Check extension5 and ui-build4.
ui-suite2 checked and replayed ce042670 (0eda4ced inputs).
An extra unit test picked up an obsolete development
inspector. ui-focus5 ran all 16 selection tests and five
editor tests on the matching build. focused4 passed the
same selection tests on ARM. A temporary query can exclude
a declaration containing modular arithmetic. A permanent
selection still checks every proof annotation.

## Checkpoint · 2026-12-21 · Keep Dune with the compiler chosen for a check

extension3 exposed an unavailable optional Python XML
library. Use the platform plist reader for the test host.
extension4 identified the inherited OCaml 5.5.1 switch
prefix. Align only the Vox process on a prefix mismatch
and preserve external packages. The previous shell proof
used an environment without the inherited prefix.

## Checkpoint · 2026-12-21 · Surface tool failures in the editor

extension1 and extension2 loaded the ARM extension.
The latter reached the parser but did not expose the
checker's error. bare-ui1 passed both kernels from the
very same archive. Preserve the driver code and error
text and read the installed VS Code binary name from the
app metadata to get test output on both versions.

## Checkpoint · 2026-12-21 · Verify the visible function in VS Code

ui-build3 passed five tests and inspected the archive.
ui-host3 and ui-host4 checked limit and opened the proof,
then exposed a focus change in the neighbouring pane.
Resolve CodeLens actions by URI and version. ui-suite1
passed the 163 application and three scheduler claims, then
correctly refused V301 after the doctor and tool discovery
changed during the run. Repeat with frozen driver files.

## Checkpoint · 2026-12-21 · Temporary function checks

Move the selection reader ahead of the examples for
the editor. Compare the typed interface and body.
Keep the source complete. Include a temporary name in
each proof and the build key. ui-pilot1 selected the
outer checkout. ui-pilot2 exercised replay, a failing
limit, a library, a client and a private array.
ui-outline1 passed the three parser and transport
tests. Only the explicit user setting can enable SSH.

## Checkpoint · 2026-12-21 · V50 · How many readings arrive

clients50c and linux50b passed for
probes, exposure, turnstile, ledger, window, limiter, defaults, optional, arithmetic, contracts, rows, parallel, signal. Mac and Linux timed
d9ea4c7e separately in timeMac50a and timeLinux50a.
At four domains the complete input won all twelve
pairs on both systems. With 43,691 present readings
the direct run won eight pairs on the Mac and every
pair in the guest. The Mac build series includes
competition from another build. The four-worker
repeat won all ten pairs on each machine.

## Checkpoint · 2026-12-21 · V50 · Write a predicate once

Check a predicate's full type by one directional
substitution. Use the result in the visible template
and the exact kernel statement. Resolve the guard on
a call from the actual types. Reserve separate internal
names for the option constructors in machine modules.

predicates50a, names50a, mixed-names50a, desk50a,
instances50a and separate50a passed both kernels. This
covers nested options, shared names with data equations,
a checked array result, a fold step and a precondition
whose arity differs from that of its function.
unit-instances50a ran in the V49 checkout. b correctly
rejected a fixture's unconstrained index. c passed 165.

probe-pack50a caught a real typing error before checking
the attribute. b isolates both and passes 39,858 native
cases. reader-trial50a checked the whole lesson without
Lean. objects50a ran both workloads through eight domains.

main50a and linux50a passed 163 application and three Lean
scheduler claims, sa50a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input eb02a250.

## Checkpoint · 2026-12-21 · V49 · Two ways to publish an image

clients49c and linux49b passed for
exposure, turnstile, ledger, window, limiter, defaults, optional, arithmetic, contracts, rows, parallel, signal. Mac and Linux timed
724c88d6 separately in timeMac49a and timeLinux49a.
Both versions check the same position predicate.
The loop won eleven direct pairs on the Mac. At eight
domains the map took all twelve pairs on each host
and allocated 2,117,712 bytes against 4,208,720 for
the loop. Mac speedups 4.55× and 3.39×. The guest
medians were lowest at four domains for both.
Six table checks passed. See EXPOSURE.md.

## Checkpoint · 2026-12-21 · V49 · Filling a private array

Read the private binding and every store by compiler
identity. Reuse the forward loop reader. Prove a run
exists and that every run satisfying the store rule
preserves earlier results, updates its own address and
leaves later addresses untouched. All initial values
are covered. Charge both arrays to diagnostic replay.

fill-kernel49a used a reserved word. b needed unfolding
and a nested pair. c passed. d generalized the filler.
compile49b, copy49a, picture49a and faults49a checked
the typed lowering and both kernels. film-pack49a missed
a directory. b reproduced black becoming white, a dim
white pixel, a bad index and a missing calibration.
526,336 pixels and a Boolean hand proof passed.

unit-fill49b passed 101 after correcting an expected
property diagnostic. reader-trial49a ran the chapter
with Lean disabled. objects49a checked 262,144 pixels
per version at all native capacities.

main49a and linux49a passed 163 application and three Lean
scheduler claims, sa49a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 73911133.

## Checkpoint · 2026-12-21 · V48 · Compare the counter and fold

clients48c and linux48b passed for
turnstile, ledger, window, limiter, defaults, optional, arithmetic, contracts, rows, parallel, signal. Mac and Linux timed
ce7ab510 separately in timeMac48a and timeLinux48a.
The two implementations allocated the same amount
at every capacity. At eight domains on the Mac the
loop and fold reached 5.63× and 5.59×. On Linux the
fold won all paired rounds directly and at four.
The updated pages passed 926 links.
The system Python path changed during a Homebrew
update after timing. Later tests use local uv CPython
3.15.0 at ~/.local/share/uv/python/
cpython-3.15.0-macos-x86_64-none/bin.

## Checkpoint · 2026-12-21 · V48 · A private counter

Capture an ordinary private reference and a complete
forward loop. Prove its interval in Interval.Valid,
including zero visits. Use the fold theorem for the
state and result. Constrain each transition in either
form with a public step predicate. Iteration.WithSteps
uses the actual old value and the actual computed result.

step-fault48a exceeded Python's recursion limit during
witness search. Staging the search fixed this. b and
gate-pack48b reproduced an admission of two people when
capacity is two and the events are [false, true]. The
invariant alone accepts the wrong answer. The step rule
rejects it. Reproduced overflow at both signed limits.

unit-counter48c passed 94 tests. a used a reserved name,
an ambiguous array type and the wrong code for a duplicate
attribute. b looked for an index on a prefix failure.
objects48a ran both implementations over 1,048,576
events. gate-pack48b passed 24,553 pairs. reader-trial48a
ran the lesson from the standalone package without Lean.

main48a and linux48a passed 163 application and three Lean
scheduler claims, sa48a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 6c1ae8da.

## Checkpoint · 2026-12-21 · V47 · Parallelize across accounts

clients47c and linux47b passed for
ledger, window, limiter, defaults, optional, arithmetic, contracts, rows, parallel, signal. Mac and Linux timed
d37103e3 separately in timeMac47a and timeLinux47a.
For 1,024 accounts of 1,024 entries, eight domains
on the Mac scored 4.97× and 5.69×. Linux peaked at
four with 2.44× and 2.54×. Both workloads allocated
8,200 bytes directly and 22,608 at eight domains.
All paired runs matched the independent results.
The book source passed 914 internal links.

## Checkpoint · 2026-12-21 · V47 · Prove a fold by induction

Preserve the typed Iarray.fold_left and lower its real
seed, length and step to a recurrence on checked programs.
Use predicate transformers to establish the invariant on
each prefix. Prove the result on the execution at the
actual length. Allow a private invariant in a public
function. Keep the caller's obligations in the interface.

The diagnostic repeats the fold from its actual seed on
short inputs. An early version missed the overflow on
[-1, min_int] because two hypothetical facts had empty
names. trial-fail47b confirmed it at the second visit and
kept a weak invariant separate. unit-fold47f passed 83
tests after explicit fixture types and isolating a failing
call inside the loop. Stage the search by prefix to
avoid recursing through several nested proof branches. group47c checked the last-value rule.
manual47b filled all three parts of an identity proof.

ledger-pack47b and reader-trial47a passed the installed
examples, including 4,682 counts and 23,410 balances.
objects47a inherited a two-domain cap. b exercised all
capacities and both workloads.

main47a and linux47a passed 163 application and three Lean
scheduler claims, sa47a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 7c715634.

## Checkpoint · 2026-12-21 · V46 · Choose the schedule for each calculation

clients46c and linux46b passed for
limiter, window, defaults, meter, rows, signal, panel, parallel, programs, settings, optional, pools. Mac and Linux timed
3d886eb9 separately in timeMac46a and timeLinux46a.
The direct limiter beat every run with two or more
domains on both hosts. On the Mac four and eight
domains won all twelve rounds on the audit at a
paired 1.08×. Both lost in the guest. The four-worker
repeat build took 0.904 and 0.871 s. See LIMITER.md.

## Checkpoint · 2026-12-21 · V46 · Prove agreement with an existing loop

Resolve a direct reference in the typed tree. Equate
lengths and require a successful parallel result equal
to the direct computation at every position. Check the
paired interface, bounds, schedule, types and guard.
The comparison is present in the proof and absent at
run time. A separate test of the intended behavior is
still valuable.

reader-trial46a replayed the entire chapter with Lean
blocked. A weak range condition let 0 stand for 1.
Comparison found it on a single element and also found
Some 0 where the audit should have returned None. Native
replay checked both. A hand proof for a Boolean worker
went stale after the original function changed. Installed
tests checked 84 pairs and 1,344 batches per capacity.
guide-makers46a checked the listings and the links.

main46a and linux46a passed 163 application and three Lean
scheduler claims, sa46a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input ff6d62d1.

## Checkpoint · 2026-12-21 · V45 · Select the window before reading the source

clients45c and linux45b passed for
window, signal, rows, defaults, parallel, dispatch, station, levels, meter. Mac and Linux timed
200d6860 separately in timeMac45a and timeLinux45a.
All twelve rounds favored the direct initializer over
the direct map and pooled batch on both systems. For
262,144 readings with 100,000 kept, its medians were
2.481 ms on the Mac and 2.171 ms in the guest. Four
workers rebuilt in 0.981 and 0.948 seconds. See WINDOW.md.

## Checkpoint · 2026-12-21 · V45 · Check the direct traversal first

Read Iarray.init, map and mapi in the typed tree. Preserve
the array identity, captured parameters, position, value
and actual callback. Direct.Verified supplies the length,
an answer at each position and its proof. The standard
library traversal is trusted. Keep this assumption
in build, model and project receipts. Direct clients do
not import a scheduler or link Aurox. In the mixed module the earlier
seven statements are unchanged.

reader-trial45a ran the Guide from a standalone package
with Lean blocked. The two native clients and both fault
replays passed. Dropping the count check originally found
an overflow at a length near 70 trillion. Minimize replay
elements after rational feasibility, retaining a checked
integer witness. The native reproduction now needs one
element. The test checks every output against a reverse
walk on 72 inputs with 1,152 pooled windows per capacity.

errors44a reopened the earlier rows failure. A rejected
Vox support module now gives V501 with the actual AnTT
location before a skipped dependent proof can blame the
user. A genuine hole still gives V302 and proof_paint.
Both paths refused to publish evidence.

main45a and linux45a passed 163 application and three Lean
scheduler claims, sa45a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input daf75804.

## Checkpoint · 2026-12-21 · V44 · One array per completed batch

clients44e and linux44f passed for
rows, meter, optional, parallel, pools, teams, duals, settings, defaults, signal, first, timers. Mac and Linux timed
01e2bf30 separately in timeMac44g and timeLinux44g.
Against 039e5a2e the new runtime won all 720 pairs
at two, four and eight domains. Eight-domain paint
allocated 4.006 MiB per batch, down from 8.006.
A direct loop still won on Linux.

controlMac44a reproduced the direct float slowdown.
layoutMac44a built both programs, b changed the
order, c also placed the comparison routine. Time
ratios were 1.089, 0.913 and 0.999. The relink
experiment used exactly the same objects per side.
layoutMac44d repeated it from source. Keep this
control separate from the ordinary build.

## Checkpoint · 2026-12-21 · V44 · One report per failing worker

Both installed groups passed on e2ee7dc4. In timeMac44a
and timeLinux44a the two-table design saved allocations
on integers but lost three Linux clients at eight domains.
The paired medians were 1.213 for paint, 1.099 for ticks,
1.093 for fetch. Boxed values and floats regressed too.
See table44 and slots-{mac,linux}.json in the lab.

Compare bulk copies and error representations before
committing to the next design. pilotBulkGuest44a and
pilotBulkMac44a tested six versions for six paired rounds.
Per-worker minima with one shared value array took 0.219
and 0.399 times the old dense-failure time on Mac and Linux.
Use explicit index comparisons in both reductions so neither
relies on encounter order. Check this version against V43.

The first success allocates the table under the batch mutex.
Each worker gets it once. A failing worker reports at most
once after its final claim. No per-result wrapper, table of
errors or lazy operation remains. Single-domain init stays
unchanged. The source reader uses Protocol throughout.

The proof relates every reduction tree containing the same
indexed exceptions to a sequential scan, including empty
trees and arbitrary seeds at failed positions. The limit
and actual exception are part of the argument. minPolicy44c
rejected 31 source edits and changes to storage, comparison
and visibility. It checked 4 slot claims, 12 with init and
24 with the pool. The first integration exposed a definition
collision with Reports. Use FailureTree instead. Native tests
include all failures, a final failure and bitwise floats.

main44d and sa44d passed. linux44d failed in the installed
rows lesson after the full repository checks. badRows44a
and badRowsMac44a confirmed that the public observation
depended on the private failure tree, blocking elaboration
of the scheduler inside a client. Expose the datatype as
for Slot. goodRows44b found the actual goal and then proved
the automatic version on both kernels.

main44h and linux44h passed 163 application and three Lean
scheduler claims, sa44h 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 333a42d4.

## Checkpoint · 2026-12-21 · V44 · Allocate the exception table on demand

Avoid an extra result block on each integer success in
Parallel.init. A worker stores an evaluated value or writes
an exception at the same index in a separate table. Each
failing worker obtains the table at most once, under a
per-batch lock. A successful batch never forces the table.

Slots.antt checks reading both outcomes and rejects a lost
exception. The typed reader checks the lock, the two scopes,
the two stores and the gather. Add the Lazy and mutex
contracts to the assumptions. Keep the single-domain path.

once-policy44b rejected 21 source changes. once-reader44b
exercised immediate values, floats, options, exception
values, still-lazy results and pool reuse. probe-once44a
found unchanged contracts and interface bytes for both
client modules. The new native comparison checks every
position and the first error before reporting timings.

timedPilot44a varied five representations across eight
workloads and four domain counts. The selected one took
0.842 times the time of the original at eight domains
for a pooled integer array and 0.800 for dense failures.
Floats took 1.228 times as long at four domains. Inspect
the other result types before drawing a conclusion.

main44a and linux44a passed 163 application and three Lean
scheduler claims, sa44a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 824fda32.

## Checkpoint · 2026-12-21 · V43 · Choose a default for the right reason

clients43c and linux43b passed for
defaults, optional, meter, signal, panel, rows, parallel. Mac and Linux timed
a16d03b7 separately in timeMac43a and timeLinux43a.
The defaults and branches pairs allocated identical bytes
at each setting. At eight jobs 8,395,000 bytes, directly
2,097,240. No win with two or more workers. Median paired
direct cost 1.029 and 1.020 times a match.

The separate releasePDF6 replay of the public 0.6.0 Guide
passed both job counts at 045e9bfb. Both rebuilt archives
matched public bytes. Checked all four assets. Replayed
83a20b5c, standalone 0bb02c96 and receipt 6ce85b67.

## Checkpoint · 2026-12-21 · V43 · Check both arguments of Option.value

Expand the four standard Option helpers for integer options in
the typed reader. Preserve the label, callee identity and one
evaluation of each strict operand. The two match branches of
Option.get return the payload or require a proof of impossibility.
A failed extraction has its own diagnostic even when a callback
can report an explicit error.

In p43 a table read raised Invalid_argument with Some 7 already
present. A wrapped default returned 7. A match on the same value
avoided the read. Both kernels checked the guard, the guarded
callee and the common result contract for two workers.

main43a and linux43a passed 163 application and three Lean
scheduler claims, sa43a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input de0ae5cd.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Deliver the announcement

The 0.6.0-8cfd4b textpack from 8cfd4bd was rebuilt byte
for byte after 966056d and delivered via deliver6.
cloudBlog6 confirmed the Guide, PDF and textpack uploads.
Keep the article unpublished. The installed tests use
release6-fixed on Mac and release6d.project on Linux.
Use only the Vox container for AnTT.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Package the announcement

Built the versioned 0.6.0-8cfd4b textpack from clean,
pushed source 8cfd4bd. Verified the exact Markdown after
replacing the headboard link with its portable path.
Checked the original image, domain, slug, tags, excerpt,
source commit and portable digest in info.json. The ZIP
has exactly three entries and passes its integrity check.
SHA-256 of the pack is
1fc730c2263afe4b38a68982158c550df5bb8efb52c183af7f1617509190f6d4.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Write the announcement

Replaced the 0.4.0 draft with “Vox 0.6.0 and the pixel
that jumped a row”. The original headboard matches the
iCloud artwork. All 18 destinations resolved against the
tagged sources, the Rattle checkout and the live Guide.

story6live checked the post with Lean blocked, using the
public Aurox download. The wrong implementation printed
0 0 1 1 1 2 2 2. The repaired version printed
0 0 0 1 1 1 2 2. The first mistake reproduced on two
pixels and a width of one. Allowing zero width failed on
one pixel. The manuscript is for the author's textpack.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Deliver the Guide

Published v0.6.0 on GitHub at 045e9bfb after checking
both archives against both release receipts. Downloaded
all four assets again and compared them to the originals.
notes6 ran the public instructions with Lean blocked.
The workbook reported direct claims for 161 of 201
functions, 137 generated proofs, ten handwritten proofs
and 24 additional laws.

First Pair 9988d2f published a 246-page Guide. All 487
examples survived into the EPUB, the continuous reader
and the chapter reader. Both iCloud files finished
uploading. All 108 public responses matched, including
the 95 chapters. The PDF contains 350 destinations, 350
outline entries and 304 source links pinned to the tag.

The browser exercises passed from 320 to 1280 pixels.
lesson6 and extraReaders6 ran the public HTML with the
downloaded command. They checked client builds, native
mistakes and repairs with Lean disabled. See FIRSTPAIR.md
for the edition history and the two release checks.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Replay on macOS and Linux

Checked a540378d from clean GitHub clones. Both hosts
ran the introductory Guide and all 34 installed suites.
A single-file edit in the workbook rebuilt three out of
44 modules. Both hosts then reused all 44.

The Mac and Linux each checked 163 AnTT claims without
axioms and three Lean scheduler facts at one and eight
jobs. A fresh unpacked build at eight jobs replayed 101
standalone claims. Both vault comparisons matched 1,412
replies. The Mac also ran the TypeSec 1.1.0 policy tests.

Receipts 95ce95a8 and 0782a327 describe the same
source 9d1013d5. Both produced the same Aurox and proof
archives. The verifier rejected changes to either file,
to the receipt bytes and source, and to SHA256SUMS.
See VOX_BENCHMARKS.md for checksums and pool counts.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Preserve the name on a worker proof

release6a and release6b stopped on the same installed
parallel test in fdbdf89f. A parallel proof template wrote
the scheduler term where the proof name was required. Vox
rejected its own template with V301 before the hole could
reach AnTT. The name is now independent of the scheduler
term. The statement, result rule and worker proof are
unchanged.

regression6-red failed three ways before the fix. After it,
regression6-green passed all 71 checks, including unguarded,
guarded and pooled workers. The row exercise also submits
a generated template for a real guarded worker. Check the
reported goal and location on the missing proof.

Before the fix the Guide preview preserved 487 blocks
throughout and the PDF had 246 pages. previewLessons6
ran the tutorials with Lean blocked. Repeat the relevant
checks on the release and the published files.

## Checkpoint · 2026-12-21 · Vox 0.6.0 · Every Pixel in Its Place

The 215 plan checks through V42 passed. Signal measurements
at 6c734a0b cut the proof file by 75% and median paired time
by 13% on both hosts. Direct loops won the single-division
and single-increment measurements. The release starts with
a local assertion, then connects the answer at each position
to the worker's input. The row test counts columns without
using division.

Preview 6b04db75 preserved 486 examples in all three
formats. The actual candidate adds the assertion exercise
to the row chapter. Reordered the six parts of the project
index by chapter and checked the set of 34 distinct links.
Rewrapped the introductory interface for a narrow screen.
art6release matched both covers and the original headboard.
The previous public edition is preserved in published-guide5.
V43 is the next milestone.

## Checkpoint · 2026-12-21 · V42 · Reuse a named bound in a fresh proof

clients42c and linux42b passed for
signal, levels, rows, panel, inbox, first. Mac and Linux timed
6c734a0b separately in timeMac42a and timeLinux42a.
Replaying six pairs per host with only the proof generator
changed cut Code.antt from 843,075 to 209,430 bytes. Median
paired time fell by 13.5% on Mac and 13.1% in the guest.
Same statement and object on each host. Direct execution
beat multiple domains. See NEIGHBORS.md.

## Checkpoint · 2026-12-21 · V42 · Use the standard integer helpers

Follow the compiler's identifiers for min, max, abs,
succ and pred. Bind both operands and check even the one
that is not selected. Catch invalid reads and abs min_int.
Reuse the named bounds of a callee for tail calls to
reduce the size of the arithmetic proofs.

main42a and linux42a passed 163 application and three Lean
scheduler claims, sa42a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 702ee551.

## Checkpoint · 2026-12-21 · V41 · Keep ordinary assertions enabled

clients41c and linux41b passed for
levels, rows, meter, contracts. Mac and Linux timed
3a852359 separately in timeMac41a and timeLinux41a.
Level and complement allocated exactly as much at each
capacity. Paired eight-domain time ratios 0.998 on Mac and
0.987 on Linux. Direct execution won against multiple
domains. The timing includes the reference check.

## Checkpoint · 2026-12-21 · V41 · Start from an ordinary assertion

Check that each reached assertion evaluates safely and
holds at its own location. Prove a terminal assert false
unreachable. A range test on a brightness level accepts
the identity. A stronger check exposes the missing
complement without a proof attribute or a companion.

main41a and linux41a passed 163 application and three Lean
scheduler claims, sa41a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 10e4a0ad.

## Checkpoint · 2026-12-21 · V40 · Measure a division per pixel

clients40c and linux40b passed for
rows, panel, pixels, arithmetic. Mac and Linux timed
13962a9d separately in timeMac40a and timeLinux40a.
A width of 641 left 616 pixels on the final row. A direct
loop beat multiple domains in all 144 comparisons. ROWS.md
distinguishes elapsed time from CPU, memory and instructions
and limits the Rattle comparison to the row-number rule.

## Checkpoint · 2026-12-21 · V40 · Check the row of every pixel

Prove signed division by a positive integer and retain
the worker precondition in the proof of each result.
Port Rattle's row numbering rule to immutable output. A
separate loop counts columns without division to check
both numbering and painting, including a short last row.

main40a and linux40a passed 163 application and three Lean
scheduler claims, sa40a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 94e84c51.

## Checkpoint · 2026-12-21 · V39 · Compare workers with one result rule

clients39c and linux39b passed for
panel, meter, quotas, pools. Mac and Linux timed
cd42d1f6 separately in timeMac39a and timeLinux39a.
At four and eight domains the pool beat fresh workers in
48 of 48 pairs, with higher peak memory at eight. Direct
won all 144 pairs against multiple domains. PANEL.md
distinguishes checking the proof from timing the worker.

## Checkpoint · 2026-12-21 · V39 · Require a result at each index

Accept [@@vox.ensures_each p] on a worker or its interface.
Apply p to the inputs, position and result. Keep scheduling
arguments separate. A safe lookup of the wrong panel
reading now has a native counterexample.

main39a and linux39a passed 163 application and three Lean
scheduler claims, sa39a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 5a4d2afb.

## Checkpoint · 2026-12-21 · V38 · Check the guard and measure the batch

clients38c and linux38b passed for
meter, optional, shift, settings. Mac and Linux timed
75b36209 separately in timeMac38a and timeLinux38a.
Both installations passed the new option boundaries too.
Direct updates and lookups won all 144 comparisons with
multiple domains. The slot array and its successful result
wrappers cost 6 MiB extra. Keep that cost visible in METER.md.

## Checkpoint · 2026-12-21 · V38 · Distinguish the two option models

The installed optional example had two stale expectations.
Both hosts got V301 for an identity on nested data with no
claim. V29 allows integer fields in data. A law about the
outer constructor passed. An array read of a nested option
remains unsupported. V38 permits a final wildcard. Check
an overflow, a guarded increment and a misplaced wildcard
separately. probeOpt38 and probeOpt38fix cover the old and
new controls, including a native replay. Checker unchanged.

## Checkpoint · 2026-12-21 · V38 · Catch overflow in a guard

Carry facts through failed guards on integer options.
Check the reached test even when the selected branch
returns an ordinary value. Share a final wildcard in AnTT.
The meter reproduces overflow in both guard and body.

main38a and linux38a passed 163 application and three Lean
scheduler claims, sa38a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 037a5ac1.

## Checkpoint · 2026-12-21 · V37 · When stopping early wins

clients37c and linux37b passed for
shift, parcel, inbox, columns. Mac and Linux timed
007bd797 separately in timeMac37a and timeLinux37a.
Stopping at the first match skipped 171,136 slots and
saved 3,302,976 bytes per batch in all modes on both hosts.
It beat collection in 120 pairs. Eight Mac domains gave
3.82× for early exit, 5.22× for collection. The busy
guest favored direct search. See GUARDS.md.

## Checkpoint · 2026-12-21 · V37 · Check calls made by a guard

Resolve a pure match guard in the same scope as its arm.
Keep the first bindings and pass control to the next arm
after a failed guard. Check preconditions on reachable calls.
Prove that the search can stop at its first eligible job.

main37a and linux37a passed 163 application and three Lean
scheduler claims, sa37a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 3fa9ddba.

## Checkpoint · 2026-12-21 · V36 · Measure both stamping paths

clients36c and linux36b passed for
parcel, data, album, inbox. Mac and Linux timed
79d3a8b3 separately in timeMac36a and timeLinux36a.
Keeping every existing parcel saved exactly 6 MiB across
262,144 items. Eight domains gave 5.10× for that batch on
Mac but lost to direct in the busy guest. The native client
checks the addresses. Vox checks the list operation.

## Checkpoint · 2026-12-21 · V36 · Stamp the first address

Use the compiler's bindings for alternatives and aliases in
a pure match. Preserve the leftmost choice when both match.
Prove which address wins and that stamping keeps it.
Continue to check strict descent on recursive calls.

main36a and linux36a passed 163 application and three Lean
scheduler claims, sa36a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 7c26498b.

## Checkpoint · 2026-12-21 · V35 · Compare the revised toolchain checks

clients35f passed the four installed clients on the Mac.
linux35e ran the workbook. groupMac35 and groupLinux35
checked 07bd6f1 against b75b5087, evidence 3795890b and
36abea74. Four cold pairs per host all favored grouping.
The CPU ratios were 0.879 and 0.792. Peak memory in offline
verification fell in all twelve fixed pairs per host.
The guest load varied. TOOLCHAIN.md records that caveat
and links to the slower intermediate version in INPUTS.md.

## Checkpoint · 2026-12-21 · V35 · Group the compiler inputs before reading them

The first streaming trial at 54a4836 reduced peak memory
in all 24 fixed pairs but slowed Linux cold checks in every
round. Preserve the raw measurements in INPUTS.md. In
digestLinux35, eight concurrent groups of compiler files
each matched 1,021 individual digests. Independent 64 KiB
reads took 8.001 to 8.654 s against 4.253 to 4.534 s when
using one private MiB per group. group35a matched every
digest with one, four and eight workers. Reuse one private
buffer across a worker's group of files. Keep checking the
actual content of every file before publishing a proof.

main35e and linux35e passed 163 application and three Lean
scheduler claims, sa35e 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 8eb4a230.

## Checkpoint · 2026-12-21 · V35 · Read the driver inputs one file at a time

Keep every per-entry read and the exact logical path map.
Compute the content identity with a private buffer, including
a final short read. Test empty files, short reads, changes
with identical timestamps and the match with a full snapshot.
Compare consecutive changes to the 44-target workbook with
the original inputs and identities still checked.

main35c and linux35c passed 163 application and three Lean
scheduler claims, sa35c 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 56ac8e6b.

## Checkpoint · 2026-12-21 · V35 · Measure preparation and audit reuse

clients35c and linux35b passed for
workbook, teams, station, first. Mac and Linux timed
b75b5087 separately in timeMac35a and timeLinux35a.
trace34ref and trace35current counted the cold builds. A
single compiler reader replaced 44, a single scheduler build
replaced 17 and both kernels still ran on all 44 targets.
Mac and guest cold ratios were 0.826 and 0.868. The guest
repeat ratio was 0.244 with one worker for the saved records.
Time and memory for the offline verifier were noisier.
verify35mac repeated that comparison on two fixed stores.
drive35a and drive35b isolated the cost of hashing the input
tree 45 times. In drive35pilot, private buffer reuse reduced
peak memory in all twelve Mac pairs. No change to the files
read or the digest, matching proof and native identities.

## Checkpoint · 2026-12-20 · V35 · Prepare the reader once per invocation

Prepare the reader once when proofs are needed and the
scheduler library on first use. Recheck the private tool
contents, isolate the objects for each consumer and keep
proofs and dependency audits separate. A fully warm project
needs no reader. Keep a single audit worker when the entire
project is already checked. Every proof record still gets
its own audit.

The earlier two-job trace34a on the isolated workbook saw
44 reader builds (276.4 summed seconds), 17 scheduler builds
(55.5) and 44 paired kernel runs (211.8) over 384.74 s wall.
At most 331.9 worker-seconds of preparation could go away,
even before charging for the copies we have to keep. The
trace34ref replay of 5f812684 repeated all three counts.
Evidence 3795890b matches timeMac34a.

main35a and linux35a passed 163 application and three Lean
scheduler claims, sa35a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 5b783839.

## Checkpoint · 2026-12-20 · V34 · Recheck a project after an edit

clients34c and linux34b passed for
workbook, inbox, pixels, circuit. Mac and Linux timed
5f812684 separately in timeMac34a and timeLinux34a.
A proof comment rebuilt three targets. Four isolated rounds
per system measured full, reused, offline and edited checks.
The Linux repeat median, 20.172 s, was close to the edit.
surveyMac34 and surveyLinux34 passed, then auditMac34 and
auditLinux34 held eight tool jobs fixed and changed just
the warm project thread count on the same 44 keys. Linux
took 20.764 and 20.400 s for eight versus 5.066 and 5.037
for one. About 475k versus 11k voluntary context switches.
On Mac the same test took 4.619 and 4.444 s for eight,
4.456 and 4.483 for one. These were exploratory runs, kept
out of WORKBOOK.md. Recheck the one-thread path for full
reuse in the interleaved V35 trials.

## Checkpoint · 2026-12-20 · V34 · See which functions have a direct claim

Add vox check . --summary and its single-file form. Count
each function once and separate generated claims, explicit
proofs and additional laws. List the remaining helpers. Link
a native greenhouse controller against 44 Guide targets.

main34a and linux34a passed 163 application and three Lean
scheduler claims, sa34a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 0402057a.

## Checkpoint · 2026-12-20 · V33 · Read a truncated row

clients33c and linux33b passed for
pixels, bounds, arithmetic, inventory, settings, pools. Mac and Linux timed
1e8fc864 separately in timeMac33a and timeLinux33a.
Two requests for pixel 65,535 had correct offsets but no
blue value. Other valid pixels gave 131,070 present values.
Their Some blocks account for all but 48 bytes of the
extra allocation in the direct job. See PIXELS.md.

## Checkpoint · 2026-12-20 · V33 · Find the blue channel

Prove signed multiplication by a literal with checked
doublings and additions. Check the original argument even
at zero. An independent sum identifies a wrong channel
inside the bounds. Record overflow at the multiplication.

main33a and linux33a passed 163 application and three Lean
scheduler claims, sa33a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 8b98e834.

## Checkpoint · 2026-12-20 · V32 · Share untouched bins

clients32c and linux32b passed for
inventory, quotas, dispatch, settings. Mac and Linux timed
a46a7cf3 separately in timeMac32a and timeLinux32a.
Records over Booleans cost 3,145,600 bytes, exactly 32 bytes
for each of 98,300 changes. The direct loop beat every
multidomain call for each task. BINS.md records both scans.

## Checkpoint · 2026-12-20 · V32 · Read the same bin twice

Relate fields at equal indices in an immutable array. Keep
observations of different positions and buffers separate.
Reconstruct bad arrays for the native probe. Protect locked
bins while checking the stock change.

main32a and linux32a passed 163 application and three Lean
scheduler claims, sa32a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 9e6e46ae.

## Checkpoint · 2026-12-20 · V31 · One record per reservation

clients31c and linux31b passed for
quotas, bands, contracts, records. Mac and Linux timed
7f728158 separately in timeMac31a and timeLinux31a.
The two workers use the same reservation. Checking it in
the worker saved 8 MiB for 262,144 openings. Keeping and
scanning the records cost 5.60 times as much time in direct
runs on Mac and 4.87 times as much in the guest.

## Checkpoint · 2026-12-20 · V31 · Reserve a slot

Build and update records in a worker and check each integer
field. Evaluate the base and every initializer, including a
discarded one. Exercise a missed update and an overflow. A
separate law protects a paused quota.

main31a and linux31a passed 163 application and three Lean
scheduler claims, sa31a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input d7ae5f42.

## Checkpoint · 2026-12-20 · V30 · Measure two uses of an interval

clients30c and linux30b passed for
bands, sensors, records. Mac and Linux timed
66c167eb separately in timeMac30a and timeLinux30a.
Mac and guest allocated exactly the same bytes to return the
new counters or an array of checks at each capacity. The two
direct loops won every multidomain pair. See BANDS.md.

## Checkpoint · 2026-12-20 · V30 · Read bounds from an immutable record

Use the compiler's field identities to follow both endpoints
of an interval. The strict upper comparison licenses a safe
increment. A separate law detects a common mistake in the
specification and the worker for inactive intervals.

main30a and linux30a passed 163 application and three Lean
scheduler claims, sa30a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 6b651b31.

## Checkpoint · 2026-12-20 · V29 · Measure the corrected readings

clients29c and linux29b passed for
sensors, settings, teams, timers. Mac and Linux timed
6378ae53 separately in timeMac29a and timeLinux29a.
Half the batch needed a new reading. Keeping 131,072 of
them cost 3 MiB more at every capacity, just the size of
those records. Every direct run beat the two, four and
eight domain versions of the same job on both systems.

## Checkpoint · 2026-12-20 · V29 · Keep the station with each reading

Use a signed model for immutable integer fields. Split the
proof of correction by sign. A nonnegative result alone
allows replacing every reading with zero. A second proof
covers all valid values and the station identifier. The
tests distinguish both mistakes.

main29a and linux29a passed 163 application and three Lean
scheduler claims, sa29a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input ff57af10.

## Checkpoint · 2026-12-20 · Vox 0.5.0 · Publish the Guide and replay the lookup

gh5checked confirmed the tag at c0be1166. downloads5 matched
all four assets to the verified draft. notes5 ran the three
checks from a clean public clone. lesson5 ran the safety,
native failure, corrected rule and reuse with the downloaded
package and the snippets in the public reader. No Lean.

First Pair f16d0a1 fixes the XMP type after merging the cover.
The regression failed before the change, then seven Python
tests and the publishing fixtures passed. pdfAudit5 confirmed
the 187 pages, destinations and text were unchanged. The
full book in 8a7b589 preserves 375 examples in 68 chapters.
liveReader5b verified all 81 downloads, chapter files and
artwork, separating the chapter folder from the cover file.
local5review and public5review passed at four widths each.
cloud5 confirmed both versioned books uploaded. runtime5
located Aurox 0.5.0 for each host.

## Checkpoint · 2026-12-20 · Vox 0.5.0 · Confirm the two release archives

release5a and release5c passed the Guide, all 21 installed
example suites, serial and parallel replay and packaged
driver. The Linux retry used a clean Git clone because the
Guide needs the revision for links. The Mac's separate vault
run found a default TypeSec 1.0.0. release5d passed with the
1.1.0 test prefix against the same evidence e6bdceea, then
rechecked the policy and native agents. Both vault runs
matched 1,412 replies and the audits.

receipt5A confirmed source d37a1793. The Mac and Linux
receipt identifiers were 33c69eac and 68794b50. Both
archives matched byte for byte. negative5 rejected both
changed archives, two receipt edits and altered checksums.

## Checkpoint · 2026-12-20 · Vox 0.5.0 · Check the Callers

Update the Guide, package, design, release notes and README
for 0.5.0. Group 21 examples by the question a programmer is
trying to answer. A reader can diagnose a wrong product ID
before installing AnTT and then check the repair with both
kernels. The two replay records will use a common verifier.
art5release passed for both covers and the headboard.

## Checkpoint · 2026-12-20 · V28 · One proof, two grains

clients28c and linux28b passed for
settings, teams, duals, pools, first. Mac and Linux timed
6caf0c15 separately in timeMac28a and timeLinux28a.
At two, four and eight domains a grain of 256 beat one
in all 72 pairs. Direct and inline were faster still.
The build, native comparisons and exercise now complete
all 145 checks through V28.

## Checkpoint · 2026-12-20 · V28 · Pass jobs and grain at the call

The compiler resolves labelled scheduling arguments. Keep
the worker's data and the schedule separate, including for
a result condition. Reproduce the first invalid argument in
the same order as the library. Both fresh and retained
workers passed 270 positive and 378 invalid combinations at
each capacity.

main28a and linux28a passed 163 application and three Lean
scheduler claims, sa28a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 7a09379a.

## Checkpoint · 2026-12-20 · V27 · Measure both callers of one library

clients27c and linux27b passed for
teams, records, duals, dispatch. Mac and Linux timed
2c2931a5 separately in timeMac27a and timeLinux27a.
At eight on the Mac, paired speedups over direct execution
were 2.65 and 3.53. Prefer four domains in the Linux guest.
Both clients allocated the same bytes. Returning the lists
raised peak memory. art27c passed against iCloud with the
previously checked hashes and confirmed all three uploads.

## Checkpoint · 2026-12-20 · V27 · Use a verified data library

The worker maps a function from the selected provider. Resolve
the type through the imported signature. Bring the provider's
own proofs into the check and keep a single native object per
unit. The two-module test checked 34 claims and exercised
2,265 teams and 36,195 badges at each capacity.

main27a and linux27a passed 163 application and three Lean
scheduler claims, sa27a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input b8b2b26f.

## Checkpoint · 2026-12-20 · V26 · Compare keeping plans with checking them in place

clients26c and linux26b passed for
duals, pools, data, inbox. Mac and Linux timed
da8eadaf separately in timeMac26a and timeLinux26a.
Eight domains sped up the two operations by 3.04 and
4.73 times on the Mac. Four gave 2.00 and 3.29 times
on Linux. The allocation profiles matched at every
capacity. Returning trees increased peak memory.

## Checkpoint · 2026-12-20 · V26 · Apply a proof at each position

A parallel data worker can call a verified operation on one
element. Carry the argument identity and the scalar claim
into the scheduler check. A hand proof at the same type can
replace the automatic compatibility proof. The round-trip
law rejected a lost message label. The installation checked
53,646 plans and 119,618 positions at each capacity.

main26a and linux26a passed 163 application and three Lean
scheduler claims, sa26a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input ae857e2d.

## Checkpoint · 2026-12-20 · V25 · Compare fresh and retained workers

clients25c and linux25b passed for
pools, parallel, station. Mac and Linux timed
ecfd3981 separately in timeMac25a and timeLinux25a.
Over both exercises and machines the pool finished first in
143 of 144 pairs above one domain. The direct loop still
won every such comparison. Twelve rounds for each schedule
after ten rounds of builds. Same checked and direct objects.

## Checkpoint · 2026-12-20 · V25 · A caller-owned worker pool

Keep the coordinator's first argument as a pool. Resolve the
actual handle at the parallel call. Include the mailbox and
restart theorems and record which coordinator assumptions
the client must meet. The same proofs apply to entry points
that borrow the pool. A changed worker fails that proof.
The guest ran 56 comparisons, 16 ordered errors and eight
successful recoveries at each capacity.

main25a and linux25a passed 163 application and three Lean
scheduler claims, sa25a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 47e87107.

## Checkpoint · 2026-12-20 · V24 · When one subtraction is too little work

clients24c and linux24b passed for
timers, inbox, station, records. Mac and Linux timed
c6d8794f separately in timeMac24a and timeLinux24a.
All 340 observations passed the paired checks. Even the
slowest direct loop beat every multi-domain trial on the
same host and operation. Direct allocation was 2 MiB for
262,144 results. At eight domains it was 8.004 MiB. The Guide
and benchmarks/programs/MIXED.md explain the extra slots,
each successful result and the ordered pass.

## Checkpoint · 2026-12-20 · V24 · One unit for jobs and timers

Resolve references, calls and contract names before selecting
the model. Keep independent definitions together in one AnTT
namespace. Both kinds of goal draw from one case budget.
Reject calls between a recursive data function and a machine
function. Check the diagnostic against the same mixed object.
The installed timers exercise rejected an unguarded step, a
bad state transition, a cross-call and an incorrect law. The
hand proof of terminal passed alongside all five machine goals.

The launcher instructions now distinguish the executable on
PATH from the driver found in an enclosing checkout. story6a
exposed the difference. story6c ran outside that tree and
reproduced a wrong pixel despite a true assertion. The fix
passed with Lean blocked. This is still an isolated example.

main24a and linux24a passed 163 application and three Lean
scheduler claims, sa24a 101 standalone claims. Both vault
comparisons passed. Mac and standalone input 3259d041.

## Checkpoint · 2026-12-20 · V23 · Two ways to collect the messages

All sixteen installed groups passed in clients23c and
linux23b. timeMac23a and timeLinux23a ran separately on
84abc8f, input 99355602. All 340 observations passed the
paired checks. Six reporting tests passed. The two clients
allocated identical bytes at every capacity. At eight domains
on Mac the suffix reader finished first in all twelve pairs.
At the fastest Linux capacity each client won six pairs.
See benchmarks/programs/DOMAINS.md for the full protocol.
The Guide explains what stays in the native code.

## Checkpoint · 2026-12-20 · V23 · Preconditions on direct calls

A typed data signature now defines when a function can be
called. Check the precondition of every reached call even when
the result goes unused. Guard the caller's return condition
with its own precondition. The native probe found the discarded
call on the empty inbox. Reversing a disjunction was rejected.
A named total helper lets the checked input travel through a
callback. Recursive calls and the handwritten law passed.

main23a and linux23a checked 163 application claims plus three
Lean scheduler facts, sa23a the 101 standalone claims. TypeSec
and the vault passed. The Linux installation exercised 29,524
short queues, one with 1,024 elements and twelve offline edits.
The 317 examples in the local V22 Guide matched after rendering
and all reader links resolved.

## Checkpoint · 2026-12-20 · V22 · Compare the two columns

clients22c and linux22b passed the installed set of fifteen
on both hosts. The length predicate found a short column.
The reconstruction law exposed a different error that preserved
both lengths. The independent proof passed with zero automatic
cases. Each host exercised 21,845 short tables and 1,024 rows.
The lookup exercise on main has its own installation check.

timeMac22a and timeLinux22a measured source 61e839a separately,
input 616e308a. Paired table checks passed. Each round used
the same object for both clients. Omitting reconstruction
saves 48 bytes per row. Eight domains gave the shortest
medians on the Mac, four in the Linux guest. See the linked
data, tests and replay commands in the benchmark report.
The draft Guide includes this comparison.

The public 0.4.0 PDF commands finished cleanly in the separate
checkout after publication. Release and checksum comparisons
passed, including cmp against both fresh archives. The tagged
release and announcement are unchanged.

## Checkpoint · 2026-12-20 · A two-file path into verification

Start with a wrong but safe lookup. Add one predicate in
OxCaml and a request in its signature. Vox found the wrong
answer while constructing the obligation. Both kernels
checked the repair. The small witness is a literal array and the
diagnostic offers an explicit native replay. Check the
repaired result and reuse the audited proof. No authored
AnTT. Keep program behavior, concrete counterexamples and
cost to the programmer at the front of the design.

The installed first exercise passed with Lean blocked on
Mac and Linux. Both application runs checked 163 claims with
no axioms and full replay added the three scheduler comparisons.
Standalone passed 101 library claims. Evidence d60d4f5e,
ed2d44b2 and 48f6e6b3 respectively. The early test reproduced
the mistake with neither a container nor AnTT, then returned
a clean diagnostic and proof=false on the repair. The Guide
includes both files verbatim. All 1,110 internal references
in the edited documents resolved. The public 0.4.0 book and
announcement stay pinned.

## Checkpoint · 2026-12-20 · V22 · State a result condition on data

Resolve the named condition in the effective interface, including
the order, identity, full type and visibility of the predicate.
Use one expression for the generated goal and the optional replay
on the native result. Preserve the result condition in a project
report and in the offline audit. The length proof for split uses
two structural cases. The separate law recovers every row and
catches an exchange of two keys that preserves the lengths.

Mac main22a and Linux linux22a checked the full project with both
AnTT kernels and Lean, then verified the saved evidence and TypeSec
1.1.0 vault. sa22a checked all 101 claims with the unpacked driver.
Private and polymorphic examples passed in priv22a and edge22a.
The installed Linux example checked the hand replacement, rejected
a wrong length and a wrong association, detected a stale predicate
and ran 21,845 short tables and a 1,024-row input. Finish with
all installed clients and paired timings on both hosts.

## Checkpoint · 2026-12-20 · Publish A Module of Your Own

GitHub identified v0.4.0 at 0ad1c29d as latest on Dec 20 at
23:07 UTC. All four public files downloaded anonymously matched
the audited bytes. First Pair published the complete Guide from
that revision in 35bc886. PDF and EPUB matched both stable routes,
the catalog's stored assets and the iCloud copies. The Mac confirmed
upload completion for both books and the author's textpack.

The continuous reader had lost the return link. First Pair used to
detect the name in the book's own CSS. Its reader now looks for
the actual anchor. A regression failed before 18ec0b3, then passed
with all first-party tests. The 54 HTML files each got one link
even after two passes. reader4fixed.log verified 65 public resources
and 11 anchor destinations. published4fixed.log covered desktop,
tablet and both phone sizes in light and dark themes. Both shelves
and the book card passed shelves4fixed.log. See FIRSTPAIR.md.

The published tarball installed in a temporary prefix. The commands
from the PDF checked out the tag, ran the native frequency counter
and both TypeSec agents against 1.1.0. The unpublished post passed
all 15 links and the original image and payload checks. Its code
with the published CLI reproduced V110 at zero, 41 becoming 42,
the stronger law and a three-case draft without invoking Lean.

## Checkpoint · 2026-12-20 · Reproduce Vox 0.4.0 on both systems

Clean builds at 3bd9f245 finished all 14 installed suites,
the full one- and eight-job replays and the unpacked library
at eight jobs. Offline verification and the TypeSec 1.1.0 vault
passed on both systems. The Mac used a temporary TypeSec prefix,
also checked the TypeSec agents, examples and Guide source.
Both hosts reproduced the 429-input capture and both archives.
The surviving views stayed stable after 1,024 and 8,192 commits.
A separate standalone check at two jobs passed 2,048 commits with
Lean, leanchecker and lake blocked.

The two receipts are under benchmarks/0.4.0. Each host checked
163 AnTT application claims including all 101 Aurox claims, plus
three Lean facts for the full project. The archive audit checked
the statements, pinned revision and empty AnTT axiom sets, and
counted 32 application and 18 library rejection files. The
download verifier accepted the original files and refused five
deliberate changes to the archives, checksums and receipt.
See [replay details](VOX_BENCHMARKS.md#replaying-the-040-downloads)
for hashes. All 289 internal links in the modified documents passed.

## Checkpoint · 2026-12-20 · Compare snapshots at different capacities

All 14 installed suites and both full proof checks passed in
each clone of f1942be5. Both comparisons then failed. Each
serial test reported 1,024 commits by a single writer. Each
parallel test reported 8,192 by eight writers. This was the
only difference between the compared probes. Each old view
stayed stable. The test deliberately performs 1,024 updates
per writer.

Apply the existing reviewed Snapshot check before comparing
the result. Keep the original line alongside pool activity in
each run record. The archived-replay validator independently
checks the totals. Both sets of saved observations now match.
A wrong writer count, one lost update or an unstable view still
fails. See oldProbes4.log and oldProbes4linux.log. Add tests at
capacities 1, 2, 8 and 16 including unrelated changes. The
reviewed contract and proof inputs are unchanged. Start from
new captures because the verifier and tests changed.

## Checkpoint · 2026-12-20 · Read the instructions from the PDF

Compared five groups of shell commands in the typeset PDF against
the source, including the checksum loop and both TypeSec commands.
Cloned the public TypeSec v1.1.0 tag at 7bfeef2. Installed Aurox
0.4.0 under a temporary prefix. Dune selected the enclosing project
when the two checkouts were nested in the test tree. In a clean
parent directory the commands ran without edits. Documented the
starting directory before the clone.

Reader writes failed, the public listing showed one stub and the
search found B regardless of the new internal A. Internal search
returned A. All three worker strategies agreed. The TypeSec tests
passed. The temporary checkout and its log are in reader4.root
and pdf4TypeSecB.log under dev-v8.

## Checkpoint · 2026-12-20 · Tablet chapter links

The First Pair library link obscured the counter heading
when following its anchor on a 768 px tablet. The fixed
control overlapped text between 641 and 960 px in the eight
widths tested. Give it space in the document when both margins
are too narrow. overlay4 compared the shipped reader style
with this change at 320 through 1,280 px. Include the release
link in the opening chapter so the browser edition also tells
the reader which version to use.

stage4inputs checked all 429 captured release inputs and
the archive made from the installed distribution. macOS and
Linux produced an identical 2,233,754 byte archive. Adding
the new reader files left the archive unchanged.

## Checkpoint · 2026-12-20 · Read the Guide on a phone

r4guide at b76f45b9 passed 294 example comparisons in each
of the three readers, cover checks, PDF layout and version
validation. The merged PDF has 205 destinations. Moving 76
links inside the book converted 79 clickable rectangles.
The annotation count stayed at 656. In the browser, the link
from the first question opened chapter 4. Run inspect4b with
the chapter path ending in a slash.

The dark preference used to give gold links on white paper.
Set both foreground and background for the reading page, links,
tables, code and callouts. In inspect4d on the isolated reader,
link and code contrast was at least 6.21 in light mode and
7.43 in dark mode. Both diagrams fit at 320, 390 and 1280 px.
The copyable text for all examples matched, including a shell
option that wrapped as one word at 320 px. Retest the public
pages on deployment.

## Checkpoint · 2026-12-20 · Keep the Guide navigable offline

The clean handoff bde02767 delivered the 0.4.0 announcement
textpack to ~/icloud/blogs. Its SHA-256 matched the Git copy.
Foundation reported uploaded with no error or conflict. The
author will publish it. The original headboard remains in place.

In render21b the Guide had 294 examples but 76 links to
sections of the same book opened GitHub. Preserve those as local
links in all readers. In reader4test the trial EPUB and HTML
readers resolved all 46 distinct targets. The first command
looked for the opening link in chapter 2. It is in chapter 1.
Check code samples in order, including the EPUB reading order
from the spine. Negative controls rejected a changed program,
an omitted example, a missing chapter and a missing target.

## Checkpoint · 2026-12-20 · Vox 0.4.0 announcement textpack

The Omnighost textpack version 0.4.0-d03a54 records source
d03a54e61720da4bc03e0c032b561f325f2c3e49. Recomputed the
payload SHA-256 from its exact Markdown, original headboard,
publishing fields and Git version. It matched. The three
members passed unzip -t. The stable archive has SHA-256
bce65cc5eaf704f516f36947e781e50d43a3a4b357efa2e4407dbeaa816d36ae.
Deliver the clean pushed handoff to iCloud for author publication.

## Checkpoint · 2026-12-20 · The verified counter that stood still

The unpublished announcement now covers Vox 0.4.0, a stationary
counter, the missing progress rule and the law that lets us remove
the intermediate list. Keep the original headboard. Its iCloud
copy matched. The clean, pushed source preflight passed before
editing the canonical post.

In blog4trial the installed driver proved two weak claims.
The executable printed 41 becomes 41. Adding the third rule
produced V110 at zero, reproduced by the native caller. The
repair checked and printed 41 becomes 42. The checkout
checked the pipeline law, displayed all callback requirements
and drafted three album cases. Lean, leanchecker and Lake were
blocked. The final challenge in blog4limitb failed exactly at
max_int. The earlier test expected a JSON number for that
input. Vox preserves large integers as decimal strings.

## Checkpoint · 2026-12-20 · Vox 0.4.0 · A Module of Your Own

The candidate includes V8 through V21, plus the 0.3.0 baseline.
Give the standalone reader and the checkout one version. Use
the release compiler for file checks, optional proof companions
and an audited project. Repeat the new counter exercise from the
package. Returning 41 at 41 preserved both original theorems.
The missing movement rule detected the mistake with V110 on
zero and --run confirmed it. Restoring the increment satisfies
the new rule. rc4trial and rc4trialb passed. The package test
also replayed the hand term in ANTT.md with Lean blocked.

Both covers show chiefscientist.org. The artwork matches the
three originals. Use the installed release tests and both archive
replays on macOS and Linux before tagging. Keep the 0.4.0
announcement separate from the live blog. The new versioned
textpack is for the author's publication.

## Checkpoint · 2026-12-20 · V21 · One pass over the readings

All 110 checks through V21 passed. The 14 example suites on
macOS and Linux exercised the installed package, including a
bad permutation and a captured constant shared by two modules.
TypeSec passed on macOS. At 8292bb42 both hosts compared the
checked program with direct compilation. They removed 6,250,496
allocated bytes per batch by composing the maps. The Mac's
single pass took a median 0.732 ms with eight domains. The
Linux guest shared the CPUs with another workload. Save the
[340 observations](benchmarks/programs/FUSION.md) with that
limitation. See timeMac21a, timeLinux21a, get21 and tables21
under _build/verified_oxcaml/dev-v8. The six reporting tests
and docs/book/prepare.py passed.

## Checkpoint · 2026-12-20 · V21 · Callbacks and proof drafts

Read pure unary functions and their closures. Keep assumptions
about callers visible through offline inspection. Prove the
length property by induction and the full result of replacing
two traversals by one in law_once. Show data cases with
vox model --goal f --split and require an actual term in each.
Share binary numeral definitions across machine imports.

main21a and linux21a passed the canonical checks with 163
AnTT claims, no AnTT axioms, both controls on request selection
and three Lean scheduler facts. Both hosts passed offline and
vault checks. sa21a passed with 101 standalone claims.
linux21a in /home/vox/vox-v9.5JZmQzog passed 29,524 short
lists and length 1,024 with both defaults. draft21a completed
both drafts. album21a rejected open cases and accepted the
completed installed proof. radix21a passed the shared literal
test. V20 ended at cf9a9d36 with a 141-page local Guide and
all 85 sources matched in the EPUB and both HTML layouts.

## Checkpoint · 2026-12-20 · V20 · The same induction at two depths

All thirteen installed examples passed on both hosts at
6e26b6ff, with three concurrent checks per system. clients20c
also ran TypeSec 1.1.0. linux20b verified the archive against
the evidence from linux20a. All live runs used the private
Vox container and the existing tools at Rattle 3237c149.

See benchmarks/programs/INDUCTION.md. timeMac20a and
timeLinux20a ran separately. Six report tests passed and
the 340 observations agreed with a separate calculation.
Both layouts won all twelve comparisons with the direct
loop at two, four and eight domains. The two eight-domain
medians differed by 0.008 ms on Mac and 0.045 ms on Linux.
496 internal links and Guide preparation passed.

## Checkpoint · 2026-12-20 · V20 · Structural induction

main20a, sa20a and linux20a passed on the V20 sources.
The Mac and Linux checked 163 AnTT application claims
without axioms, the three Lean scheduler claims and the
vault. The standalone command checked 101 library claims.
Linux used /home/vox/vox-v9.J7L9rhmU. The installed album
checked all 34,491 layouts and a 1,500-level spine there.

Use the typed instance of each call when finding which
argument drives the recursion. For the last row of the
album proof both children supply the hypotheses. A blank
tile produces a compiled witness. A reversed spread still
passes completeness but fails the author's rendering law.

vox check . reports the proofs for each entry of a project
in manifest order. It shares the build and offline audit
with vox build . and vox verify --project . respectively.
pr20a and station20a covered project reuse, 26 edits and
provider proofs in each context. render19b passed, including
all 81 sources in each electronic text and a visual check
of PDF pages 72 and 73.

## Checkpoint · 2026-12-20 · V19 · Checking the fields of 262,144 badges

clients19c and linux19d passed all twelve installed sets
on clean archives of 65ee8e94. linux19c verified the
evidence from linux19b, then the vault missed its VOX_OUT.
linux19d kept that variable for both commands in
/home/vox/vox-v8.VqxQ6stz. The Mac also passed TypeSec 1.1.0.

timeMac19a and timeLinux19a produced 340 observations in
benchmarks/programs/data. The paired ratios matched an
independent calculation. Six report tests and 480 local
links passed. See benchmarks/programs/RECORDS.md. Both
clients won each round with two, four and eight domains.
At eight the full inspection gained 3.86× on Mac and 2.60×
on Linux, adding 30,688 bytes per batch on either host.
Peak resident memory reached about 73 MiB.

## Checkpoint · 2026-12-20 · V19 · See the claims on an OxCaml file

V18 at 059e66dc rendered locally. Verified all 77 examples
in the EPUB and both HTML editions. Inspected pages 63–64
of the PDF. V19 names each claim and its author in a file
report and handles immutable records by field identity.
The badge client checked 36 generated cases and four proofs
in badge.antt. Changing a field and dropping an owner fail
for different reasons. The native objects matched direct
compilation. Twelve badges and 22,621 lists passed.

In the first round main19a, linux19a and sa19a all proved
their claims and then failed offline verification. A local
name in the new check branch hid the module evidence. The
new regression failed before the rename and passed after it.
All three runs with suffix b passed, including the offline
checks. The program commands use the two AnTT kernels. Only
the full application suite still replays the three Lean facts.

## Checkpoint · 2026-12-20 · V18 · Measure the library and client

All 95 checks through V18 passed on main. All 11 installed
exercises passed in clients18c and linux18b. The Mac also
checked TypeSec. The vault passed on each host. The committed
Linux snapshot matched linux18a in source18pair.

At 575d71e7 both hosts collected 340 observations in total.
timeMac18a and timeLinux18a passed, including all result checks.
get18 and the independent paired calculations agreed. The direct
loop won all 144 comparisons with two or more domains. The first
table in benchmarks/programs/IMPORTS.md shows how much sooner
an unchanged pair is ready when we can reuse checked evidence.
All six report tests passed. The assembled Guide passed its
source checks. Next, make each file check name the origin of
every claim and prove functional updates by field identity.

## Checkpoint · 2026-12-20 · V18 · Check contracts across files

main18a on the Mac and linux18a in /home/vox/vox-v9.NhBq1fNn
passed 163 AnTT claims without axioms, the three Lean facts,
offline verification and the vault. Mac sa18a checked the
standalone package and its 101 claims. The installed Linux
client checked both partners, including the two authors'
proofs, the catalog's ten claims and dispatch's twenty-two.
Six native calls confirmed broken preconditions. The worker
shipped from an empty shelf and returned −1. A worker that
read one cell too far raised Invalid_argument.

Both clients ran unchanged with two library implementations
at capacities 1, 2, 4 and 8. A changed library invalidated
both builds. Restoring the original reused both. This is a
concrete proof of each pair. Only the earlier data protocol
allows an unseen replacement that meets its assumptions.

The V17 development Guide at 21dc7d08 passed render17b.
All 68 source blocks survived both HTML layouts and EPUB.
Inspected PDF pages 60 and 62.

## Checkpoint · 2026-12-20 · V17 · Measure named contracts

Mac clients17c and Linux linux17b passed all the installed
examples from cbf13e95. TypeSec passed on Mac. The guest
checked 163 AnTT claims without axioms, three Lean facts and
the vault. Both checked the named contracts in rate, index
and counts, replayed eight faults including a bounded but
wrong read and matched direct native compilation.

timeMac17a and timeLinux17a ran one at a time. Cross-checked
340 observations, common driver 3cbe07d60a, six report tests
and 461 local links. See [the report](benchmarks/programs/CONTRACTS.md).
A fresh proof took a median 8.495 seconds on the Mac and 8.560
on Linux. Repeated builds with four jobs took 0.993 and 1.417
seconds respectively. In all twelve rounds on both hosts,
direct execution beat every multi-domain configuration of
both workers. The parallel paths allocated about 8 MiB per
batch against 2 MiB directly.

Completed all 90 checks through V17. V18 takes the same
contracts across files. Preserve the existing parametric
protocol for clients that can work with an abstract operation.

## Checkpoint · 2026-12-20 · V17 · Named preconditions and results

The Guide from cbbb5ce7 rendered 116 pages. Verified all 60
source files in the EPUB and both HTML forms. The two sample
PDF pages showed the proof and worker code legibly. The First
Pair release stays at 0.3.0.

Bind the predicate that actually occurs in the implementation
or signature. The definition gets the precondition as a
hypothesis and owes the result predicate. Every reached call
gets the opposite obligation on the supplied arguments, even
in a worker or a discarded expression. Counterexamples include
the observed result, the predicate and the concrete arguments.
If two array values collide at one index, try separating the
reads in each direction. A failed search proves nothing.

main17a (cbc2eea8) and linux17a (5368b90c) passed all 163
application claims without axioms, three Lean facts with the
existing assumptions, offline replay and 1019 vault positions.
sa17a (9c85a846) verified 101 standalone claims. installed17c
and the Linux installed client exercised 6 + 3 + 17 claims
across rate, index and counts. Replayed eight failing calls,
checked the conditional read proof, rejected interface drift
and compared direct objects. Verified 1018 links. Four of five
V17 checks passed. Measure counts and selected after the
committed-source client runs.

## Checkpoint · 2026-12-20 · V16 · Measure optional readings

Measure e0a34dcd. Mac clients16c and Linux linux16b passed
the installed clients. The latter also replayed the full tree.
Both covered arithmetic, indexing, failures in parallel workers,
missing values, manual obligations and local builds. Eight
native examples reproduced their faults on each host.

timeMac16a and timeLinux16a ran separately. All 340 measurements
identified the same driver 06543df470. Checked both pairs
independently, passed six report tests and checked 502 local
links. See [the results](benchmarks/programs/OPTIONS.md).
Median fresh proof 9.373 and 12.038 seconds. With four jobs
reuse took 1.109 and 1.942 seconds. Even the fastest run
using two or more domains lost to the slowest direct run
on each host for these two workloads. The standalone object
comparisons were byte-identical. V16 complete, 85 checks.
Make the development Guide easy to find beside the public
edition. Next follow a named predicate into a worker.

## Checkpoint · 2026-12-20 · V16 · Optional values, arithmetic and array cells

Extend the typed data path to options of signed integers, Booleans
and arbitrary scalar types. A payload is evaluated even when thrown
away. Match a constructor before using the value. Preserve equality
of observations on repeated reads, including an index equality
learned later. The parallel proof uses the same scheduler contract.

Full Mac main16a f0f95c2e and Linux linux16a ce48afa4 checked 163
AnTT claims without axioms and the three Lean facts. Both passed
TypeSec 1.1.0. The Mac standalone check sa16a 707cfe39 verified
101 claims without Lean. installed16b matches the working reader
and optional client exactly. It and linux16a verified the lookup
law, both cell claims and the 16 worker and scheduler claims,
replayed eight V110 failures, rejected an unsafe edit and
demonstrated why an in-bounds result can still be wrong.
Both clients matched at 1, 2, 4 and 8 available domains.
pilot16b exercised a single executable with two argument sets
at two rounds for correctness. Six report tests passed. Guide
assembly and 1005 local links passed. Public book remains 0.3.0.

## Checkpoint · 2026-12-20 · V15 · Measure generated and handwritten proofs

Measured 54eeaa89 in timeMac15a and timeLinux15a after clients15c
and linux15b passed. Each host compiled both programs from scratch
and checked every native object. All 440 observations and an
independent reconstruction of each paired summary passed.
Five tests cover the reporting tool. The Mac's best time for pack
was at eight domains (4.76× paired speedup). The guest did best
at four (2.25×). Working at eight more than doubled peak memory on
the guest relative to the direct run. In these two workflows
local reuse took less than a quarter of the fresh proof time for
pack on both hosts. Offline verification is a consistency check.
See benchmarks/programs/DATA.md. Guide assembly and all 438 local
links across changed files passed. V16 turns to optional payloads
in signed arithmetic, immutable arrays and parallel workers.

## Checkpoint · 2026-12-20 · V15 · Properties over data

Keep a marked Boolean function as the sole source of its
universal property. Try constructor cases automatically or let
the author supply proof_f at Code.Goal_f. Check that exact type
in the closed result. Keep law_f as a separate condition. A
handwritten induction handles the missing and present cases
of a list of arbitrary elements. A second law rules out
dropping the entire input.

main15a passed on Mac (e67b33bd), linux15a in a fresh guest
tree (05b47336). Each full check reports 163 AnTT claims
without axioms plus three Lean scheduler facts, matching
offline evidence, the vault and the TypeSec regressions.
Standalone sa15a passed 101 claims without axioms (d95d3fa7).
On Mac installed15b and Linux linux15a the installed command
checked the native objects, rejected 16 source or evidence
edits and a weakened theorem, and ran 9841 lists plus the two
additional cases. Changing the hand proof rechecked only pack.
Guide source, anchor and command checks passed. Four V15 checks
complete.

## Checkpoint · 2026-12-20 · V14 · Project timings and proof ownership

On 96ab1de, clients14d and linux14b passed every installed
example. The Linux source build also passed the vault and
offline replay. Mac and VM each gave 128 observations with
the same driver, source inputs and audited program on each
path. See benchmarks/programs/PROJECTS.md for all raw samples
and the comparison before and during increased host load.
The provider edit took longer than the client edit in all
32 pairs. The median speedup from one job to eight was
2.95x on Mac and 2.65x on Linux. timeLinux14a finished at
13:58 UTC. counter14a needed a type on an intermediate
pair. counter14b checked both versions in ANTT.md with
identical cmi, cmx and o files. Guide source checks passed.
V15 extends exact goals to data.

## Checkpoint · 2026-12-20 · V14 · Build and link projects

The station has one parallel sensor and two clients of one
wire. The manifest reuses the single-file cache and splits
the jobs across misses. Publish one link directory and a local
selection only after the evidence, repeated objects and original
sources agree. Test project replay, priority of editor issues,
unsaved dependencies and recovery after failure.

Mac main14a (af633b77), standalone sa14a (d2adbc02) and Linux
linux14a (1f92d172) passed. Both full runs include the three
Lean checks, 163 AnTT claims without axioms, the vault and
replay of the evidence. The standalone run has 101
AnTT claims without axioms. The two installed station runs
(clients14c and linux14a) checked native clients at capacities
1, 2, 4 and 8. Clean rebuilds reproduced the incremental result.
Each rejected 26 evidence edits and four deletions. The cost14a
smoke run kept statements, tools and objects fixed on all paths.
V13 render13b produced 99 pages and 39 matching excerpts across
the EPUB and two HTML editions. Inspected PDF pages 39 and 41–43.
No change to the public edition.

## Checkpoint · 2026-12-20 · V13 · Measure arithmetic and plan V14

[The measurements](benchmarks/programs/ARITHMETIC.md) include
340 observations at b5668af. Direct and checked objects matched
on each host. An intact four-worker build cost 12% of a fresh
proof on the Mac and 17% in Linux. Publishing one correction
per position with fresh domains lost to direct and inline
execution. Allocation rose from 2 MiB to about 8 MiB per batch.
The [walkthrough](GUIDE.md#how-far-does-a-window-reach) now
includes both costs. The next milestone joins checked modules
and identifies proofs affected by an edit.

## Checkpoint · 2026-12-20 · V13 · Check sums and differences

[Window](examples/arithmetic/window.ml) computes a safe index.
[Adjust](examples/arithmetic/adjust.ml) combines signed limits,
saturation, two marked wrapping operations, arrays and parallel
computations. [Share](examples/arithmetic/share.antt) proves the
integer case that rational search leaves open. The [chapter](GUIDE.md#how-far-does-a-window-reach)
starts with an overflowing guard and links the three checked units.

Both installed commands passed 23 claims, 32 edits, six native
counterexamples, 65,536 pairs, 12,096 windows and 42 batches at
1/2/4/8. Both kernels checked the arithmetic certificates. Search
agreed with elimination on 3,000 small systems during development.
Sharing named intermediate results avoided copying expressions at
each use. The repeated doubling probe at zero fell from over 14 MiB
to about 52 KiB. Keep an exact goal available for manual proofs.

## Checkpoint · 2026-12-20 · V12 · Teach and measure callbacks

All 65 checks through V12 passed. The installed [test](examples/parallel/check.py)
now starts with the implementation alone. It checks six safety
claims before the interface strengthens one claim and requests
the copy law. The [Guide](GUIDE.md#put-the-parallel-call-in-your-module)
includes both paths and an authored worker proof. Both installed
packages reproduced the results after the typesetting edits.

[340 observations](benchmarks/programs/CALLBACKS.md) at b2dc659
cover five build modes and two native workloads. A repeated build
took 12% of fresh proof time on Mac and 16% in Linux with four
workers. All six linkable caller artifacts across the two systems
matched independent builds. The fresh parallel jobs lost to one
domain on both workloads. Allocation rose from 2 MiB to 8 MiB.
The results compare complete calls, including fresh worker starts.
The public release and First Pair edition remain 0.3.0.

## Checkpoint · 2026-12-20 · V12 · Prove a compiled parallel caller

[Checked](vox/checked.in) extracts unique worker outcomes from
safety evidence. [Parallel](vox/parallel.in) lifts the worker
proof to all completed schedules, including the least error.
Replay all twelve existing scheduler claims inside the project.
A generated template asks for the worker argument alone. The
[Guide](GUIDE.md#put-the-parallel-call-in-your-module) and
[installed suite](examples/parallel/) exercise automatic, authored
and additional relational proofs. The bytecode reader is shared
between the application and its private runtime. Eight pairs in
timingReader12c.log gave identical models in 55% of the paired
elapsed time compared with building a second inspector.

## Checkpoint · 2026-12-20 · V11 · Time the checked cursor and plan V12

The [report](benchmarks/programs/BOUNDS.md) records verification
and native costs, including the loss when every cheap position
publishes a separate bit. The Mac's grouped eight-domain client
took 0.445 ms per batch. In Linux the best median was 1.018 ms
on four domains. Each version links a checked object identical
to the independently compiled one. All 60 gates through V11
passed. The next five concern a parallel call in an authored file.

## Checkpoint · 2026-12-20 · V11 · Keep the full context of each hole

Two of sixteen Docker runs delivered module totals between
the name of a hole and its local binders. AnTT reports the
two on different streams. Parse standard output alone for
goals and keep the totals separate. All sixteen new runs
returned the full 1,925-character goal. Test two holes with
Unicode in scope and compare the byte locations.

## Checkpoint · 2026-12-20 · V11 · Start the book with one file

First prove the counter, run it and find a weak requirement
that an unmoving counter meets. The next arithmetic chapter
goes from a checked neighbor to an explicit wrapping step and
a hand proof of a generated goal. Include each complete file
in the book and test the commands from an isolated installation.
The performance harness shares its claim checks and compiler
inputs with earlier workloads. Compare per-position publication
with combining answers in groups of 256 on the same inputs.

## Checkpoint · 2026-12-20 · V11 · A hand proof of the generated goal

Run `vox model choice.ml --goal covered` to get the template.
An author can supply a proof of the exact generated statement.
Its type lives in a separate compiler-generated module. Both
kernels check the term. Compare the whole checked type and reject
an extra premise, axiom, hole or changed lookup before publishing
an object. On an unfinished term obtain the local AnTT goal after
rejection. The language server notices an unsaved companion and
continues checking for witnesses. It never marks a term as proved.

## Checkpoint · 2026-12-20 · V11 · Equal indices and target limits

Prove that a buffer returns the same element when valid indices
are equal. Reconcile repeated and nested reads even when the
equality appears later in the program. Use an extra, visible
relation between signed limits only when it holds on the captured
target. The installed test checks all five claims in arrays.ml
and rejects an open goal without inventing a witness. A simulated
31-bit target with no headroom fails the sentinel increment.
Linux reran the V9 and V10 clients through the previous checkpoint.

## Checkpoint · 2026-12-20 · V11 · Check the open module

The language server retypes ordinary implementation buffers,
uses unsaved signatures and clears diagnostics when a file
closes. It never runs a witness. A session keeps a private
reader and the current compiler configuration. Proof builds
still use fresh objects and direct digest checks.

Twenty paired full-text changes with identical diagnostics
took 0.819 s minimum and 0.857 s median with inspector reuse
alone. Reusing the configuration and compiler digest made that
0.285 and 0.299 s. Median paired ratio 0.347. Alternate order
and alternate successful and failing pairs. This measured
time from sending the edit to receiving the response on the
development Mac, with each server already open. See profile11d.log,
profile11e.log, editorPair11d.log and editors11d/trials.json
under _build/verified_oxcaml/dev-v8.

full-linux11c.log caught a V301 where a V201 should appear
first. The direct regression in reader11f.log passes, along
with ten prior module groups, nine machine groups and the
independent buffer test. The latter also passed on Linux.
The older installed suites are running again in linux11d.log.

## Checkpoint · 2026-12-20 · V11 · Show the failed operation

V110 requires both a consistent assignment of the signed inputs
and a matching error on the original typed expression. A failed
universal proof with no confirmed witness stays V302. Native
replay is opt-in. It calls the actual object and separately
confirms the overflowing operands. The equality i + 1 - 1 = i
returns true on max_int while the checked first step fails.

make vox-bounds exercises offline edits, native objects, the
parallel driver and eight V110 runs in isolation with no Lean.
installed11c.log passed. Earlier prototype logs are native11c.log
and values11a.log. smoke11c.log passed the final CLI tests.
The last stable Linux archive at 614675e checked the cursor
and the circuit in linux11b.log. Logs in _build/verified_oxcaml/dev-v8.

## Checkpoint · 2026-12-20 · V11 · Prove signed steps and reads

The generated assertions attach to the same native objects
and .cmt as the ordinary module path. They cover every strict
intermediate under its branch conditions, including discarded
results. Explicit wrapping has separate rules and source sites.
The ordinary file commands now support a third evidence format,
vox-machine-1. An unsolved safety proof prevents the entire build,
even with a separate author theorem. The counter, cursor and
lookup are worked examples in examples/bounds.

Logs in _build/verified_oxcaml/dev-v8. shift11b/log replayed
82 order certificates, including seven impossible branches.
shift11a caught a misspelled cancellation lemma. machine11b.log
and edge11b.log exercised 23 claims. edge11a used a reserved name.
cursor11c.log, reader11c.log and stand11b.log passed the final
claims, typed tests, fresh and warm standalone builds. No errors
outstanding. Counterexample diagnostics and measurements remain.

## Checkpoint · 2026-12-20 · V11 · Capture every operation

The file reader preserves checked and modular unit steps,
comparisons, immutable length and index operations, strict
bindings and short-circuit control flow. vox model emits the
predicate transformer from that capture. The display still
says proof=false. No proof or build can take the algebraic
shortcut through one of these expressions.

The Mac reader passed 13 groups, including 16 invalid machine
programs. Both kernels checked eight model definitions in
trial11a/log. Scratch examples wp11b and array11a prove guarded
increment, monotonicity and a polymorphic lookup. The generator
must now construct those terms. Logs in _build/verified_oxcaml/dev-v8.
The existing signal program passed both kernels and offline
verification in refuse11a.log.

## Checkpoint · 2026-12-20 · V10 · Measure both sides of the interface

[All 340 trials](benchmarks/programs/INTERFACES.md) use the
same driver. buildMac10.log and nativeMac10.log cover macOS.
linuxBench10.log runs entirely in its eight-vCPU Linux guest.
The median cost of an intact four-worker build was 0.963 seconds
and 1.252 seconds respectively. On the Mac an inverting batch
went from a median 4.098 ms direct to 1.667 ms on eight domains.
In the guest the lowest median was 2.928 ms on four domains.
Higher CPU and allocation cost on both. Both native libraries
and both builds of the client matched direct compilations.

The standalone and full builds passed, including V9, both V10
providers, an automatic linked proof and the old TypeSec clients.
All 55 steps through V10 passed on main. See complete10c.log, sa10c.log,
full-linux10c.log, installed10c.log and type10c.log in
_build/verified_oxcaml/dev-v8. This checkpoint leaves the release unchanged.

## Checkpoint · 2026-12-20 · V10 · Build the checked client

Use content identities of the live tools, imported libraries, driver,
role assignments, source snapshots and case limit for local reuse.
Reconstruct every generated proof and recheck all stored evidence
before returning a path. Check the input identities again after a
fresh proof. Commit an entire verified result by one directory rename.
Recheck a concurrent winner in place. Keep the local trust requirement
explicit. This does not authenticate a third-party build.

invalidate10c.log and installed10c.log exercised a timestamp-only
change, altered proof, object and receipt, signature, implementation
and theorem edits, a failing provider, same-path same-size same-date
tool changes and two concurrent builds. The standalone Makefile
linked the checked pair and passed all 8,190 native examples.
cache10a.log was an early test before the parser was wired up.
cache10b.log passed. Ten paired timings are ready to compare with
Linux. The previous tree harness and the shared inline loop had
identical allocations, paired wall ratios 1.008 serial and 1.006
on eight domains and instruction ratios 0.999 and 0.984 over 32
rounds. See cost-control/ab/inline.json.

## Checkpoint · 2026-12-20 · V10 · A replaceable provider

Resolve monomorphic foreign calls by persistent path, UID, interface
identity and type. Emit a client parameterized over the used operations
in signature order. Instantiate the caller's proof in a separate AnTT
module which alone can see the concrete provider. Both kernels check
the resulting equality to true. For a finite request they can check
the closed cases directly. Bind both inputs, all generated files, both
native units and the assumptions and applications to a vox-link-1
receipt. Keep ordinary modules and decision projects working.

In the circuit example an inverting and a straight-through adapter
satisfy the same theorem. Both produced objects identical to ordinary
compilation. Both passed 8,190 round trips at 1, 2, 4 and 8 domains.
Reject a weak theorem even if it is true, a constant provider, a client
that only crosses once, a private import, a false finite case, a
missing interface and a depleted budget. The installed tests also
rejected 31 offline edits. The automatic example used precisely two
of three operations, selected by the compiler. See clients10b.log.

## Checkpoint · 2026-12-20 · V10 · Explicit public signatures

Read typed .mli files and check their interface digests and type
shapes. Expose just the public names, keep the elementary case
budget across a whole module and require an authored law when the
signature requests it. Test that a false case points to the public
val and that a private name, missing proof, altered annotation,
signature specialization or changed interface cannot pass unnoticed.

V9's clean Linux archive 6034d47 passed full-linux9.log with
794bd06d. The standalone package passed sa9.log with 14c25a33.
render9.log built the development Guide. Inspected pages 12–15
and compared the five code blocks in EPUB, single-page and chapter
HTML to the examples. These checks did not publish a new edition.

## Checkpoint · 2026-12-20 · V9 · A module of your own

The new authoring path reads a complete typed OxCaml module and
emits a separate Code.antt. It handles variants, products, lists,
options, polymorphism and direct structural recursion. A marked
Boolean predicate generates cases. A companion file can prove
laws by induction. Both kernels audit each named theorem. The
application can link the native objects from the same build. New
offline verification rechecks the input files, saved capture,
generated source, replay, statements and object identities.

The Mac and Linux Guide examples use one translator for a signal
controller and a polymorphic tree. Both installed commands passed
the proof and rejection suites with no Lean invocation. The former
decision path still works. The first reader uses bytecode after
six paired trials on each host. The application remains native.
See benchmarks/programs and ARCHITECTURE.md for data and scope.

## Checkpoint · 2026-12-19 · V8 · End-to-end comparisons

The independent stores, shared queries, prepared selectors and
contending writer all passed on macOS and in the private Vox VM.
Each ran 12 paired rounds of 132 cases with 99 separate allocation
profiles. Archive the raw samples and checked CSVs with the source.
The Linux clock alone could exceed an isolated write. Measure
blocks and paced bursts alongside singles. Keep the new reader
and store optional. The persistent store speeds sparse reads and
costs 7.5–7.8 times as much for repeated updates.

A separate comparison motivated two local bounds for retention
deadlines. The caller shares answers only across agreement. The
TypeSec fixture matched 12,393 projections on both hosts. The
strong serial reuse control wins a hidden-only group when a shorter
prefix is safe. See benchmarks/first/RESULTS.md for all limitations.
Added the V9 acceptance plan for checking user programs.

## Checkpoint · 2026-12-19 · V8 · Whose clock applies

The optional grouped vault now links the Queries native object
from the same capture as the policy, list reader and scheduler.
The typed reader checks the immutable row variants, mapping from
requests to decisions and call to First.batch. Two operands determine
the facts index and the actual clearance. Nine additional claims
connect each request with the permitted prefix under every scheduler.
All prior declarations are unchanged. V109 points at either changed
operand. Six structural edits fail at their own source locations.
qmut1 tried a nonexistent Iarray.rev. qmut2 reverses through a list,
so the edit reaches the reader and fails as intended.

The public command checked 1,376 grouped projections, including an
expiry boundary. The optional vault matched all 1,019 individual
read slots plus the earlier 1,412 comparisons and store tests. The
installed library, pinned TypeSec code, examples and Guide sources
passed. Validity of the facts supplied by the caller, current policy
and clocks, native effect handling and ordered audit remain explicit
requirements on the application. No release changed.

## Checkpoint · 2026-12-19 · V8 · A batch reads one ranking

First.batch reads one view outside the Parallel.init callback.
All 100 cases matched full filtering with domain caps 1, 2, 4 and
8. The eight new claims cover the actual request index and limit,
the ordered result and each execution mode. The two extracted
edits fail at batch_index and batch_limit. Both are diagnosed by
V108. All 146 earlier AnTT declarations remain unchanged and all
30 negative programs failed at the expected claims. The focused
check replayed 58 claims. The standalone package and three new code
examples passed. Capture and offline verification now compare
imported CMI bytes and compiler CRCs for every library client.

The TypeSec 1.1.0 example pauses only authorized selectors and sends
immutable facts to workers. It matched 1,019 individual replies and
audit order. The tests cover wrong space, current policy denial,
separate retention times, a single physical read, failure, a change
during a query, an audit exception and reuse of the pool. The
handler uses the native effect interface, with an explicit type
for pending continuations. The public selector cannot carry a
local handler token. The vault handler and fact preparation remain
trusted. The default vault and releases are unchanged.

## Checkpoint · 2026-12-19 · V8 · One immutable revision

Snapshot.acquire selects a fresh identity at a single outer load.
A conditional publication accepts exactly the current token. The
typed reader checks the aliases, both loads, abstract signature and
publication. Two compiled edits produce V107 and both kernels reject
their equations. The 134 earlier declarations remain identical.
Twelve new ones include preservation by an arbitrary finite history,
permanent rejection of old writers and first matches on a held list.

snapnat2.log passed with one, two, four and eight domains. The last
run committed 8,192 increments despite contention. The new public
TypeSec backend passed 1,033 differential changes and 2,056 rankings.
Replacing a record after query but before release gave the old
reader the original payload. All 1,412 vault observations still match.
Physical indexing, projection, authorization and audit are tested
client obligations. The original store stays the default.

snapnat1 needed portable callbacks, sdev1 an explicit product on
ite, check4 the Dune wrapper for external optimization. All three
are resolved. check5 compares every object in the staged native
archive. The independent package ran Dune's release tests, checked
93 statements, verified offline and diagnosed a traversal edit.
No release or published edition changed.

## Checkpoint · 2026-12-19 · V8 · Deciding before payload access

Ranked.search uses the compiled Recall.decide and First.select. The
reader checks the actual imports and the two functions. Three extracted
actions determine whether a miss, a refusal or a grant can call reveal.
The model separates a missing decision from a refusal. A miss or a
refusal cannot call reveal. For ID results, the old and new paths
agree. Existing eager failures and all 124 earlier statement types
are unchanged. There are 134 AnTT claims without native answers or
axioms and three separate Lean comparison claims.

The tests cover 3,092 ranked reads and six structural controls. Three
compiled changes produce V106 and fail the expected equations. The
real TypeSec 1.1.0 integration linked the evidence objects, including
an archive member check. The public replies, calls and audits agreed
in 1,412 comparisons, with separate checks around retention expiry.
The ordinary store still supplies all query matches.

See _build/verified_oxcaml/dev-v8/check3.log, type-package1.log and
checks/evidence/4c5af8ad4943c2e28b794675bc0b46f2d7b51c8c97042ab7d8a61486064600f4.
The tests used a private OCAMLPATH. Findlib also saw an older default
installation. The driver insists on TypeSec 1.1.0 and links Aurox
from the verified archive. The developer proofs in kranked1 fixed
the name collision in rdev1. An incremental test build lacked the
native CMT, so the check uses a fresh tree. The corrected local test
binding is in ranked-native3. No TypeSec sources were modified.

## Checkpoint · 2026-12-19 · V8 · First matches on a stable list

Aurox.First.select stops at the last requested hit. The new native
probe checks 9,288 lists and limits, a 250,000-row walk, and skipped
tails. Ordered.filter_map and its late-exception behavior are unchanged.
The new reader accepts local renamings, rejects ten structural changes
and stale annotations, and emits five variable choices. The editor
shows real V105 counterexamples for each. The kernel controls require
the intended five term failures. One walk returns both the mathematical
result and the count of decisions.

The reviewed full replay preserved all 111 V7 statements. Both kernels
checked 124 AnTT claims without axioms or native answers and Lean
checked its three comparison claims. The standalone archive passed 81
AnTT claims with no Lean invocation. Check and verify logs are under
_build/verified_oxcaml/dev-v8. See check1.log and sa1.log. The full
evidence and standalone evidence IDs respectively are
9759b59815bbad6ae2342eb0667e795d34b8b5ed486f840527c120db1d5084fb and
2e651bf74a22ec6d477108cdf3a579d2f2d18a1007882237b879e741fabbbe4b.
See checks/evidence and sa1.evidence/evidence. The typed controls in
capture1.log and the review copy in kfirstapp1 agree on the programs.
Use the release profile. An exploratory Dune development build treated
the existing hidden init_near binding as a fatal warning. The initial
proof in kfirst1 also needed an explicit argument across modules.
The fixed proof passed in kfirst2. No defaults or release tags changed.

## Resume · 2026-12-19 · V7 · Verified publication and reader path

All 40 acceptance items through V7 passed. Vox 0.3.0 and
TypeSec 1.1.0 are public. The Guide at 0.3.0-a0128813 is live
on both First Pair shelves in a19e06b. FIRSTPAIR.md lists the
three manuals. The tagged binaries, source and proof archives,
and the release textpack are unchanged.

Under _build/verified_oxcaml, v7-live-vox-closed.log verifies
the public files and the local copies in iCloud Drive. See
v7-check-shelves-closed.log, v7-diagram-live.log and
v7-art-final-closed.log for the readers and cover inventory.
v7-pdf-commands.log covers the copied download and checkout.
v7-reader-scratch.log covers the two public tags, the byte count
and both TypeSec agents. The four source files copied from the
browser match the checked example. Reusing its checked object
printed Cleo with the temporary installation in isolation.

The last make vox-verify found 111 AnTT claims with no axioms
and the three Lean comparisons in evidence
7456110e26436f2ffb0e23877007803176bd5cc8d52709e8735299b1bc00ac4f.
See v7-native-reader-confirm.log and v7-all-checked.log. Recheck
the recordings and both release replays with
PYTHONPATH=vox:benchmarks python3 -B benchmarks/recall/verify_release.py.
No experiment is running. The Vox lab is stopped and preserved
as recorded in v7-lab-preserved.log. GOAL.md describes the next
question about preparing a stable ranking in smaller batches.

## Checkpoint · 2026-12-19 · V7 · Copying commands from the Guide

A long download loop left SHA256SUMS on its own line on page 22.
Explicit continuations keep both this loop and the TypeSec clone
under 69 columns. All 38 shell examples parse with sh, dash, bash
and zsh. The download commands fetched the four public files used
in both release replays and the anonymous checkout resolved to
TypeSec 7bfeef2d. See _build/verified_oxcaml/v7-guide-commands.log.
The running code and evidence in v7-all-checked.log are unchanged.

Build the new Guide, check the commands extracted from the PDF and
publish this revision through First Pair. The previous inspection
in v7-vox-guide-audit.log and the six widths in v7-diagram-local.log
passed before the line breaks. No experiment is running.

## Checkpoint · 2026-12-19 · V7 · Two diagrams for narrow screens

The opening failure trace and the compiler diagram both fit at
320 px without wrapping a column. The reader preserves alignment
at higher zoom. The four-line and eighteen-line
figures retained their alignment at six widths from 320 to 1366.
See v7-diagram-preview.log in _build/verified_oxcaml. No changes
to any example or proof since the passing v7-all-checked.log.

Build and publish the updated 0.3.0 Guide with the 40 completed
checks, download instructions and the measurements in 5e63042.
Check the new imprint, links, chapters, live responsive diagrams,
downloads and iCloud before updating FIRSTPAIR.md. The tagged
release and the textpack retain their original source identities.

## Checkpoint · 2026-12-19 · V7 · From the authorized read to the frozen array

The two installed packages ran on the Mac and the Linux VM.
For each machine the build and repeat have the same executable
and archive digests. The 560 timed batches and 560 allocation
profiles are under benchmarks/0.3.0. All 28 additional size
measurements agreed on 144 bytes per candidate plus 168 bytes.
See benchmarks/recall/VAULT.md for scope, limits and reproduction.
The paired full reads used more CPU at eight jobs. Keep the
sequential default for this workload.

The first, excluded warm-up assumed the order of 8,192 live
writes. Its rank check failed. The cause remains unknown. Six
fresh batches of writes reproduced the expected prefix, and the
released agent passed 24 times per host. The recorded fixture
uses fixed times and IDs and verifies every position. Under
_build/verified_oxcaml see v7-vault-real-writes.log,
v7-agent-repeats-{mac,linux}.log and v7-vault-prepare.log.
v7-all-checked.log includes the four table checks with negative
controls, both replay receipts, make vox-verify, vox-guide and
vox-typesec. There are no running experiments.

The diagrams in GUIDE.md and VERIFIED_OXCAML.md and reader.css
are pending a phone layout check and fresh publication. Keep the
Vox 0.3.0 tag and its two archives unchanged.

## Checkpoint · 2026-12-19 · V7 · The released TypeSec agent and all three manuals

All 40 items through V7 passed. The public Aurox 0.3.0 and
TypeSec 1.1.0 archives ran together on macOS and Linux.
The scripts in the clean clients checked the direct lookup,
suppressed search and audit, then matched complete replies.
The Linux lab installed typesec.1.1.0 from the opam branch
with tests and compiled an external agent there too. Rattle
kept the same digest. See ts-public-pair.log, ts-public-linux.log
and v7-type-opam-install.log in _build/verified_oxcaml.

First Pair served the Vox Guide, Verified Modules 1.3.0 and
TypeSec 1.1.0. Its b23706c commit keeps oversized diagrams
within the screen. All three readers, both shelves and the
versioned downloads passed. See v7-live-{vox,vermod,typesec}.log,
v7-check-shelves-responsive.log and v7-art-final.log.
The updated walkthrough passed make vox-guide vox-typesec
JOBS=2 TYPESEC=../typesec in v7-guide-recheck.log.

Next, measure the full query on the installed packages. The
pilot of vault.ml in _build/verified_oxcaml passed its four
smoke runs. Freeze and publish the Guide with the completed
checklist and the instructions for comparing the downloads.
There are no open proof failures or running release builds.

## Checkpoint · 2026-12-19 · V7 · Both public Vox archives reproduced

Fresh macOS and Linux clones of 4ebed910 reproduced the public
Aurox and proof archives. The evidence directories start with
04b6a8f1 and 3b7427d2. Both one-job and eight-job runs passed,
including real workers in the latter and the full offline check.
The only differences between full observations on the two hosts
were the platform hashes of Lean and leanchecker. Three altered
downloads failed the independent comparisons. Logs under
_build/verified_oxcaml are v7-public-macos.log,
v7-public-linux.log and v7-rebuilt-compare.log.
The rebuilt post matched the iCloud textpack in v7-blog-delivery.log.

TypeSec 49c2258 exercises the by-ID lookup on A and checks its
audit event before testing the text search. The example, two
negative controls and the installed package passed in ts-direct2.log
and ts-release-archive3.log. The exact source of the final manual
is in the 1.1.0-49c2258b imprint, committed at 7bfeef2. Eleven crates
passed the dry run on that commit. The downloaded Vox driver
already matched both policy tables in ts-installed-antt.log.

Follow the renewed four-backend comparison in ts-both-direct.log
(98187) and the optional-library test in v7-lab-switch.log (97297).
Check the actual public client and three reading editions to close
V7. The only pending changes are in the delivery workspaces.

## Checkpoint · 2026-12-19 · V7 · Source-stamped Vox textpack

The post and original headboard at 8b12112 produced
docs/blog/vox/dist/vox.textpack (0.3.0-8b1211) with SHA-256
a4c76af02838932b2b5f9d857227f6a3747652158c5c535590386e313f01ac9c.
The payload fingerprint, words, asset and Git provenance match
the pushed sources. Confirm the same bytes from the clean handoff
and iCloud. See v7-blog-stamp.log in _build/verified_oxcaml.

The v0.3.0 download checks are in editor diagnostics on macOS
(36077, v7-public-macos.log) and Linux (89053, v7-public-linux.log).
Check both exits before accepting the published replay. The final
V7 item is still the cross-project publication check.

## Checkpoint · 2026-12-19 · V7 · Vox 0.3.0 and the error after the second match

The public v0.3.0 release points to 4ebed910, with four downloads.
See _build/verified_oxcaml/v7-fetch-assets.log for the release tag
and SHA-256 checks. Fresh public replays are running at one and
eight jobs. Follow v7-public-macos.log (36077) and
v7-public-linux.log (89053, Vox lab). The two candidate replays,
source archives and proof inputs matched before publication.

The post under docs/blog/vox uses the original headboard. The
command, V104 counterexample, first law and reader fragments
passed in v7-blog-validate.log. Stamp from this pushed revision,
verify the delivered textpack, then check the public readers.

TypeSec 2ccc102 includes the PDF and EPUB stamped 1.1.0-59b22ccb.
All eleven dry-run crates match their registry copies. See
ts-cargo-dry2.log and ts-cargo-hashes2.log. The original sibling
drift remains recorded for the TypeSec-only release. Verify the
published pair and all three First Pair books for the last V7 box.

## Checkpoint · 2026-12-19 · V7 · Bounded Ranges release candidate

Checkpoint 03e2720 passed the archival checks. In
_build/verified_oxcaml, v7-inputs-post-doc.log confirms the same
0ae211e5 source and the same 111 AnTT claims after the manual edits.
v7-readme-first.log ran the commands printed in examples/first.
They produced Cleo with the Lean programs blocked. The release
candidate remains 7cca2ec for the code and TypeSec replay.

On Linux the agent tests passed from the two archives in a fresh
prefix. The only additional library for these targets was re.
See v7-lab-demo.log. The client runs with only system libraries.
With Lean commands barred, the TypeSec AnTT check reproduced the
same 52 answers, all six artifacts and 82 claims, no axioms. See
ts-no-lean.log. TypeSec bf95f84 corrects an EPUB information page
without changing the agent, proof tools or policies.

The source and proof archives are ready in v7-public. Build and
review the Guide from this pushed change. Recheck the downloads
against the release gate on both hosts. Finish the three First
Pair editions, the textpack and the final V7 delivery check.

## Checkpoint · 2026-12-19 · V7 · Replay the new application proofs

Vox 7cca2ec passed the Mac and Linux release checks at one and
eight jobs, both standalone checks and the Dune aliases. In
_build/verified_oxcaml see v7-mac-release2.log, v7-linux-release.log,
v7-aliases.log and v7-archive-audit.log. The package (71233a02)
and proof archive (1f68e71c) are byte-identical on both hosts.
Both AnTT kernels checked 111 claims without axioms, including
68 in the library. Lean checked three arithmetic facts at the root.
The two new receipts are in benchmarks/0.3.0. The originals remain
under v6- names. v7-typesec-source.log compared both OxCaml files.

All 72 checks in the proof study passed. The repeated eight-job
elaboration ratio of 1.014 was smaller than the noise in the control.
See benchmarks/recall/PROOFS.md. v7-cost-check.log checked both
sets of measurements and the archived V6 receipts. The Rust tests
passed with all memory features and the WebAssembly build. The
TypeSec release commit 80aa268 passed CI and all 11 crates passed
a dry run. The first archive lookup missed Cargo's tmp-crate folder.
ts-cargo-hashes.log then checked both copies and the source commit.
The Mac pair ran from packages without a prover in ts-pair-assets.log.
The example's first proof returned Cleo with Lean blocked. The
remaining edits to the README files, FIRSTPAIR.md and GUIDE.md
belong to the release. Check v7-lab-demo.log (73630) and
ts-no-lean.log (22321) for the package tests and independent
AnTT run. Verify the public downloads and manuals before closing V7.

## Checkpoint · 2026-12-19 · V7 · An authorized query in a live vault

In _build/verified_oxcaml, vm-paired-gate.log checked all three
Rattle contracts and the closed program with 52 calls. Its altered
function, wrong stamp and wrong Vox argument failed as intended.
Vermod 9484a5e and Vox 7cca2ec are the sources of the TypeSec
check in ts-paired-candidate.log. Both pairs agreed on 52 responses
and both native files. The additional law passed with the 81 recall
claims in both kernels. No axioms. See Vermod 4a6c90c for the manual.
TypeSec bb77011 passed ts-vault-demo.log and ts-vault-snapshot.log
on the installed library. Vox selects IDs and the vault rechecks
each occurrence. The agent also tests the ordinary sequential vault.

Mac 7cca2ec passed the corrected single-job archive gate. The
multi-job and standalone checks continue in v7-mac-release2.log
(session 61289). Linux v7-linux-release.log is running in the Vox
container (session 21839). Wait for both before comparing the
replay receipts. Recheck the aliases and repeat proof timing with
no other scheduled proof job. The proof cost script and first
recording remain uncommitted. Finish TypeSec and the manuals.

## Checkpoint · 2026-12-19 · V7 · Replay from the captured proof program

The first Mac release attempt on 3144230 passed one-job checking
in 04a0d0e6 but the archive builder still called the old two-argument
form of negative_programs. See v7-mac-release.log. Pass it the same
program used by checked_source. Regeneration on 04a0d0e6 produced
all 18 controls and the same ace6f7ad model. Adding a byte to the
projected_action control in a private copy failed the archive test.
The Guide now reproduces source_hidden and the two working agents.
Vermod checked its 52-row client with an unconditional Rattle verdict
and 82 Vox claims. The separate old pair and original clients passed.
Next run v7-mac-release2.log and v7-linux-release.log at one and
eight jobs, then verify the release receipts and Dune targets.
Proof cost records and their separate analysis are still pending.
The only Linux test environment for this work is the Vox container.

## Checkpoint · 2026-12-19 · V7 · An installed first proof

The installed command passed v7-first-installed.log. It printed Cleo,
rejected the reversed pair with V201 and caught both the incorrect
decision and the user law with V302. No Lean process was allowed.
v7-first-guide.log checked the clients and excerpts. The initial
external Vermod example passed 82 claims in v7-vm-proof2.log. A
parameter name first collided with an AnTT constructor. The corrected
shared specification also passed its Rattle contracts, theorem and
typing checks in the Linux test container, vm/memory.log. Both use
the existing 3237c14 tools. No compiler bootstrap.

The V6 and V7 paired measurements are running on the Linux test
machine in /home/vox/cost.7QDv6er6/proof.log. The new separate benchmark
script, still under review, is outside the release inputs. Next
repeat the external check using Vermod, then run the cross-platform
release and standalone gates.

## Checkpoint · 2026-12-19 · V7 · Interpret typed arguments and clauses

In _build/verified_oxcaml, v7-recall.log passed 81 claims and
v7-all2.log passed 111 AnTT and three Lean claims on macOS.
v7-verify.log validated 1253ba15. First attempt 767psp_u exposed
a test copying the annotated tuple type. Now the negative tests copy
JSON or the input being changed. The independent printed-core
checks rejected the intended four proofs once per kernel. All 102
old statements are identical. v7-alt.log rebuilt a reordered match
from scratch and verified precisely one changed equation, with the
same 81 claims. V104 locates the wrong projection at 14:26.

Next, add the first proof and externally supplied TypeSec policy
path. Compare V6 and V7 proof cost with one and eight jobs. Test
and publish 0.3.0 on both hosts. No library or scheduler changes.

## Checkpoint · 2026-12-19 · Record V6 results and use vox on PATH

V6 checks at cfbcef4 are complete. Linux and macOS built identical
archive bytes at 290ff06d. v6-mac-release.log, v6-linux-release.log,
v6-aliases.log and v6-archive-audit.log in _build/verified_oxcaml.
Evidence 082fdfc4 (Mac) and 01f74d51 (Linux) at eight jobs. The
one-job and many-job observations agree on each host. Standalone
68 claims. Mac directory 7eecf57a, Linux eebe1706. For recordings
use receipt.json inside that directory. My first comparison used
latest.json, which contains a host-specific directory pointer.
Corrected the import and reran the unchanged comparison. Byte
comparison by cmp and both portable receipts passed. First V6
packages predate the documentation changes to the bundled README.
The paired sample checker passed for 3,620 observations across the
two hosts, including the two-row variance controls.
Through PATH the checkout passed vox check -j 8 and vox verify,
evidence ef2e00a4. An unpacked package checked and verified 9855ec3f.
See v6-path*.log. V101 and V103 were the expected diagnostic examples.
The Guide preparation and the V6 sample checker passed again.
The public Guide and tag are still 0.2.0. Next, extract the actual
typed policy operands as planned in V7. Rebuild the package and
publish the updated Guide with the 0.3.0 check. No live Vox jobs.

## Checkpoint · 2026-12-19 · Prove bounded ordered search and keep the first failure

V6 is ready for cross-host testing. Full inputs 290ff06d, evidence
3ec3fc23, 102 AnTT claims without axioms and three Lean claims
using the reviewed axiom policy. The shared visitor, typed checks,
proofs, Guide, example and measurements are in this checkpoint.
Passed make vox-typesec, vox-ordered, vox-recall, vox-check and
vox-verify at eight jobs. See _build/verified_oxcaml/v6-gates3.log.
The 14 negative equations, 16 evidence tests and 12 diagnostic
tests passed. All 81 AnTT statements from v0.2.0 still occur.

The first prototype skipped callbacks on a failure when asked
for multiple jobs at capacity one. See v6-orders.log and
v6-orders2.log. Giving one domain a single array fixed coverage
but cost 1.22 times the original dense unrestricted time.
See v6-mac-pairs.log and v6-first-macos-{ranges,policy}.json.
A shared visitor and a list for one domain recovered that cost,
v6-direct2.log and v6-visit-many.log. The partial setter still
allocated six words per interval, v6-mac-pairs2.log and
v6-second-macos-{ranges,policy}.json. An explicit destination
eliminated this charge, v6-dest.log. The typed inspector found
34 sites and rejected 41 edits. Four domain caps passed.

The final Mac run has 780 library and 156 policy samples in
v6-macos-{ranges,policy}.json. See v6-mac-pairs3.log, experiments
ranges-bench-vhuqee6v and recall-bench-rxq11thm. At eight jobs and
grain 512, limit eight, time ratios were 0.086 and 0.082 and
allocations fell to 64.7 and 1056.7 KiB per call. At grain two
the dense case used more peak memory despite lower allocations.
The v0.2.0 checkout still verifies its recordings, v6-verify-v5.log.

No benchmark process remains. Next run benchmarks/recall/retest.py
with thin, noise and policy on those experiments. Repeat all five
on the same Linux VM as V5, then run make vox-release JOBS=8 on
both. Keep the previous tag unchanged. Use the existing rattle-build.

## Checkpoint · 2026-12-19 · Replay public 0.2.0 and set the bounded ranges milestone

GitHub latest v0.2.0 points at 3704fef7. The downloaded package
and proof archive matched byte for byte after a fresh checkout
and one and eight job replays on macOS (f7718c50) and Linux
(3805d36a), including the unpacked standalone package. Linux used
unauthenticated downloads. Full inputs remain 5b663431. See
_build/verified_oxcaml/v5-{github,public-mac,public-linux}.log
and v5-download-path. Both checkouts stayed clean.
The Vermod comparison and Spinoza tests passed against the installed
library, v5-vermod-tests.log. Keep the tagged release available as
a control, and retain the private vox-ox9-0nxaq3pg container.
Vermod 1.2.0-227c678d is live on First Pair 5124c0b. Recipe,
V103, 45 claims, public links and download digests checked. See
v5-vermod-{vox,build,publish,live}.log under the same base.

V6 prototypes are isolated under that directory. See v6-exp.py
and v6-{first,grains,loops,hybrid}.log. Per-row buffers hurt
grain one. Try v6-gather.ml with the direct initializer for
grain one and the bounded buffer elsewhere. Session 46844 in
v6-unbounded.log compares maximum limits. Each variant passed
18,432 prefixes. Next prove the range observation including errors
before changing the verified implementation. No outstanding failures.

## Checkpoint · 2026-12-19 · Publish The Vox Guide and prepare Vox 0.2.0

Guide 0.2.0-883c6eea passed the book validators and PDF review.
First Pair 8437e91 pushed. Downloaded PDF and EPUB agree with
the build and iCloud, as do public artwork and reader sources.
Both shelves, detail page, chapter links and continuous reader
passed a browser check. See _build/verified_oxcaml/v5-{book1,
publish,live,shelves}.log. The full and standalone Dune checks
passed, v5-aliases.log. Applied the pre-tag verifier to all samples,
regenerated proof inputs and receipts, v5-pretag.log. The package
exercises passed. Fixed the README sample to match the tab in the
actual output after a byte comparison, v5-example2.log.

Ready to tag this checkout as v0.2.0. Four assets in v5-public,
notes in v5-notes.md. No active builds or unresolved failures.
Next download and replay the published archives at one and eight
jobs from a fresh clone, retaining Linux vox-ox9-0nxaq3pg for the
other host. No capture inputs changed since 752b9de.

## Checkpoint · 2026-12-19 · Reproduce the 0.2.0 archives and complete the V5 plan

Base 752b9de. All 27 items through V5 complete. Both make
vox-release JOBS=8 checks passed, Mac 421e0311 and Debian 8c51e043.
One and eight jobs agreed on each host. The two compressed archives
are byte identical. Package starts bb0bcafb and proofs 1d8ab492.
Inputs 5b663431, local full evidence 15133317. The installed vox
reports 0.2.0 outside the checkout. Private installation exercises
the bundled CLI and checks the installed Aurox version. See logs
v5-{mac-release,linux-release,installed-test,install,rechecked}.log
in _build/verified_oxcaml. Both sets of receipts and all paired
samples passed the offline checks. No pending proof failures.

The 752b9de Guide preview prompted two command line breaks, a new
imprint heading, duplicate-ID table and timing exercise. Build and
review the complete book from this pushed revision. The full Dune
alias passed. Session 18270 in v5-aliases.log is finishing @aurox.
Keep private Linux vox-ox9-0nxaq3pg for final checks.

## Checkpoint · 2026-12-19 · Check TypeSec from match arms to returned IDs

Base 8f42302. The 0.2.0 candidate includes TypeSec decisions
from 6ba64579, the callback and ordered prefix for inline, fresh
and pooled runs. 45 AnTT claims on make vox-recall JOBS=8. The
combined check passed 81 axiom-free AnTT claims in both kernels,
3 Lean claims, 10 negative proof programs, 20 new typed edits,
16 evidence tests and 11 editor tests. A first test run tried to
copy a typed expression without its span. The test now edits JSON.
Offline evidence 3f13595d, inputs 5b663431. See v5-all2.log,
v5-rc-full.log and v5-cli.log in _build/verified_oxcaml.
v5-typesec.log verified the upstream source and installed examples.

All 3002 paired runtime samples and 456 policy samples rechecked.
The 24-pair repeat confirmed the one-domain all-clearance cost.
Ordered results used about 3 MiB extra per 131072 candidates
at eight jobs. No timing job running. Keep private Linux
vox-ox9-0nxaq3pg for release. Next make vox-release JOBS=8 on
both platforms. Verify the two archives, Guide and installed CLI.

## Checkpoint · 2026-12-19 · Check full groups and short tails

Base 34fc57e. New GroupBounds, GroupScan and TailScan passed 66
AnTT claims and 3 Lean claims in d021142b. Full native comparisons
runtime-7x_8id9n and original runtime-hqqu58uo in _build/verified_oxcaml.
First nine cells of v5-race-mac.log show 4–5% fewer instructions
and unchanged allocations. Time ratios 0.908–1.039 under heavy load.
Session 86331 still collecting pool and external pairs, then repeat
noisy cells. TypeSec example and policy fixture are uncommitted for
the next checkpoint. Run Linux and publish raw samples before V5 signoff.

## Checkpoint · 2026-12-19 · Reuse the caller’s workers for each frequency table

Base 76ebc02. Added Scheduler.map and Histogram.count_with_pool,
checked the forwarding sites and composed count_on_pool. Both kernels
passed all 42 histogram claims, negative controls and 715 native cases.
See _build/verified_oxcaml/v5-histpool.log and v5-poolapi.log.
The 568 phase samples verify. With the API and original loop, elapsed
ratios were 0.847/0.831 at 8 and 0.347/0.389 at 36, 1.082/1.059 at 1.
No live jobs. Scratch loop trials v5-stress.log ruled out merging
repeated bytes. Next verify the for loop, compare fresh and reused
performance and replay on Linux. Do not touch the 0.1.0 tag.

## Checkpoint · 2026-12-19 · Profile the original histogram

Base 0f58307. First V5 box complete. Both runs checked all counts.
The offline verifier recomputed 216 samples and the 136-sample repeat.
Logs under _build/verified_oxcaml/v5-phases{,-one}.log. No active jobs.
Public samples are in benchmarks/0.2.0. The original code is unchanged.
A shared pool saved 18–28% elapsed at eight domains under load.
Standalone scratch v5_search.py / v5-search.log showed a peak cost
for extra tables. Try one-table grouping and a reusable pool next.
Recheck with PYTHONPATH=vox python3 -B benchmarks/histogram/verify.py.

## Checkpoint · 2026-12-19 · Set the 0.2.0 milestone

Current base 7a7a144. Original 22 steps complete. Public tag
v0.1.0 = f0f434a, replay 16a135a7, local evidence 705009ea.
Rechecked vox verify and the offline benchmark verifier.
No active jobs or uncommitted experiments. First measure histogram
phases on the original library and compare fresh and reused workers.
The second part of V5 will verify the pinned TypeSec decisions and
the client that currently supplies the gather proof's premise.
The milestone and acceptance tests are in VERIFIED_OXCAML.md.

## Checkpoint · 2026-12-19 · Reproduce Vox 0.1.0 from the public tag

Public v0.1.0 is f0f434a6f10944cdfcb3a64bb2a553b61c6f8be0.
All 22 items of the V0–V4 plan are complete. First Pair serves
The Vox Guide 0.1.0-39967b5b and Verified Modules 1.1.0-a4abbad3.
The release README and repository homepage lead to the Guide.
No active tests, unresolved release failures or uncommitted
experiments. The post-release commit changes status documents only.

A clean clone of the tag compared all GitHub downloads in 7m59s.
Release 16a135a7 matched all three Mac observations in 7f2af5b7.
One and eight jobs agreed. At eight jobs seven workers made 368
calls. Both archives matched Debian e70c0f83 byte for byte. The
package digest starts 94d05dbc, proofs 849e05fe, inputs 6e678e82.
Linux replayed the downloaded standalone verifier from an empty
workspace and ran the tagged TypeSec tutorial. The Mac switch and
downloaded command match. The installed vox doctor and vox verify
passed in an ordinary shell at the project root.

Logs in _build/verified_oxcaml: github-download.log, tag-replay.log,
tag-cross-check.log, linux-public.log and linux-typesec-public.log.
Anonymous downloads in github-0.1.0. The clean clone is recorded in
current-tag-source. The isolated Debian test container is stopped.
The existing Rattle container is running. Its temporary antt-core
has a checked backup in bench-tools/antt-core-3237c149-x86_64-linux.
The release used the existing Rattle frontend.

Next reproduce the [published measurements](VOX_BENCHMARKS.md)
with PYTHONPATH=vox python3 -B benchmarks/verify.py. The histogram
is still behind both controls at eight jobs. Measure the contribution
of each phase before changing the implementation or its proof.

## Checkpoint · 2026-12-19 · Link both published books and prepare Vox 0.1.0

The Vox Guide 0.1.0-39967b5b is live in First Pair 9ae870c.
Verified Modules 1.1.0-a4abbad3 is live in 4aed695. Verified all
37 hosted HTML pages and seven chapter assets against the builds.
The PDFs, EPUBs, artwork and iCloud copies agree. Both books link
to each other. The release README now points to the Guide and
the comparison. The final catalog check includes 54 books with
64 PDFs and EPUBs. The older Omnighost EPUB remains truncated on
the server. Its cover entry matches the correct image in the
valid local copy. It is separate from these editions.
Logs in _build/verified_oxcaml/firstpair-art, including
{vox,vermod}-{publish,all-readers,verified}.log, final-covers.log
and vermod-release-test.log. Both site checks passed. No active
builds. Mac release 7f2af5b7 matched clean Linux e70c0f83, 22 items
implemented in the design. Next publish the tested archives in
public/0.1.0, then replay the public tag with VOX_COMPARE_RELEASE.

## Checkpoint · 2026-12-19 · Check imprint annotations before publishing

Both Dune aliases and the installed package passed,
final-installed.log. The unpacked archive reproduced the Guide’s
output and 46 standalone claims in release-walkthrough.log.
The initial full Guide at 8bab75b passed its layout and art checks,
but a URI inspection found a stray backslash in the PDF publisher link.
Pandoc escapes markup inside the Typst template. Both books now
handle the escaped slash. The validators rejected the old PDFs,
press-negative-{vox,vermod}.log. Both mock imprints passed pdfinfo.
Mac release 7f2af5b7, clean Debian release e70c0f83 and public/0.1.0
unchanged. All paths under _build/verified_oxcaml. No live tests.
Next rebuild the two books, verify all four formats and publish
each in turn. Then tag and check the downloaded release.

## Checkpoint · 2026-12-19 · Prepare the public guide and cross-platform release

Mac release 7f2af5b7 and clean Debian release e70c0f83 passed at
d0da11b. The package 94d05dbc and proofs 849e05fe in public/0.1.0
match linux-final. Ten download tamper tests passed. Verified both
receipts and 2,222 samples plus 196 editor responses in
verify-0.1.0.log. Reports linux-runtime.log and linux-apps.log cover
564 samples with matching inputs and all four executable hashes.
Ordinary and annotated Linux executables match. At eight workers
C++ and Rattle finished sooner in all histogram pairs.
Mac install, the 512 policy cases and all five README snippets
passed. Installed CLI and release command identical. Overflow
reproduced V101, expected 1 versus compiled -1. Guide interior
passed 32 pages in guide-latest.log. Dune @vox passed. Running the standalone
alias and fast suite in 81431, final-installed.log. Independent unpacked
archive run in 99448, release-walkthrough.log. Logs under
_build/verified_oxcaml. No open code experiments. Next publish
the Guide and Vermod, add their links to the README, publish
v0.1.0 and replay the downloads from the tagged public checkout.

## Checkpoint · 2026-12-19 · Review cost and latency through the editor protocol

Public d0da11b, input fingerprint 6e678e82. Mac release 7f2af5b7
passed at one and eight jobs, editor-release.log. Restaged the final
package 94d05dbc and proof archive 849e05fe under public/0.1.0.
Checked all statements and rejected altered AnTT source and all five
changed negative controls. Editor trial passed 196 responses in 14
sessions, editor-pairs.log, against public 60811f0. The paired ratio
for repeated identical fixes was 0.495. Five corrupt editor reports
and five corrupt native reports were rejected. Independent Linux
gate session 96451, linux-clean-release.log, finishing standalone in
vox-ox9-0nxaq3pg. Next compare receipts and both archives, measure
Linux including Rattle and reinstall. All logs in _build/verified_oxcaml.
No uncommitted experiment needed. Books and release pending.

## Checkpoint · 2026-12-19 · Retype every supported file before the first proof

Public 60811f0 reproduced the pre-fix archives in a clean Mac
clone, mac-compare-public.log, receipt e30c1f5f. Linux switch and
Guide passed with OxCaml 5.4.0-ox9 and Dune 3.25.0, guide-switch2.log
and linux-guide-check.log. Clean clone in vox-ox9-0nxaq3pg.
The first empty-cache ordered.ml diagnostic failed V501 because its
.cmt was omitted. Fixed the list at its source. All nine units passed
from one clean workspace. Editor suite 10 tests passed, including
repeated invalid edits and changed locations, editor-cache-tests.log.
The old and corrected command logs are cold-ordered{,-fixed}.log.
Mac release with the editor fix started, session 53272,
editor-release.log. Old staged downloads and receipts are superseded.
Baseline editor timing 14.112s to first diagnostic, median 0.385s for
later errors and 0.763s for fixes under load, editor-before.json.
Uncommitted tools/vox_review.py measures through the LSP pipe. Next
compare both revisions, refresh both archives and run Linux release
and measurements. All logs under _build/verified_oxcaml.

## Checkpoint · 2026-12-19 · Measure the editor and test the published source

Baseline 60811f0 with release receipt 6387aad4, inputs 24f71567.
Public clone in the directory recorded by current-mac-source,
session 11904, mac-compare-public.log. Linux compiler 5.4.0-ox9
installed from the pinned opam repository. Dune 3.25.0 still building
in vox-ox9-0nxaq3pg, session 63516, guide-switch2.log.
Clean Linux clone at the same revision and downloads intact. Local
changes to ANTT.md and Guide clarify the prover decision and link to
Vermod 9fcd4f8. Editor trial with six fresh sessions and unsaved edits
started, session 31573, review-editor.log. All logs under
_build/verified_oxcaml. Check timings, then run the Guide on Linux and
confirm both archives against the Mac before publishing.

## Checkpoint · 2026-12-19 · Reproduce native measurements and test the noise control

Public Vox dbeafbb. Both aliases, installed package and native suite
passed in ordered-install-check.log. Source fingerprint 24f71567
on both systems. Mac six paired rounds and four 12-pair repeats
finished, ordered-native.log, runtime-hqqu58uo, identical .o, .cmx
and text 8b1697d9. On two noisy 36-domain workloads an identical
command on both sides gave median ratios 0.983 and 1.003 across
24 pairs, ordered-noise.log. All 1,658 samples verified offline, including warmups.
Five changed copies rejected. Mac release rerun with updated package README started
in session 24836, macos-release-final.log. Linux switch session 63516
is building the OxCaml backend in vox-ox9-0nxaq3pg, guide-switch2.log.
All logs under _build/verified_oxcaml. Vermod 9fcd4f8 built and tested
and passed its dry run. Next check Mac receipts and Linux examples,
replay, and measure the Linux client before publishing both books.

## Checkpoint · 2026-12-19 · Preserve visible prefixes under hidden insertions

Baseline f66636c. make vox-release JOBS=8 passed in 6m42,
ordered-release.log, receipt 50a83c5c. Full evidence 7bc1f560
and 38e18740, standalone 903d312f. Both AnTT kernels accepted
63 claims and the 46-claim subset. Lean checked three. Worker calls
0 and 368. Both archives reproduced byte for byte. Rerun before
publication to include the new aurox/README.md in the package.
make vox-ordered JOBS=8 passed 30 claims. TypeSec at 6ba6457
passed 512 policy cases, 2048 controls and 18,432 prefixes,
ordered-policy-extended.log. The 31-page draft passed layout
checks, guide-ordered-layout.log. Installation and examples including make vox-typesec passed.
Both Dune aliases and native suite started in session 58135,
ordered-install-check.log. Linux switch session 63516 compiling
ox9 in vox-ox9-0nxaq3pg, guide-switch2.log. Logs under
_build/verified_oxcaml. Next run paired native measurements, check
the public Linux clone and publish the books and release archives.

## Checkpoint · 2026-12-19 · Publishable proof inputs and Rattle comparison source

Vox ea68f93 plus tools/vox_release.py. make vox-release JOBS=8 in 6m39,
receipt 7712d37f, full evidence 97526853 and cbf3b1c2, standalone
6c01d246, 57+3 and 40 claims. Aurox archive 0fdfedd0, proofs d63b4b3a.
Both reproduced exactly. Changed positive and negative proof sources
rejected. Updated the installed Aurox package. Both Dune aliases and
the full fast suite session 85451, vox-install-check.log. Linux tools
passed an AnTT and Lean replay in guide-prover-test.log. Existing
Rattle compiler matched the locked driver and verdict bea3aac3.
Linux switch session 63516 in vox-ox9-0nxaq3pg, guide-switch2.log.
All logs under _build/verified_oxcaml. Separate typesec-pilot scratch
with 512 policy cases, 18,432 ordered prefixes and three initial proofs,
select-one.log. Next test the Guide from a Linux clone, then measure
and publish both books and the verified 0.1.0 assets.

## Checkpoint · 2026-12-19 · Prove the four-byte scan and compare against the original loop

The clean make vox-check JOBS=8 passed in 1m47 with 57 AnTT and
3 Lean claims. Evidence a3fb4b65 in _build/verified_oxcaml,
four-full.log, 711 native checks and 27 histogram mutations.
Runtime controls and two twelve-pair repeats passed, four-native.log.
Recomputed 32 summaries in runtime-ekwgp9ir. Eight-job time ratios
against runtime-ze_vtei2 are 0.761 and 0.883. Object files and text
match within each version. Linux switch 63516, guide-switch2.log in
vox-ox9-0nxaq3pg. The Rattle driver reproduced with its lock file
and the private Bazel server is shut down. Pending tools/vox_release.py
proof archive and vox/bench/rattle comparison. Next run the release
gate on the revised library and compare in Linux.

## Checkpoint · 2026-12-19 · Reproduce and verify the Aurox release archive

The first make vox-release JOBS=8 passed in 6m26 on the Mac.
Logs under _build/verified_oxcaml/release-pair.log. Receipt ee9d7735,
full evidence 404cc92b and 4cc10ba6 with matching observations, pool
calls 0 and 368. Standalone 45d4dd99. The archive reproduced exactly
(fcb81497) and the packager rejected an edited source. The release
is still private pending comparison and publication. Baseline b1ab30b.
Rattle runtime/program in rattle-build passed with binary bea3aac3,
16 cases matched, runtime-rattle.log and rattle-driver-export.log.
Clean Linux switch session 63516 in vox-ox9-0nxaq3pg, guide-switch2.log.
Next check the four-byte variant from grouped-loops.log, repeat the
paired native measurements and make vox-release after final changes.

## Checkpoint · 2026-12-19 · Record the native comparisons and repeat the noisy cases

Six pairs after warmups on 2a9156b, 21 cells in 4m39, all answers
and errors correct, five complete object and cmx pairs and program
text identical. See runtime-six.log, runtime-ze_vtei2/report.json.
All four native ratios outside 7.5% repeated with 12 pairs, log
runtime-repeat.log and repeat.json in the same directory. All 25
summaries recomputed from samples before publication. C++ is faster
at every worker count. The median eight-job B/A is 1.888 and 1.875.
Investigate an alternative loop with equivalent guarantees. The Guide
must include these results before publication. Linux opam 63516 in
vox-ox9-0nxaq3pg and Rattle theorem session 94004 in rattle-build
are live. Logs guide-switch2.log and runtime-rattle.log under
_build/verified_oxcaml. Last proof baseline deb31b13. Untracked
tools/vox_release.py implements the next combined gate.

## Checkpoint · 2026-12-19 · Compare ordinary and annotated native builds

Baseline adf4c75. Eight benchmark regressions passed. The smoke run
at 1, 8 and 36 requested domains passed 21 cells including C++,
runtime-smoke.log and runtime-32u_h72_/report.json. Five full .cmx
and .o pairs and linked text matched. Consecutive Dune calls pruned
the annotations, fixed with one capture. Independent paths embedded in
DWARF obscured the comparison, fixed with fresh trees at one path.
The first complete binaries differed only in the Mach-O UUID and seven
N_OSO symbol timestamps. gc_stats did not retain the full joined worker
counts. Separate Memprof samples at rate one covered the 256 private
tables and measured about 12.1 MB for the reader at each worker count.
See runtime-alloc.log. Latest proof baseline deb31b13 predates the
capture target change. Next run six pairs and repeat the release gate.
Bazel 94004 in rattle-build, runtime-rattle.log, and the clean compiler
install 63516 in vox-ox9-0nxaq3pg, guide-switch2.log, are still active.
Logs are under _build/verified_oxcaml.

## Checkpoint · 2026-12-18 · Build the Vox Guide from tested programs and the live design

Vox 42abb74 plus the source manuscript, examples and book layout.
The Guide test passed with its own temporary install and Findlib
configuration including only Aurox and the standard library, after
adding the frequencies target and the threads package search path.
See _build/verified_oxcaml/guide-package4.log. The PDF interior passed
the geometry check in mock-layout4.log. The checked Intel Mac guard
matches the installed source, guide-mac-patch.log. Corrected the opam
overlay pin after afddc833 lacked ox9. The second clean Linux install
at 5ff118a6 is compiling the initial OCaml stage. Session 63516,
guide-switch2.log, vox-ox9-0nxaq3pg. Bazel core and std theorems in
94004, runtime-rattle.log, /tmp/leanox-vox.0nXAq3Pg/runtime/program in
rattle-build. Both runs are live. Last full gate deb31b13 predates
the new Make target. Next verify the full book, implement paired
native and cross-language controls, and replay before release.

## Checkpoint · 2026-12-18 · Choose AnTT for edit iteration and retain Lean for replay

The controlled comparison on ac898a5 plus this harness finished in
11m15. See VOX_BENCHMARKS.md and benchmarks/0.1.0/provers.json.
The six pairs exclude warmups. Raw logs in _build/verified_oxcaml/
comparison-mgpfbj1d. The stricter parser's four tests passed. Replaying
all 140 samples reproduced every published number. All edits preserved
the public types, both AnTT kernels ran each time. The release check
passed at eight jobs with 55 AnTT claims and 3 Lean claims in 113s.
after-prover-edit.log, evidence deb31b13, vox verify passed.
Rattle's scratch histogram uses the running rattle-build compiler under
/tmp/leanox-vox.0nXAq3Pg/runtime/program. Bazel session 94004,
runtime-rattle.log. No restart of the user bootstrap. The live Rattle
and Talmud covers matched the replacements and the iCloud originals.
The untracked example clients are for the Guide. Next test the fresh
Linux setup, compare native builds and publish the Guide and Vermod.

## Checkpoint · 2026-12-18 · Use the supplied Vox covers

All three images match the corresponding iCloud originals. Both
portraits passed OCR and visual review for chiefscientist.org. Latest
code f923214, full gate 79cf540a, standalone 0f22ae71. No pending Vox
processes. Publication logs for related covers are under the ignored
_build/verified_oxcaml/firstpair-art directory. Next finish the controlled
comparison, guide, Vermod example and release checks.

## Checkpoint · 2026-12-18 · Aurox public parallel arrays

Vox f4c9c47 plus this change passed make vox-check JOBS=8, 79cf540a,
55 AnTT claims in both kernels, three Lean claims. The installed client
sums ten squares to 285. Both the isolated @aurox alias at eight workers
and one-worker standalone replay passed 38 claims, 0f22ae71. Rejected
forged pools, two signature edits and twenty histogram edits. Native
tests cover 168 array batches, 216 histograms and adversarial slices.
See _build/verified_oxcaml/api-{release,install,client,mutations}.log.

Six alternating pairs vs f4c9c47, one warmup, 24 pooled counts of 8 MiB
uniform bytes, grain 65536, release profile on a busy Intel Mac.
At 1 worker min/median seconds 0.618/0.699 to 0.410/0.426. At 8,
0.116/0.136 to 0.086/0.110. Median paired time ratios 0.631/0.848,
retired instruction ratios 0.614/0.622, coordinator allocation ratios
1.000/1.024, RSS ratios 0.997/1.005. The range guard and proof justify
the private loop accesses. See api-final.log and api-final-runs.json.
No Vox jobs running. Next commit supplied cover artwork separately.
Continue with comparisons, the two guides and release controls.

## Checkpoint · 2026-12-18 · Vox Guide artwork checked

After a1df743 both portrait covers passed OCR for chiefscientist.org.
Only the printed line at (181,1475), size 401 by 43, differs in decoded
pixels from the supplied artwork. Kept the wide banner unchanged.
See _build/verified_oxcaml/cover-page.cjs for the comparison. First Pair,
Vox and Vermod passed the Git publishing preflight. Latest verified
code remains 9bd67f1b, no active processes. Next add the public
initializer. Use the corrected artwork when building the guide.

## Checkpoint · 2026-12-18 · Editor feedback and native witnesses

After f28ba9e, make vox-check JOBS=8 passed in 97.40 s, evidence
9bd67f1b verified. Six editor and eleven integrity tests passed, as
did 54 AnTT claims and three Lean controls. Reinstalled the aurox
package and command. See _build/verified_oxcaml/{diagnostics-final,
diagnostics-install,editor-fail,lsp-live,editor-small}.log.
Changing the formula failed the release with V101, compiled -1 and
no new evidence. Real LSP pipes agreed in both projects. The earlier
--run dependency omission is fixed. A six-pair experiment reduced warm
response medians from 0.877 to 0.352 s. See editor-pairs.json. Cold
diagnostics now keep a single 30 MB dependency set instead of 68 MB per
rebuild. No live Vox processes or uncommitted experiments.

Next expose Aurox.Parallel.init with an abstract pool for 0.1.0.
Build the Vox Guide and update Vermod. First Pair and Vermod passed
publication preflight at 03a3e8d and 9aa46a1. The Spinoza baseline
passed using Vermod's isolated clone, vermod-baseline.log. Both supplied
covers need the correct chiefscientist.org address before publication.
Keep LeanOx unchanged. Complete comparisons and release replay.

## Checkpoint · 2026-12-18 · One aurox package with an installed vox command

After ade1394, the root Dune @vox check passed 54 AnTT claims and
three stock Lean claims in 83.24 s. A separate client passed the
37-claim @aurox alias in 72.82 s. The standalone driver ran with
one worker and returned identical JSON from check and verify.
See _build/verified_oxcaml/{external-cli,vox-dune-fresh,aurox-dune}.log.
Normal shell check -j 8 took 92.77 s. Evidence 20586264 also passed
offline verification. See plain-cli.log. The aurox library and vox
command installed into the 5.4.0+ox switch. A new ~/.local/bin/vox
link points to the switch binary. No shell startup change. The CLI
reads the ignored _build/verified_oxcaml/tools.json on this host.

The user's bootstrap exited 0, stages 4 and 5 equal. Use build/rattle
f33002fb in the rattle-build container for comparisons. No active
Vox jobs or uncommitted experiments. Next build the editor diagnostics
and witnesses, then finish benchmarks and the replayable release.

## Checkpoint · 2026-12-18 · Vox checked evidence publication

After f3e22e0, make vox-check JOBS=8 passed in 86.91 s, build
940b933d, evidence f93f832c. See _build/verified_oxcaml/publication-retry.log
and evidence/f93f832c*/check.log. First trial caught a namespace
reset affecting Lean's printed Min.min. Both audits now use full names.
54 AnTT and three Lean statements matched the reviewed lock.
139 import records matched compiler interfaces. Nine evidence tests
passed, including real prover admissions and a subprocess timeout.

make vox-verify passed. The local _build/verified_oxcaml/tamper.py
rejected eight damaged or stale cases on copies without changing
the previous result (tamper.log). No active Vox run or uncommitted
experiment. Next implement the vox-cli package, its vox command, Dune
and editor checks, then benchmarks and replayable release.

## Checkpoint · 2026-12-18 · Dedicated Vox checkout and artwork

Work on main in the separate Vox checkout. Its only remote is vox,
querygraph/vox. The LeanOx checkout is clean on native-frontend
at its original split point 39cb9f7. The previous README is preserved
byte-for-byte in LEANOX.md. All three vox-* PNGs matched their original
bytes. The README command produced 0a 1, 6f 2 and 7a 1.

Baseline e861ae3 passed the 54-claim gate. A clean single-worker
make vox-histogram also passed in 51.87 s, see
_build/verified_oxcaml/histogram-standalone.log. No live Vox jobs.
Changes to vox/antt.sh and check.lean.in, the review policy and lock
are in progress. Next finish checked evidence and replay publication.
Leave the Rattle bootstrap and native frontend work undisturbed.

## Checkpoint · 2026-12-18 · Vox V4 Aurox histogram

After 77a040b, make vox-check JOBS=8 passed in 93.03 s at build
3bee0f46. See _build/verified_oxcaml/histogram.log,
applications-dcle353v/{result.json,log} and lean-gi_1kond/log.
All 54 claims replayed in both kernels with no AnTT axioms. The four
reordered programs failed at their named statements. Six evidence
tests passed. The linked histogram had 216 comparisons, 16 further
typed mutants and a separate standalone installation and CLI test.
The normal suite passed (after-aurox.log). No active Vox run or
uncommitted experiment. The user's Rattle bootstrap is separate.

Next package the combined proof as atomic, auditable evidence, ship
Dune and editor integration and measure the proof and application
workloads. Keep the existing frontend work paused.

## Checkpoint · 2026-12-18 · Vox V3 string reader

After 1c30707, make vox-check JOBS=8 passed in 72.37 s. See
_build/verified_oxcaml/reader.log, reader-mw0kf4ny/{log,result.json}
and lean-gzq8h049/log. Forty-one claims replayed in both kernels with
no axioms. Both reordered programs were rejected. All 14 new typed
mutants and the integration suite passed. The normal release suite
also passed (after-reader.log). No production library change. No
live Vox jobs or uncommitted experiments. The old native frontend
failures remain unrelated.

Next implement the Aurox histogram as an external client using two
implementations of a scheduling signature, followed by the editor,
controlled comparison and release checks. The bootstrap is the user's
separate job. See the native unit and V1 notes below for Linux paths.

## Checkpoint · 2026-12-18 · Vox V2 pool

On 475ca01 plus this checkpoint, make vox-check JOBS=8 passed in
68.50 s. See _build/verified_oxcaml/pool.log, lean-ekfv2ff_/log and
pool-y0jti3gx/{log,result.json}. Both kernels replayed 24 audited
claims, no axioms. Six evidence tests, 21 isolated typed rejections,
three compiled arithmetic counterexamples, the dispatcher probe and
the generated endBatch/waitZero mutation passed. The standard wrapper
supplies the coordinator worker. Custom adapters require their own proof.

No active Vox sessions or tracked experiments. The next target is
make vox-reader. Record.Invalid is data until consumption, so test the
first error at the emit boundary. Keep earlier frontend failures and
the independent bootstrap separate. See the native unit and V1 notes
below for private development and Linux paths.

## Checkpoint · 2026-12-18 · Vox native units

Vox development is on vox-main, tracking vox/main. The previous
verified baseline was 39cb9f7. make vox-check JOBS=8 passed in 76.74 s
including 3.08 s for ten isolated inspector rejections, three compiled
arithmetic mutations and the replay of 18 AnTT claims and Lean arithmetic.
See _build/verified_oxcaml/unit-recheck.log and lean-jqu7_x4n,
init-8vpcoc5p and mailbox-jtfkg0wu there. The failed unit-check.log
prompted the fix to re-infer implicit signatures after a portability
change. Release code and default build unchanged. No live Vox jobs.

Next check the real pool. The scratch tree in dev-path keeps native
annotations under annots. Existing Rattle binaries are in the V1 entry.
For V1 controlled measurements a checksum-verified stock Linux Lean
4.37.0 lives in /tmp/leanox-vox.0nXAq3Pg/lean-4.37.0-linux/bin in the
same container. Wait for quiet CPUs before timing. Leave the user's
bootstrap alone. Earlier native frontend failures remain separate.

## Checkpoint · 2026-12-18 · Vox mailbox model

After ea401f7, `make vox-check JOBS=8` passed on a single capture.
The checker replayed twelve initializer and arithmetic claims and six
abstract mailbox claims in both AnTT kernels without axioms. Stock
Lean replayed arithmetic with its documented axiom policy. The linked
dispatcher probe exercised 96 batches and 368 worker calls across seven
workers. Release tests passed again with the default verifier settings.
Logs under _build/verified_oxcaml/ include mailbox-check.log,
lean-zw60ym8z/log, init-7wt97a49/log, mailbox-a2kcoi3z/log and
leanox-mailbox-test.log. No live Vox jobs or uncommitted experiments.
The native frontend failures below remain outside these checks.

Next check the actual pool's typed control flow against the mailbox
model. Require the lock on posting and completion, waiting until zero
even after main fails, then reset, reuse and shutdown. Keep custom
dispatchers out of scope until each has a contract proof. Run
`make vox-check JOBS=8` with the existing Linux binaries in V1 below.
The independent Rattle bootstrap is user-managed.

## Checkpoint · 2026-12-18 · Vox fresh domains

On 5d8c74e plus this checkpoint, `make vox-init JOBS=2` and
`make vox-check JOBS=8` passed. The combined gate checked 12,552
compiled cases, eight slot and worker mutations, five evidence tests
and 3,171 schedule states. Stock Lean replayed the arithmetic.
Both AnTT kernels replayed twelve claims without axioms. Default
`dune runtest --profile release -j 4` passed with LEANOX_MAX_DOMAINS=8.
No live Vox jobs. Logs in _build/verified_oxcaml/ under init.log,
check.log, lean-6cbfjdvd, init-1f_t91n1 and leanox-test.log. The separate
native frontend failures below were outside these checks. Use the
existing AnTT binaries in the V1 entry. Leave the user's bootstrap alone.
Next prove dispatcher synchronization and reuse. The fixed structure
translation, callback contract, successful fork and join, atomicity
and visibility remain explicit assumptions.

## Checkpoint · 2026-12-18 · Vox sequential slots

On ccf06e4 plus this checkpoint, `make vox-slots JOBS=2` passed.
See _build/verified_oxcaml/slots.log, slots-7u_nt2h_/log, capture.json and
model.json. Both kernels replayed four theorems without axioms. The
native probe exercised 24 configurations each at one and eight requested
workers. All three slot mutations failed as expected. No live Vox jobs.
Next test the uncommitted ownership draft in _build/verified_oxcaml/Claims.antt
with the generated arithmetic and the Linux paths in V1 below. The
native frontend failures remain unchanged. Leave the user's bootstrap alone.

## Checkpoint · 2026-12-18 · Vox

Vox names the verifier. Aurox is its ecosystem and the name of its
aurochs avatar. After 5b68b05 the working tree uses vox/ and make vox-*.
The renamed build passed make vox-compare ROUNDS=1 JOBS=8, log
_build/verified_oxcaml/vox-compare.log. No live Vox jobs. Uncommitted
V2 drafts are in vox/proofs/Slots.antt and _build/verified_oxcaml/slots-dev.
The user's separate bootstrap remains outside this task.

## Checkpoint · 2026-12-18 · Aurox naming (superseded)

The AnTT and OxCaml project is now Aurox. After 502c489 the rename
passed `make aurox-compare JOBS=8 ROUNDS=1` (aurox-compare.log and
comparison.json under _build/verified_oxcaml/). No live LeanOx jobs.
Existing `vox-*` aliases preserve V0 and V1 commands. The uncommitted
aurox/proofs/Slots.antt draft passed an elaborator check with a warm
cache. Next replay with both kernels and a fresh cache. See Linux
paths and native frontend failures below.

## Checkpoint · 2026-12-18 · V1 arithmetic replay

`make vox-compare JOBS=8 ROUNDS=1` passed at one and eight workers
on 193680a plus this checkpoint. Logs and generated sources under
`_build/verified_oxcaml/` with compare.log and comparison.json. All
12,552 compiled calls, source mutations, evidence tests and four
kernel replay runs passed. This was a functional run. No speed verdict.
Next adopt Aurox as the project name, then prove slot ownership and
ordered gather. No live LeanOx processes or uncommitted experiment.
Native frontend failures are unchanged.

Use ANTT_CONTAINER=rattle-build, ANTT=/workspace/rattle/build/cargo/release/antt
and ANTT_CORE=/tmp/leanox-vox.0nXAq3Pg/release/antt-core. The latter
is temporary inside the Linux container. Use the existing bootstrap
frontend. Do not interfere with the user's separate Rattle bootstrap.

## Checkpoint · 2026-12-18 · AnTT setup

Only antt-core was missing. Session 52590 produced it. Stopped the
redundant frontend compile after successful replay with the existing
frontend. See antt-release.log and antt-7iiiomvf/log. The offline
attempt lacked mimalloc. Both setup sessions have ended.

## Checkpoint · 2026-12-18 · V1 model

After abf8644, `make vox-model` passed 12,552 calls. The fresh model
and capture share a build identity under _build/verified_oxcaml/
(model.log, model.json and capture.json). No proof verdict yet. Next
generate prover inputs from the model and check both contracts. Linux
AnTT build session 52590 is still compiling. Paths below.

## Checkpoint · 2026-12-18 · V0 complete

`make vox-capture` passed. See `_build/verified_oxcaml/capture.json`.
One loaded run took 11.78 s clean and 5.55 s after a literal edit,
195,821,568 bytes largest child RSS, 9,547,028 snapshot bytes and
345,893 native annotation bytes. The probe returned [0, 2) and the
mutant count −1. The stale and shadow tests failed as intended. No
production code changed. Next build `make vox-model` on these trees.

Independent AnTT release build in rattle-build, session 52590, target
/tmp/leanox-vox.0nXAq3Pg, log _build/verified_oxcaml/antt-release.log.
The offline attempt missed mimalloc (antt-build.log). Check the process
and log before restarting. Native frontend failures remain as below.

## Plan · 2026-12-18 · Verified OxCaml V0

[VERIFIED_OXCAML.md](VERIFIED_OXCAML.md) is now the build plan. This
documentation checkpoint follows `6d43ef6` on `native-frontend`. The
baseline in [Start here today](VERIFIED_OXCAML.md#start-here-today)
passed with stock Lean 4.37.0 and OxCaml 5.4.0+ox. The temporary build
produced `parallel.cmt` and printed
`bits=63 chunks=1 range=[0,2) changed=-1`. No retained experiments,
live jobs or logs from this check. No AnTT run or implementation proof.

Next rerun that block, then implement V0's `make vox-capture` under
`verified_oxcaml/` against the actual release build. This target does
not exist yet. Leave the shared LeanOx modules and Vermod pin alone.
Native frontend work remains paused at the `keepDataGoal` differential
described below. The previous test results and log locations still apply.

## Resume · 2026-12-18 · AnTT review

[ANTT.md](ANTT.md) reviews anthropics/rattle at `3237c149` against
`native-frontend` at `6de387a`. No change to the Lean milestone, code or
build. The scheduler boundary check with OxCaml 5.4.0+ox passed for
`n = 2`, `grain = max_int`. The deliberately changed count returned −1.
No AnTT run, retained experiment, logs or live jobs from this review.
The proposed next check is a fresh x86-64 Linux replay of the scheduler
arithmetic obligations and the overflow mutation in both AnTT kernels.
The native branch remains paused with the `keepDataGoal` differential
below. See the existing resume notes for logs and stock replay.

## Branch status · 2026-12-17

See [NATIVE.md](NATIVE.md) for the native frontend design.

- `native-frontend` is paused at pushed commit `1d427a5`. The Lean
  4.37 port passed `make test` at `9170f25`. The custom discharger
  work compiled and the eight-domain native smoke test checked 1,189
  declarations with zero errors. The full Mathlib comparison for the
  custom cases stopped at `keepDataGoal` in `use-custom-test`. Both
  frontends accepted the definition, and the emitted body or metadata
  differed. The remaining cases were not reached.
- `line-by-line` starts from `9170f25` in
  `/Users/alexy/src/leanox-line-by-line`. This experiment follows
  the pinned Lean source function by function. Start with
  `Lean.Elab.Frontend.processCommand` and its sequential command loop.
  Preserve command order, parser state, messages and elaboration context.
  Keep parser and elaborator implementations behind module interfaces so
  they can be translated individually and compared against the same
  stock Lean source. Validate each translation against stock before
  replacing a working frontend path.

## Resume here · native-frontend · Lean 4.37.0

The native frontend is the primary path on this branch. Use
PATH="$HOME/.elan/bin:$PATH" and LEANOX_CACHE=off. The pinned Lean release
is 4.37.0, commit 8ace68f13a4e. Logs and the Mathlib checkout at b19a33d
are under /private/tmp/leanox-native-9ac0.

Next reproduce the remaining stock source failures with the repeatable
--module flag in test/stock.py. Std.Http.Internal.Encode needs scoped
instances and EprConfig needs structure inheritance. Std.Http.Data.Method
and Request exhibit append inference errors with the scoped instance.
The next tactic work should preserve the import availability model and
extend use with additional Mathlib forms one at a time.

make test passed on commit 9170f25 (checkpoint-test). The binary oracle
previously passed in olean-corrected. The exact native tactic build
passed use37-graph and compare-mode-test. Consult terminal verdicts or
live processes before restarting. The independent compiled-frontend
Mathlib build is in a separate stage.

Commit 1d427a5 adds use (discharger := tactic) for closing proposition
goals with existing native tactics, plus discharger := skip to leave the
goal open. The default discharger is limited to propositions. The build and native smoke test passed. See use-custom-test for the
full Mathlib comparison. The Mathlib fixture now checks negative cases
independently. Stock Lean accepted the new positive examples, including a remaining
non-proposition goal (use-custom-data-stock). The fast parser and kernel
smoke test uses a minimal local provider in use-custom-fast.

## Checkpoint · Lean 4.37.0 and native witness tactics

- Regenerated the trusted snapshots and centralized the Lean version and
  commit. Read and write v4 compact regions, serialize the two constant
  tries and export instance summaries for stock Lean.
- The header oracle matched 2,484 headers and 11,078 imports. The kernel
  checked 224,592 declarations from Lean.olean with zero errors at eight
  domains. The binary oracle passed, including stock import of a generated
  SizeOf instance and the prefix-name regression.
- All 230 facades passed. The first 183-module stock rerun reported 123
  passes and 60 failures, including failed batches. Subsequent isolated
  replay matched both signature and definition body for InstantiateMVarsS
  after named record patterns were added. Four direct errors remain.
- Lean and LeanOx agreed on the Mathlib use witness fixtures at one and
  eight domains, including the negative case. The theorem statement
  comparator matched the emitted declarations. Both frontends exposed use
  through public forwarding imports and hid it through private ones.
- Three interleaved Init comparisons against the earlier 4.37 reader
  baseline gave median instruction ratios A/B of 0.999 and 1.003 at one
  and eight domains. Paired wall-time ratios ranged from 0.743 to 1.208
  and 0.797 to 1.035 respectively on the busy host. These timings do not
  establish a speed difference.

## Previous main-path handoff · 2026-12-16 21:20 PST

**Native front end frozen (GOAL.md, 890afad).** Coverage work is full
Mathlib on Lean's front end; speed work is the AOT runtime.
An independent agent may resume it on branch `native-frontend`
(from 2744f4c) under the brief in GOAL.md.

### Live: full Mathlib on Morrobay

Started 21:15 PST from 890afad, x86_64, 16 jobs, with
`tools/full_mathlib.py` (roots Mathlib plus the earlier 22). Stage
M=~/.cache/leanox-ZLz3dWw9/mathlib-DTpPc66j on morrobay: log $M/full.log,
output $M/full, reused base $M/complete2107 (accepted on x86_64).
The graph has 9,117 modules, 2,107 reused. Early modules took 6-9x
stock Lean's time, all `same`. Check `pgrep -f full_mathlib` (or
`fullmathlib.py`) there before restarting. Reduce jobs if a Talmud
replay starts. Do not run dune there without LEANOX_AOT=1: it deletes
the AOT runner. Morrobay @runtest passed except verified_access, which
cannot find parity.exe (environment, not LeanOx).

**Coverage first.** Defer compilation speed. Work in checkpoint/simp-index.
Leave .claude/ alone. Do not clean _build. The paths below use
`B="$PWD/_build/mathlib436/real-6539a94"` from the repo root.
Native tests cover 408 distinct installed files with stock dependencies.
The parser reads 489/2,419 sources, 262 with declarations.
The IR compiler coverage is tracked separately.

### Native coverage and machines

7b9c0ba passed the main 183 (62 Init, 50 Std, 71 Lean) in $B/prio60-full,
plus @runtest, test/olean.sh and the adversarial exports ($B/prio60-*, adv60). dc896c1 passed the 225 import
modules ($B/prio39-facades). 34 main modules check full public
manifests and SInt checks the full private manifest with an empty
public view. Stock dependencies remain.
Capitola ran both suites. Morrobay was at 58f7c42 with
no LeanOx job when checked over SSH. No remote changes. Both suites
support --shard INDEX/COUNT with a common batch size and plan.

Run make check-stock and make check-facades with JOBS=6 STOCK_WORKERS=3
and STOCK_BATCH=12 and 20 respectively. Of 2,013 remaining files,
1,930 fail parsing and 82 parse with declarations. The last file,
Lean/Elab/ConfigEval/MetaInstances, misparses ensure_eval_term_expr_instances
as part of open Meta Term and fails namespace resolution.

Monadic/Empty still lacks 12 generated match equations and splitters.
Source structures cannot use extends: the parser rejects it, so parents
come only from imported StructureInfo.
Reader's two missing helpers are instMonadAttachReaderTOfMonad.match_1
and ._proof_1. Compare with $B/list49.lean and $B/diffdefs.lean.
$B/prio39-Operations-package has Int vs Nat in ofScientific.
At Init/Data/BitVec/Package.lean line 32, no_index is an annotation
(Lean/Elab/BuiltinNotation.lean:551). Preserve its effect on simp
discrimination keys when implementing it.
Reuse $B/private-names.lean and $B/firstdiff.lean.
The primary Int and UInt instance bodies differ from stock.

The quantified dictionary fix advances
Init/System/FilePath to line 213 (some 0 on String.Pos.Raw) and
Std/Http/Data/Headers/Basic to a missing $dot1 type at line 53.
See $B/prio13-FilePath and $B/prio13-Basic. Disk had 18 GiB free.

Init.Data.Format.Instances lacks instToFormatProd.match_1. The bodies
of List.format and instToFormatArray differ from stock.
Init.Data.Zero still lacks npowRec.match_1 and nsmulRec.match_1.
Compare the installed signature with lean --run "$B/npows.lean"
"$(lean --print-libdir)/Init/Data/Zero.olean". See $B/fmtcheck.lean for String.toFormat.

### Mathlib comparison complete for this closure

No live Mathlib runs. Session 79923 exited 0.
$B/finishwide.log and $B/complete2107/compared-library.json are the
current evidence. Preserve complete2107/ours and complete2107/theirs.
The manifest contains 1,703 Mathlib modules and 404 dependencies. All
2,100 prior fingerprints match wide. To extend again use a fresh
destination, $B/widerunner and --extend "$B/complete2107", retaining
all roots in $B/finishwide.py. Check available disk first. A stock
client emitted a deprecation warning for Mathlib.Data.Real.Basic.
Keep the existing root in the graph for reuse. Full Mathlib remains open.

### Coverage runs

Check the logs even if session handles expire.

- Session 21801 finished with one failed job in wide.log and six blocked.
  The 2,100 completed pairs passed both comparisons (186,562 logical,
  172,477 IR declarations). Uncached checking of 18 maximal roots accepted
  361,430 declarations with four axioms on six domains. Keep wide intact
  as the verified extension base. Never enable IR for proof checking.
- Finished session 61807, probe.py, probe.log. 94 failed. The frozen 2c19f54 binary
  probes 113 files from the former 148-file plan. 113 results,
  19 passes, first ten included in 16ef8ac. Probe output
  lives in probe-2c19f54. A new code revision needs a fresh output
  directory. Passes after those first ten require signature checks
  unless explicitly recorded above.

  - Lean/Meta/Tactic/Grind/Order/OrderM
  - Lean/Meta/Tactic/Grind/Order/Util
  - Lean/Meta/Tactic/Simp/BuiltinSimprocs/Util
  - Std/Data/DHashMap/RawDef
  - Std/Data/DTreeMap/Raw/Iterator
  - Std/Data/Internal/List/Defs
  - Std/Data/Iterators/Lemmas/Consumers/Monadic/Set
  - Std/Data/TreeMap/Raw/Iterator
  - Std/Http/Data/Method

### Checkpoint history

## 2026-12-16 · Std empty iterator lemmas

7b9c0ba (Codex's work, reviewed and verified by Claude) replays
Std/Data/Iterators/Lemmas/Producers/Empty and its monadic sibling.
Field_lookup now serves both Native and Quantifier trial applications.
183/183 stock modules pass ($B/prio60-full). Sixteen interleaved runs
of 1,500 dot-call definitions and 1,500 named-argument theorems against
5af201f gave 0.314/0.319 to 0.316/0.319 s minimum/median on one domain
and 0.128/0.131 to 0.127/0.129 s on eight: no change.

## 2026-12-16 · Nested callback binders in Reader

370c2d2 passed 181 installed modules ($B/prio49-full), then added
nested NDJSON emission and a round-trip check. Final prio50 passed
@runtest, test/olean.sh and Reader replay. Reader matches seven source
signatures (four after universe normalization), three bodies and six
registrations per view. Two generated helpers are absent. Rank.lean
in $B/rank-src also matches stock on its signature and body. The
union of full181 and facades225 has 406 distinct paths.

On Capitola six alternating uncached pairs (prio45 to prio50) of
1,200 method calls took 135/135 to 132/135 ms minimum/median on six
domains and 196/198 to 196/198 ms on one. Four pairs checking the
35,433 declarations of Init/Data/SInt/Package took 466/471 to 461/465 ms
and 1765/1885 to 1778/1838 ms respectively. Median peak RSS changed
from 378.6 to 372.3 MiB and 299.9 to 302.6 MiB. Minor words after
load rounded to 4M more often than 3M ($B/large-check*). No clear
elapsed regression. Keep an eye on metadata allocations.

## 2026-12-16 · Lawful monad lifts and proof projections

a0f130b passed release @runtest, test/olean.sh and the 180-module suite.
Init/Control/Lawful/MonadLift/Basic replayed all 16 declarations.
All public signatures, ten generated definition bodies and four
registrations in each view match. The union of full180 and facades225
has 405 distinct paths. No change to the import-only suite.
Six uncached alternating pairs on Capitola (prio40 to prio45) for
120 proposition structures gave 129/132 to 127/129 ms minimum/median
on six domains and 162/164 to 160/162 ms on one. Median peak RSS was
90.1 to 89.5 and 49.6 to 49.1 MiB. For 1,200 method calls, six domains
gave 135/137 to 133/138 ms and one gave 195/199 to 196/200 ms.
Median peak RSS was 93.3 to 92.7 and 56.2 to 56.4 MiB. Treat as noise.

## 2026-12-16 · Receiver types under abbreviations

407fde7 replays Lean/Elab/Tactic/Grind/Anchor with a matching public
signature. Body differs in two let nondep flags and conditional
join point lowering ($B/anchor-diff). Release @runtest, test/olean.sh
and all 179 main modules passed. The union of full179 and facades225
has 404 distinct paths. On Capitola six alternating uncached pairs
of 1,200 method calls (prio39 to prio40) took 138/140 to 133/137 ms
minimum/median on six domains and 198/201 to 199/202 ms on one.
Median peak RSS went from 94.0 to 93.5 MiB and 56.1 to 56.2 MiB.
These differences are small enough to be noise.

## 2026-12-16 · Private signed integer orders

dc896c1 runs Init/Data/SInt/Package at standard fuel. All 55 private
signatures match, plus five private and zero public registrations.
No claim of identical proof bodies. Both installed suites passed with
403 distinct paths counted directly from logs. For frozen binaries use
--headers _build/default/tools/check_headers.exe with --facades.
Release @runtest, repeated simp edit regression and test/olean.sh passed.
On Capitola, six alternating uncached pairs of 1,200 records (prio26
to prio39) gave six-domain minimum/median 125/128 to 122/125 ms,
median peak RSS 90.6 to 89.9 MiB. One domain gave 175/177 to 174/175 ms,
54.8 to 54.7 MiB. Treat these small differences as noise.

## 2026-12-16 · Automatic fields in imported structures

77ba6f5 passed @runtest, test/olean.sh and all 177 stock modules
($B/prio26-{tests,olean,full}). Int and UInt packages match all
66 public signatures and six instance entries in each view. No claim
of body equivalence. $B/prio26-coverage.tsv equals prio8. The union
of $B/full177 and $B/facades225 has 402 distinct paths.
Six uncached interleaved 1200-record pairs on Capitola (prio13 to
prio26) took 128 to 127 ms median on six domains and 178 to 176 ms
on one. Median peak RSS was 90.8 to 90.6 and 55.0 to 54.6 MiB.
See $B/records-ab. This is a synthetic record workload only.


## 2026-12-16 · Preserving nondep

b801037 separates the mechanical Term.Let change from the automatic field
work. Tested together in prio26. @runtest and test/olean.sh passed,
including a dedicated assertion on interning and kernel equality in
primitive_test.ml ($B/let-test). This restores the have annotation in
the imported type of Int.instLinearOrderPackage._proof_6. The packed
kernel checker still erases this metadata. Counts unchanged.


## 2026-12-16 · Imported inherited record literals

7543ffb passed @runtest, test/olean.sh and 175 stock modules on Capitola
($B/prio18-tests, $B/prio18-olean, $B/prio18-full). Nine signatures,
the point body and a conflict rejection in test/inheritance.sh.
Select the ordinary constructor for directly supplied fields or parent
instance synthesis, including LawfulEqCmp. Native extends syntax and
automatic field tactics remain separate work. No change to stock counts.


## 2026-12-16 · Delayed quantified instance goals

3aafdac passed @runtest, test/olean.sh and 175 stock modules on Capitola
($B/prio13-tests, $B/prio13-olean, $B/prio13-full). The Delayed test
failed under prio8 and replayed 25 declarations under prio13.
Init.Data.Format.Instances matches nine signatures, one after universe
normalization, five bodies including String.toFormat and all six
instance registrations in both views. $B/full175 and $B/facades225
cover 400 unique paths. Parser unchanged since dc24aac.


## 2026-12-16 · Priorities and class declarations

dc24aac passed @runtest, test/olean.sh and 174 stock modules on
Capitola ($B/prio8-{tests,olean,full}, frozen prio8.exe). Parser
coverage in $B/prio8-coverage.tsv. LawfulHashable and EPostSlot match
26 signatures, four after universe normalization. Zero matches four
instance bodies and eight recursive signatures. All three match both
registration views. Zero still lacks two matcher wrappers. The union
of $B/full174 and $B/facades225 has 402 distinct paths.


## 2026-12-16 · Decidable instance wrapping

a7b3d91 passed @runtest, test/olean.sh and all 171 stock modules on
Capitola ($B/wrap2-tests, $B/wrap2-olean and $B/wrap2-full, frozen
wrap2.exe). Lean.Meta.Tactic.Grind.Order.Util now matches 15 signatures
and both decision bodies plus the reflection proof. WrongDecision
rejects mismatched propositions. Typed auxiliary slots share the parser
site with elaboration, avoiding a second walk to recover proof numbers.
Scope is one-step Decidable constructor wrapping. Full instance
transparency and parent reuse remain open. Facades last ran at 363d6f3.

## 2026-12-16 · Checked enum equality and dense field matchers

2104694 passed release @runtest ($B/enum3-tests), test/olean.sh
($B/enum3-olean) and 170 stock tests ($B/enum3-full, frozen enum3.exe).
Method and Version passed both name registration lists, --all and five
exact bodies each. The two equality proof helpers use simpler checked
proofs with stock signatures. Signal exercised an odd table, out-of-range
lookup and both equality decisions. Matcher generation covers dense
nullary enum matches in instance fields. Facades last ran at 363d6f3.

$B/enum-bench/bench.py compares size2 vs enum3 on Enums.lean (eight
families of 40 constructors, Init.Prelude, build including output, cache
off, four alternating pairs). Results in $B/enum-bench/results. Minimum
and median on one domain went from 3.79/3.86 s to 1.20/1.20 s, and
on eight from 0.94/1.00 s to 0.34/0.35 s. Eight-domain median peak RSS
fell from 510 to 269 MB. No general compilation speed claim.

## 2026-12-16 · Shared SizeOf generation

c8d3c5b generalizes record sizes to nonrecursive, nonindexed module
families. The first build selected the default zero instance in an
immediately following theorem and disagreed on the universe for an
LRAT literal. Reserving the generated declaration positions and
normalizing field levels fixed both. Release @runtest and test/olean.sh
passed ($B/size2-tests and $B/size2-olean). Stock Lean replayed and
imported Choices built on one and eight domains. All 169 stock modules
passed ($B/size2-full, frozen size2.exe), with 124 size body matches.
Method matched both lists of 45 name registrations, 145 signatures and
42 exact size bodies ($B/size2-method.log, $B/size2-comp). Five missing
declarations keep the full interface open. Facades last ran at 363d6f3.

## 2026-12-16 · Constructor runtime export

d10f563 passed release @runtest ($B/tag1-tests), test/olean.sh ($B/tag1-olean)
and all 169 stock modules ($B/tag1-full, frozen tag1.exe). Seventeen
unsafe tag bodies matched exactly. The kernel rejected TagChoice.ctorIdx._impl
and accepted TagChoice.ctorIdx. Both public and private views export
the unsafe implementation. No implemented_by dispatch added. Method matched
45 public and 45 private registrations and all 103 emitted signatures
($B/tagprobe.log, $B/tag-103.log). Full manifest still fails. The 225
facade results are from the prior checkpoint.

## 2026-12-16 · Verified 225 import modules

363d6f3 adds check-facades. Initial session 50309 ($B/facades1.log)
passed 205 and failed 21. Isolating Init passed session 81882
($B/facades-init.log). Restricting selection to imports, scopes and
settings removed MetaInstances. Session 46187 passed shards 8 and 9
of 23 ($B/facades-{8,9}.log), covering all remaining affected siblings.
Audited unique passes against $B/facades2-plan, zero-declaration
replays and stock import comparisons using frozen records3.exe.
Negative controls rejected different imports, nonempty declarations
and empty --all. Parser scan and main suite membership unchanged.

## 2026-12-16 · Record helpers and 169 installed files

3cdbbe0 implements inj and injEq for independent record fields and
SizeOf functions, instances and specification theorems for nonrecursive
module records. Type families get an indexed dictionary. Session 35009
records3-full passed 169/169. Session 4662 rtests3 passed release
@runtest. Session 89329 rdetail3 verified 79 signatures including
three after universe normalization and three exact size bodies for
OrderM.Context. Session 22649 rclient3.log replayed Records and Use
(35 plus 3 declarations). The earlier MatchAltView readback regression
was fixed by trimming trailing explicit binders with Env.cons.

## 2026-12-16 · 2,107 paired modules verified

87e8858 records finishwide.log. The rebuilt runner matched all seven
remaining modules including NatAntidiagonal. Both full comparisons
passed (187,255 logical and 172,827 IR declarations). Through nine
maximal roots the uncached checker accepted 362,121 declarations,
four axioms, zero errors, eight domains. This uses Lean frontend IR
in LeanOx, separate from the 167-file native suite.

## 2026-12-16 · Structural helper generation and 167 installed modules

e25ad51 derives _f and _sunfold for ordinary direct recursive fields.
Multiple fields use the right-associated PProdN layout. Only the module
writer creates the partial _unsafe_rec function. Rec5-project exercises
Nat.brecOn and verifies the logical environment omits the runtime name.
Session 54036 passed release @runtest with LEANOX_AOT=1 and produced
widerunner. Session 31289 passed all 167 files (rec5-full). Session
25169 rec5-deep used stricter --names --all on both Grind ToExpr files
and --names --levels --all on List.Defs. All 35 signatures, four instance
bodies and all runtime safety tags matched. The earlier rec3 failures
for two recursive fields are resolved.

## 2026-12-16 · Shared thunk forcing

91f9e0b serializes first evaluation and publishes a successful result
atomically. The four-domain test failed with CamlinternalLazy.Undefined
before this change (thunk-old) and passed in session 56855. Session
3041 matched NatAntidiagonal three times (retried.log, 65 logical and
27 IR declarations). The old runner also passed once in retryOld.log.
The exact original call site is unknown. Thunkrunner predates the final
change to request a view of packed values in the region writer.

## 2026-12-16 · Simple equation proofs and 166 installed modules

1a7467d implements the simple lambda telescope case for public module
theorems using rw and simp. Private equation names can mention private
dependencies. Check their proofs and types in the full environment.
Session 14076 passed release @runtest including clean vs incremental
comparison on one and four domains after exposure edits. The EqVis
fixture passed stock replay and four signatures.

Full eq4-full (97170) passed 165/165. Monadic/Set was added afterwards
and passed separately on four and eight domains (eq4-set, eq4-strict).
Session 13913 eq4-body2 reran all three additions against the new
Stock.lean --equations check. All 27 signatures matched, two after
universe normalization. All 11 equation bodies matched exactly.
The earlier eq3-full private import failures are resolved.

## 2026-12-16 · 1,911 Mathlib pairs

4b6c79d records auditwide8.log, session 58113. All 167,527 logical
and 162,450 IR declarations matched in this snapshot. The independent
uncached checker traversed 41 roots on eight domains, accepting 342,416
declarations with four axioms. This is the paired frontend run, separate
from the native installed-source suite. Expansion continues toward 2,107.

## 2026-12-16 · Ordering instances and 163 installed modules

8e5d4eb adds Init.Data.Ord.{String,BitVec,UInt,SInt} and
Lean.Meta.Tactic.Simp.BuiltinSimprocs.Util with full signature and name
checks. Session 35657 passed all 163 ($B/prune-stock, four jobs, two
workers, batches of twelve). Release @runtest passed in 57438
($B/prune-tests). The scratch build used for stock had identical lib
sources. SectionUniverses covered applied Iff projections and alias
dispatch on one and eight domains with 1,419 declarations and zero axioms
before the final search guard.

The earlier priority-stock and ordering-stock failures in Match.Value
were caused by trying unrelated membership prerequisites for Bool
equality. Rejecting candidates with missing arguments absent from every
remaining dictionary domain fixed the isolated replay ($B/match/prune.log)
and full suite without raising the 500,000 step budget.

## 2026-12-16 · Full-interface comparison and 158 installed modules

16ef8ac adds --all to Stock.lean. The 148-module chain-stock
run passed. all-148 through all-158 then compared Ord.Vector and
ten additions independently. All 64 public signatures matched and
the 12 OfNat bodies agreed exactly. A mismatched Init.Syntax reference
rejected the extra Vector exports. The initial 113-file probe continues
with the frozen checker from the preceding checkpoint.

auditwide7.log records 1,588 matching modules through 38 roots with
307,467 declarations checked uncached at eight domains. wide.log
continues. The diag experiment expands DecidableLT and indexes
class abbreviations under their base. It gets four Ord modules
through TransOrd but still fails on LawfulEqOrd, so it remains
outside the worktree. The main tree is the validated baseline.

## 2026-12-16 · Replay the complete installed Ord.Vector

2c19f54 passes @runtest. The reduced equality chain failed before
the change. SectionUniverses now checks 1,397 declarations and zero
axioms on one and eight domains. The source module itself checks
22,429 declarations including imports, four axioms and no errors.
Stock Lean replayed 22 declarations. The signature comparison first
caught two swapped universes in compareLex_map_map. Ordering inferred
levels using the open theorem signature corrected it. All 22 signatures
and both sets of five name registrations agree at one and eight domains.
Run test/stock.py with --full --shard 148/148 --jobs 8 for that file.

Under _build/mathlib436/real-6539a94, alias-stock passed 147/147 on
75ff5ba. chain-stock is the expanded 148-file suite on the new runner.
The probe.py scratch driver logs unmodified standalone source builds
in probe.log and probe-2c19f54. Of 260 files parsed with declarations,
147 were already in the suite. The other suite member is the empty
Lean/Meta/Tactic/Grind/SynthInstance. Probe successes still need
independent signature comparisons before inclusion in the suite.

auditwide6.log covers 1,503 modules, 33 roots and an uncached
eight-domain kernel replay of 298,611 declarations. wide.log continues.

## 2026-12-16 · Infer callback universes through local methods

a8a05b3 passes @runtest. The firstVal fixture failed on 75ff5ba.
Both receiver positions now pass stock kernel replay at one and
eight domains with 1,388 declarations and no axioms. Vector reaches
compareLex_flatMap_flatMap on line 104. Its Eq.trans application
is synthesized without a target while the outer eq_of_compare
projection is still learning the comparator.

## 2026-12-16 · Infer explicit types from dependent results

75ff5ba passes @runtest and stock replay of 1,384 declarations at
one and eight domains without axioms. Lean and LeanOx both reject
the ordinary definition used as a class in the negative test.
Vector reaches line 93. mono-stock passed 147/147 on 6fb755d.
alias-stock uses the frozen 75ff5ba runner. auditwide5.log records
1,366 equal modules, stock imports through 21 roots and an uncached
eight-domain check of 285,744 declarations.

## 2026-12-16 · Recover rewrite dictionaries

6fb755d passes @runtest. Both new Simplification rules failed on
their respective baselines. The combined fixture replays 1,240
declarations with no axioms on one and eight domains in stock Lean.
method-stock passed all 147 installed modules. mono-stock repeats
the suite with the rewrite changes. Both logs are under
_build/mathlib436/real-6539a94 alongside wide.log.

Init.Data.Ord.Vector now stops at ReflOrd on line 68. In the
scratch diag tree, following the result head of an abbreviation
in Application.is_class accepts that binder. Next infer the index
of Vector.compareLex inside inferInstanceAs from the result type.
The scratch change is outside this checkpoint.

## 2026-12-16 · Delegate methods through a wrapper

2cc4a54 passes @runtest and stock replay on one and eight domains.
SectionUniverses has 1,378 declarations, Simplification 1,218, both
without axioms. The original method fixture failed instance search
and the previous simplifier failed the transported premise. Vector
now reaches the LawfulBEqCmp equivalence on line 58. The projection
has an implicit BEq dictionary before its instance argument.

sort-stock passed all 147 files on 8e5c53f. method-stock uses a
frozen build with delegation before the explicit sort and premise
changes. auditwide4.log compares 1,274 modules and replays all 23
roots with stock Lean and 275,591 declarations with LeanOx.

## 2026-12-16 · Specialize section sorts per declaration

8e5c53f passes @runtest and stock replay of 1,356 declarations with
no axioms at one and eight domains. projected-stock passed all 147
installed modules before the change. sort-stock repeats that suite.
Vector line 52 now needs an implicit lambda in the method body and
must respect the named Array comparator before matching the goal.

Under _build/mathlib436/real-6539a94, auditwide3.log records 1,176
matching modules through 20 roots and an uncached eight-domain check
of 265,701 declarations. The 2,107-module comparison continues.

## 2026-12-16 · Keep incompatible implicit arguments open

b9dd2d6 reaches Init.Data.Ord.Vector line 52. The previous runner failed
on the new projection fixture. @runtest passed and stock Lean accepted
1,351 declarations with no axioms at one and eight domains. binder-stock
finished 147/147 before this change. projected-stock is the repeat.
A scratch experiment scanning applications passed to Pi domains
inferred n but still lacked the universe of Std.ReflCmp. That experiment
is outside the source tree.

In _build/mathlib436/real-6539a94, pairbench3.log compares 6,000
pair applications, 12 interleaved runs per version and domain count.
One-domain minimum and median wall time went from 340/365 to 330/350 ms.
On eight domains they went from 250/305 to 250/310 ms, with 750 ms
median user CPU for both and median RSS within 0.5 MB. Earlier runs
varied considerably under simultaneous Mathlib compilation.

auditwide.py checks the completed subset without changing the build.
auditwide2.log covers 1,099 modules through 22 maximal roots, including
all 964 reused modules. Continue monitoring wide.log for new failures.

## 2026-12-16 · Native implicit binders and focused show

7eb0271 passes @runtest. Stock Lean replay of SectionUniverses passed
with 1,335 declarations, zero axioms and one and eight domains. The
native parser now parses all 23 commands of Init.Data.Ord.Vector.
The first remaining error moved to line 46. The build cannot match
Array.compare_eq_compare_toList against a goal comparing vectors.
See vector/diaglog under _build/mathlib436/real-6539a94. The constraint
collector first chooses a vector and ignores the later valid projection.
The 147-module native suite is running separately in binder-stock.

## 2026-12-16 · All 964 modules and downstream complex proofs

ae4e86f adds MathlibComplex. In _build/mathlib436/real-6539a94 the
original runs finished. natlog has all 814, foreign.log all 404 package
modules, and more.log all 16 additional modules. joint949.log covers
the union. complete.py extended that audited stage into all964/ with
15 more modules. See complete.log for both proofs, stock imports and
uncached checks. The deprecated Mathlib.Data.Real.Basic wrapper warns
as expected. Its canonical replacement is Mathlib.Basic.Real.Basic.

expand.py uses all964/ as its base and wide/ for the 2,107-module run.
Follow wide.log and retain the independent trees. The active build
uses frozen natrunner and currentchecker, with six compiler jobs.
Changes to the separate native parser do not affect this IR run.

## 2026-12-16 · Combined Real, package and Complex dependency audit

In _build/mathlib436/real-6539a94, combined.py supersedes union.py.
It rejects duplicated successes, verifies dependency closure, compares
imports, declarations and IR, imports both trees with stock Lean and
runs the current checker. It records a stage manifest in joint/ for
an explicit --extend. The initial combined.log covers 836 of 964
modules. Rerun after natlog, foreign.log and more.log settle. The
current Complex run selects 16 of the 31 extra dependencies. Use
Mathlib.Data.Real.Basic, Mathlib.Basic.Complex.Basic and every name in
foreign as roots for the next extension to include the whole stage.
The joint tree links to the individual trees, so keep those intact.

## 2026-12-16 · Staged Mathlib comparisons

fc0f5a0 adds external stage reuse. All 14 stage tests and @runtest
passed. A four-module integration probe failed one branch, published
two audited successes and reused them after the repair. Changing the
widget file prevented reuse. Stage inputs include package flags, pinned
toolchain, installed library names and both widget trees. Changing the
compiler itself is allowed. For a fresh compiler test omit EXTEND.

In _build/mathlib436/real-6539a94, more.log starts with the 790-module
joint audit and then the new extension. more.py recorded 680 modules
from that audit in complex-base, using the previously supplied options
and existing widget inputs. The new Mathlib driver reused those 680
and scheduled 16 new modules from newroots in complex/. These modules
are needed for Mathlib.Basic.Complex.Basic and disjoint from the other
two live builds. Inspect natlog, foreign.log and more.log. union.py
currently covers only the first two runs. Include the third run's
additional successful modules in the next combined audit.

## 2026-12-16 · Installation queries and dependency coverage

81059e5 exposes --print-prefix and --print-libdir through Lean's own
shell options. test/ir_main.py passed with the frozen checked natrunner,
including both queries together, --run, diagnostics and client imports.
The reported paths are relative to the binary, independent of LEAN_PATH.

In _build/mathlib436/real-6539a94, wider.py finds the 13 maximal roots
covering all 404 dependencies outside Mathlib. foreign.py copied 285
successful dependencies from the Real comparison and started the other
119 in packages/. Inspect foreign.log and natlog. union.py takes only
completed modules from both runs and audits their combined imports
through a separate symlink tree. The first 711 matched in joint.log.
Use the existing checked binaries and rerun union.py as coverage grows.
The 933 modules in this union are a subset of the full 9,117.

## 2026-12-16 · Audit partial Mathlib builds automatically

95ec80a enables --audit-partial in make bootstrap-mathlib. @runtest
passed. A four-module integration probe compiled two modules, failed
one deliberately and skipped its dependent. The partial audit checked
66,152 declarations and the build still returned status 1.

In _build/mathlib436/real-6539a94, snapshot.py invokes the audit on
the successful modules from the ongoing checked compiler build. The
628-module snapshot matched 38,145 logical and 100,939 IR declarations.
Stock imports of 39 roots agreed and eight domains accepted 212,542
declarations uncached. See snapshot.log and rerun after natlog settles.

## 2026-12-16 · Checked compiler reaches Batteries.Data.Char

The checked frontend built Basic, AsciiCasing and the Char root.
audit5.log records the first 596 successes, with 34 maximal roots and
206,715 declarations accepted. Rerun audit5.py after natlog settles.
It uses currentchecker and both independent output trees in nat/.

## 2026-12-16 · Compare shared operands before reducing subtraction

06a2718 fixes Batteries.Data.Char.Basic. The old checked compiler fails
the new Work.denoteOffset case in LeanGrind at depth 8192.
The updated interpreter matches all 12 fixture declarations and the
stock client. The full Batteries module matches 110 logical and 36 IR
declarations, with 122,775 checked. @runtest passed.

In _build/mathlib436/real-6539a94, treeslog and audit4.log show 593
matching modules and stock imports of 33 maximal roots. The original
6539a94 checker predates the GoalUnsafe fix and fails on that declaration.
Use currentchecker instead. See current-audit for 206,546 declarations
accepted uncached on eight domains. nat.py continues on separate trees
from 593 successes. See natbuild and natlog for the checked compiler run.

## 2026-12-16 · Preserve unsafe nested alias boundaries

811f4da matches all 568 logical and 413 IR declarations of Aesop.Tree.Data
in an isolated interpreter retry. The ir-family fixture compares 67
declarations with Lean and replays 66,217 at one and eight domains.
The safe Hidden rejection still passes. Stock Lean generates ten nested
recursors in GoalUnsafe, none for ST.Ref or Nonempty.

In _build/mathlib436/real-6539a94, audit3.log confirms stock imports and
203,287 declarations checked across the 562-module subset. trees.py
continues from a clone of that subset with a rebuilt checked frontend.
Inspect treeslog for downstream failures. Do not count a separate
interpreter retry as a successful checked compiler build.

## 2026-12-16 · Resolve imported initializers by identity

55a3fe3 fixes the three Aesop frontend failures. The old suffix search
treated Aesop.Frontend.Extension.Init as linked Init and suppressed the
interpreted initializer. The Local.Init fixture, linker and @runtest pass.
In _build/mathlib436/real-6539a94, continue.py ran the checked frontend
on an independent copy of the two output trees. See retrylog. It added
17 matches to 545, with 29,970 logical and 92,932 IR declarations across
562 modules. Batteries.Data.Char.Basic and Aesop.Tree.Data still failed
on that revision, leaving 250 blocked. Keep the original trees intact.

## 2026-12-16 · Expose a symbolic sum one successor at a time

The 6539a94 run ended after 545 successes, five failures and 264 blocked
modules. In _build/mathlib436/real-6539a94 the audit.py script compared
all successful modules including ordered imports and IR, then imported
the 112 maximal roots together with stock Lean on both trees. The uncached
checker accepted 202,868 declarations. See complete-audit and build.log.

The new LeanGrind fixture reproduces the Char.ofNatAux bound from
Batteries. All 11 declarations and the stock client matched. @runtest
passed. The change fixes the original failures at lines 106, 145 and
151 of Batteries.Data.Char.Basic. The full file still fails at 163.
A trace in char/trace2 shows Nat.sub forcing thousands of predecessors
when comparing a linear arithmetic denotation with an addition.
The recursion budget is unchanged. Also investigate Aesop.Tree.Data's
Nonempty universe mismatch and the three declaredRuleSetsRef failures.
The original build trees are intact. Use separate directories for retries.

## 2026-12-16 · Check downstream arithmetic proofs

Selecting Mathlib.Data.Int.Basic as a bootstrap-mathlib root now exercises
MathlibInt.lean as both a stock client and a compiled example. On the
staged nat/ trees both execution engines matched both proof terms. The
uncached four-domain checker accepted 148,031 declarations including the
example. The integer reassociation uses propext and the natural number
cast proof has no axiom dependencies.

In the separate real-6539a94 run, importing the 30 maximal roots of
the first 166 completed modules tested all those modules together.
Stock Lean loaded both trees. The uncached kernel checked 142,539
declarations, and the module comparison matched 7,906 declarations
and 31,356 IR entries. This snapshot excludes the unfinished branches.

## 2026-12-16 · Compare completed branches after a source failure

With --compare, init_build.py now compares declarations and IR for
successful modules even if another branch failed. A three-module probe
first built both inputs and their common importer. After introducing a
type error in one input, the driver compared only the other input and
exited with failure. The stale importer stayed out of both comparisons.

The already running 6539a94 build predates this driver change. A separate
snapshot of its first 106 completed modules matched 4,170 logical and
19,440 IR declarations. The uncached Mathlib.Init check passed on four
domains. The full build remains the authoritative comparison.

## 2026-12-16 · Check wide constants after import

The ir-options oracle now compares direct UInt64 reads with evalConst
for an initialized value and an ordinary definition with the high bit
set. Both the interpreter and checked compiler matched stock Lean on
the two modules and all five declarations.

The independent Mathlib.Data.Real.Basic build uses the frozen 6539a94
runner in _build/mathlib436/real-6539a94. Its build.log captures compiler
output, comparisons, stock imports and the final uncached check in order.
A successful module line alone only establishes compiler output parity.

## 2026-12-16 · Unsafe higher-order fields in Batteries and Mathlib arithmetic

Both compilers reject the safe variant of the Hidden fixture. Their
diagnostics differ. The unsafe variant matched 22 declarations and passed
uncached checks on one and eight domains. Run `dune build @test/ir-family`.
The checked emitter also passed the ImportGraph.Widget.GoToModule stock
import test after the boxed scalar change.

The staged nat/ build in _build/mathlib436 first reached 179 of 185
modules. Retried Batteries.Data.MLList.Basic, the five dependent modules
and three widgets. The complete comparison matched 9,510 logical and
37,950 IR declarations, then a stock client imported both roots.
These figures combine runner revisions. To repeat from scratch use
`make bootstrap-mathlib MATHLIB=_build/mathlib436/src MATHLIB_PACKAGES=_build/mathlib436 MATHLIB_ROOTS=Mathlib.Data.Int.Basic AOT=1 JOBS=8`.
Keep the checkout outside _build for long-term use. Dune clean removes it.

## 2026-12-16 · Preserve boxed scalars across compiled module boundaries

Lean's widget registry persists pairs keyed by UInt64. Compiling the
hash as an immediate caused stock Lean to crash on import. Wide scalar
boxes now follow Lean's constructor layout in the interpreter and
checked emitter. The runtime oracle exchanges compacted word and float
lists in both directions, and Mathlib comparisons import every requested
root in stock Lean. Rebuild old outputs before using them as dependencies.

The fresh six-worker interpreter run in _build/mathlib436/box-init3
matched all 93 Mathlib.Init modules and the stock client. The standalone
IR oracle passed on one and eight domains. The later refactor shares
initializer publication between linked and dynamically loaded modules.

## 2026-12-16 · Mathlib source builds and same-module option initialization

Mathlib fc4f59e577feb1a4956671bc04ac18aaaf8cd842 and the packages pinned
in its manifest are under _build/mathlib436/src and _build/mathlib436.
Use MATHLIB and MATHLIB_PACKAGES respectively with make mathlib-headers
or bootstrap-mathlib. The earlier default-options comparison in init/
matched 3,798 logical and 18,417 IR declarations after retrying the
tactic analysis module and Mathlib.Init. The uncached kernel checked
137,219 declarations on eight domains. A stock client crashed importing
ImportGraph.Widget.GoToModule. The broader comparison in nat/ uses the
package flags. See nat.log for failures. Tests @runtest, @test/ir-options,
@test/ir-embedded and @test/bootstrap-headers passed.

## 2026-12-16 · Plan source builds with the OxCaml header parser

Build tools/check_headers.exe alongside tools/compare_modules.exe when
running the bootstrap scripts directly. Make builds both. The planner
and the compiler-stage verifier use the same scanner. Run
`dune build @test/bootstrap-headers` to compare all 2,591 source headers
and 11,378 ordered imports with the pinned Lean. See FASTER.md for timings.
The scanner retains the parser's stricter rejection of public meta import
all, which stock dependency discovery accepts but compilation rejects.
Error wording also differs.

Revalidated the second stage's 392,837 IR declarations. Rebuilt Init.Coe
and Init.Prelude with that compiler and matched 2,510 logical and 1,322
IR declarations. The previous full builds predate this scanner.

## 2026-12-16 · Compile directly with the linked Lean shell exports

Ir_compile invokes the compiler's exported shell operations. Source
imports see only LEAN_PATH. The runner links Lean and its dependencies
from -I. Removed the stock-built Front.lean shim and its Lake project.
The upstream shell returns exit status on rejection. Test drivers now
check that status directly. See FASTER.md for the small-file comparison.

Rechecked all 392,837 IR declarations in the 2,419-module second stage.
With PATH set to the null device for LeanOx, both shell generations
matched all 74 logical and 161 IR declarations each. The second
generation compiled LeanRoot. Stock clients and uncached checks passed.
The bootstrap harness still uses stock Lean for planning and comparison.
To retain a runnable shell, use the README instructions for make ir-shell.

For a fresh prelude comparison with the rebuilt compiler, run

```sh
opam exec --switch=5.4.0+ox -- dune build --profile release tools/compare_modules.exe
make ir-frontend
python3 -B test/init_build.py _build/ir_frontend.exe _build/prelude-stage3 8 Init.Prelude \
  --compiler-stage _build/bootstrap-lean-stage2 --compare _build/default/tools/compare_modules.exe \
  --client test/data/front/Init.Prelude.use.lean
```

The smoke run matched 2,352 logical and 1,232 IR declarations.
All 14 interpreter frontend fixtures matched. Checked AOT matched all
20 slean d549cbb5d kernel fixtures. The empty import test,
release runtest, AOT, embedded tools, shell, plugin and postponed Lake
code generation tests passed. Next separate dependency planning from
the stock executable and profile Init.Prelude elaboration.

## 2026-12-16 · Substitution and runtime reachability

Pair_memo replaces Term.Pairs with unboxed keys and nullable hits.
Array proof kernel medians improved 7% at one and 11% at eight workers
against b8e8c50. See FASTER.md for the smaller whole-replay effect.
Release runtest, checked AOT, embedded tools, the IR differential suite
and fresh Lean.Data.Trie replay passed. The Trie smoke run took 76.94 s
and 1.84 GB alongside tests. Do not use it for a speed comparison.

The census decoded 2,588 companions with no failures. Of 1,029 externs,
90 are open. From Lean.Elab.runFrontend and startup the static scan
reached 185,716 functions and only Dynlib.Symbol.runAsInit was open.
The isolated toolchain build log still records zero differences across
2,591 modules. It predates this change.

Next measure Ir_value.of_uint64. On this switch Z.of_int64_unsigned
masks a signed conversion with Z.logand. For 2.62 million mixed words
a scratch benchmark reduced 105 MB to 73 MB by converting nonnegative
words directly and representing negative bit patterns as a signed
immediate offset from 3 * 2^62 before one Z.add. Test boundary values
and whole replay before considering this in production.

## 2026-12-16 · Concurrent LeanChecker imports and compacted identities

A replay of Std.Data.HashMap failed loading Init/Syntax.olean.server
after a different task freed the public part. Ir_region now counts
readers at publication and lookup. The last release retires the path.
Ir_value.Region separates the serialized base used by pointers and GMP
from the mapping identity used by caches, views and CompactedRegion.save.
With two files saved under the same key, the old runner returned
(7, 8) twice. The new runner and stock Lean return (7, 8) and (7, 9).

The interpreter matched a successful ten-module stock HashMap replay.
The checked runner completed repeated ten-module replays and matched
all nine Lean.Data.Json lines. Stock leanchecker itself intermittently
exited on SIGSEGV on these larger groups. Use the two-module embedded
test and the deterministic read/read/free probe for regression coverage.
Release runtest, embedded tools, checked AOT and Lake CLI, cache and
codegen passed. The IR differential suite passed on rerun after one
interfaceQueries snapshot mismatch. Its cause is unconfirmed.

Profile fresh replay next. The pre-fix checked runner matched stock
on Init.Data.Nat.Basic, Init.Data.List.Basic, Std.Data.HashMap.Basic
and Lean.Data.Trie with --fresh. See GOAL.md for the Trie cost.

## 2026-12-16 · Embedded IR and LeanChecker replay

Explicit roots now find non-module .olean code in search order.
The kernel import path stays separate. Repeated quotDecl uses the
kernel's completed quotient flag. The checked runner validates dynamic
export bindings in the actual closure. Tests exercise an absent provider,
an unresolved call, a removed binding and redirection.

The isolated toolchain matches all 420,936 IR declarations. Interpreter
and checked AOT passed test/ir_embedded.py with installed and isolated
libraries. Run with the runner path and an optional library path.
Release runtest, IR AOT, embedded tools, Lake CLI, cache and codegen,
IR differential tests, module comparisons, linker tests, bootstrap
stage tests and reachability passed. See FASTER.md and scratch logs
in _build/bench/aot-multi/scalar/lake-run/profile/mix/trie/embedded.

The corrupt Nat.add test compares status and the failing declaration.
LeanOx checks the primitive body before the stock type mismatch.
Next measure larger LeanChecker replays. Reference revisions are
slean d549cbb5d (rebuilt) and Gruszka cba7bc4.

## 2026-12-16 · Checked AOT follows linked roots

The trie byte search was already compiled. Checked named selections
can now run LeanIR on its own closure. All linked bodies and their
direct and partial callee contracts are checked before installation.
Five pairs at eight domains gave .470 → .301 s median for LeanIR
startup. The full LakeMain control stayed within 4 ms. See FASTER.md
and _build/bench/aot-multi/scalar/lake-run/profile/mix/trie.

Release runtest, IR AOT, Lake CLI, cache and postponed codegen passed.
The rebuilt checked runner passed test/lake_codegen.py on installed
and _build/bootstrap-toolchain-isolated-3d7121d/ours IR without the
extra root. The selection tests check both roots separately and reject
stale or deleted selected bodies and changed callee interfaces.

Init, Std, LeanIR and LakeMain initialized independently. LeanChecker,
LeanExport and Leanc still fail root lookup. tools/ir_show --entries
confirmed their IR in public .olean files. Investigate those next.

## 2026-12-16 · Persistent byte-array prefixes

Byte_vector lets one child extend the buffer while concurrent branches
copy the visible prefix. The interpreter and generated code use the
same primitives. Eight domains appending 24k bytes each took 195 → 4 ms
median. Flat reads were within 2 ms on one and eight domains. See
FASTER.md for the allocation and retention limits.

Release runtest, IR AOT, Lake CLI, codegen and cache passed. The
byte-vector test also passed with LEANOX_MAX_DOMAINS=1. test/ir_eval.py
matched stock Lean on one and eight domains including branching pushes
and region round trips. Scratch runs are under
_build/bench/aot-multi/scalar/lake-run/profile/mix in finalvec.log,
probe/Probe/BuildBytes.lean and prim/{counts,callers}. Measure the
Trie.upsert search loop with the AOT emitter next.

## 2026-12-16 · Immutable closure captures and fresh IR frames

The interpreter and AOT emitter share immutable capture arrays. Saturated
calls gather captures and operands directly into fresh frames. Young
slots are initialized once, including on invalid operand paths before
raising. Large frames retain the runtime write barrier.

Against 56d5a6d the eight-domain closure median fell from 269 to 241 ms
with unchanged allocation. Lake linking varied. See FASTER.md and
_build/bench/aot-multi/scalar/lake-run/profile/mix for the measurements.
Next profile the 3.25 million primitive calls during Lake initialization.

Release runtest, IR AOT, Lake CLI, codegen, cache and test/ir_eval.py
passed. The Vermod comparison matched six Rust reports and 20 observations
with sibling main at 579018e. The scheduler demo returned 55.

## 2026-12-16 · Compact object identities and standalone import memory

Olean_decode folds the word address into the full pointer for the
object caches. A scratch build using just a right shift accepted the
new malformed scalar fixture. Both region versions now test rejection,
rooted decoding and metadata access after eager decoding. Standalone
full loads release mappings on the owning worker when no metadata
consumer needs the graph. See ARCHITECTURE.md for lifetime rules.

The current leanexport Init matched _build/bench/Init.ndjson byte for
byte. test/compare_olean matched all 59,979 declarations and all binder
lists using freshly generated bridge/Binders.lean output. The separate
uncached eight-domain Lean check accepted 212,552 declarations.
Release @runtest, test/olean.sh, ir_link_test and Lake CLI passed.
The IR census still has 90 open externs. See FASTER.md and
_build/bench/aot-multi/scalar/lake-run/profile/{phase.ml,import.ml,release,final,compare,tests-final}.
Next isolate the startup instruction mix. Predecoding with known
function names did not pay for itself in the probe.

## 2026-12-16 · Read public IR attributes without decoding constants

The public companion lookup and Ir.entries share Olean_decode.extensions.
An extension scan does not validate unrelated imports or constants. Full
kernel imports still use read_root. Checked the public name exports of
Init.Prelude and compared imports, exports and initializer lists across
the whole LakeMain closure against 909bf23 at one and eight domains.

Release @runtest, ir_link_test, test/ir_eval.py and the Lake CLI, cache
and codegen aliases passed. Stock Lake matched on 12 commands and 24
artifacts. Run python3 -B tools/bench_lake.py --incremental 8 BEFORE AFTER
for the TOML no-op, setup and comment edit workload. See FASTER.md and
_build/bench/aot-multi/scalar/lake-run/{metadata.ml,measure.py,res,repeat8,repeat1}.
Next profile serial initialization. The discarded callee experiment
saved little and the chosen change leaves all actions in place.

## 2026-12-16 · Per-domain alarms and UV liveness

`Std.Internal.UV.Loop.alive` closes the last UV gap on the pinned Mac.
The count spans pending socket and resolver requests, listeners, timers
and signals. Collection determines when abandoned handles release their
resources. A listener survives cancellation of an accept. Only the first
listen counts. See ARCHITECTURE.md for the ownership rules.

Replaced the shared alarm map with indexed heaps per producer. The
event domain visits a snapshot of nonempty heaps. Each key stays with
its original heap through cross-domain cancellation and reset. An
atomic sleep flag coalesces producer wakeups. See FASTER.md for batch,
short-wait and TCP comparisons against fe80320.

The TCP stress run uncovered a descriptor leak and a stranded event
loop above the select range. TCP and UDP now share one descriptor
owner. A poll fallback handles high descriptors. The release suite,
one- and eight-domain IR oracle and 4,096-call TCP stress run passed.
Run the native tests
with the release runtest alias and the stock comparisons with
`python3 test/ir_eval.py _build/default/tools/ir_run.exe`. Alarm tests
use a sorted reference and exercise cross-domain replacement after
the creating domains exit.

The census leaves 90 open calls, including 82 LLVM operations. Only
`Lean.Dynlib.Symbol.runAsInit` remains open in the frontend scan.
Without the optional libuv archive 98 remain open. The uncached Init
check passed on eight domains. Next compare Lake startup, setup-file
and one-edit rebuilds with slean's new measurements.

## 2026-12-16 · Unix signal subscriptions

All four signal operations now share one registry and one lazy pipe.
SIGWINCH tests cover concurrent callers, canceled and restored waits,
user resolution, buffered arrivals, collection and host ownership.
The GC test allocates 64 handles dynamically. A single top-level
allocation stayed reachable through repeated collections in a weak
reference probe. The host must serialize changes to signal dispositions.
Custom handlers cause EBUSY on first wait. Tested on macOS.

Release tests and the stock IR oracle passed at the final revision.
The census leaves 91 open externs, including 82 LLVM calls. The frontend
scan reaches only the unresolved plugin call. Without libuv, 99 remained
open and uncached Init passed on eight domains with 66,150 declarations.

The task cell reports whether a publisher won the race. Twelve interleaved
pairs of 20 million cells per domain with callbacks on half and repeated
fills on a quarter took 0.39/0.39 s minimum/median before and 0.39/0.395 s
after on one domain. Eight domains took 0.47/0.47 s both ways in the
quiet repeat. Peak RSS medians matched and allocations did not increase.
The first eight-domain comparison overlapped other work and varied more.
See _build/bench/aot-multi/scalar/sig/{bench.ml,bench.py,quiet,Alive.lean}.
Next implement Loop.alive using the stock lifetime observations in GOAL.md.

## 2026-12-16 · Compare standalone OCaml reports with Rust

Vermod `ddaa2a7` used its pinned LeanOx `58f7c42` bridge. Its test suite
passed. [Run the comparison](VERIFIED-MODULES.md#compare-reports-with-rust)
with `make compare-vermod` after building the Rust fixtures. All six
semantic reports matched and a changed theorem was diagnosed. The three
Dune libraries reproduced their generated files at one and eight requested
workers. All 20 policy observations agreed. Both kernels consume LeanOx
elaboration. Extend observation coverage to Scheduler next.

## 2026-12-16 · Unix process titles and worker retention

The two UV title calls share the environment setter's NUL check.
Stock interpreter and compiled runner probes agreed at one and eight
domains, including errors without argument setup. An isolated macOS
host that called uv_setup_args round-tripped ASCII, Unicode and empty
titles through the same stubs. Release, Lake, IR and verified module
tests passed. Census now lists 95 open externs. With LEANOX_UV=off,
103 stayed open and uncached Init passed on eight domains.

Dropped the oversized buffer reset experiment after interleaved
comparisons on one and eight domains. See FASTER.md. Next investigate
UV signal subscriptions. A stock Lean probe in
_build/bench/aot-multi/scalar/uv/SignalProbe.lean reproduced one-shot
and repeating SIGWINCH delivery, cancellation and stop in three runs.
## 2026-12-16 · Check scalar layouts once

A private unboxed layout describes the fields and scalar suffix of
a mapped constructor. The interpreter and both emitters now share
checked offset arithmetic. The frame probe exercises invalid IR,
extreme offsets and constructors with 0, 2, 254 and 255 fields.
Compiled Balancing allocated 4% fewer words across two comparisons.
See FASTER.md for variable map timings and the worker capacity sample.

Release tests, AOT, Lake CLI, cache and postponed codegen, IR profile,
link, census, reachability, stock interpreter and compiled probes on
one and eight domains, and verified modules passed. Dynamic initializer
execution remains open. The diagnostic Nbe build is isolated under
_build/bench/aot-multi/scalar/retention. No kernel changes in this commit.
## 2026-12-16 · Import the Vermod contracts and shared test driver

The source of truth is querygraph/vermod at 44e2d4c. See
[the OCaml adapter](VERIFIED-MODULES.md) for updates. Shared files
retain their paths so scheduler proof checks still use the same bytes.
The host receives calls without answers. Dune must depend explicitly
on the parity executable when Python launches it.

The clean verified-modules build passed all three requests, rejection
checks, 20 observations and the parallel demo. A fresh import reproduced
the lock. A modified source blocked checking and updating, and a wrong
expected result failed comparison. The Rust adapter is separate work.

## 2026-12-16 · Share the mapped leaf decoder

Inline the immediate test alone. The interpreter and generated code
reuse the same block reader, passing a mapped leaf's tag to the decoder.
The frame regression now covers a 129-bit mapped Nat. Release tests,
Lake checks, IR census and reachability, interpreted and compiled
stock comparisons and verified modules passed. FASTER.md records
the dropped full-inline trial, allocation samples and paired timings.

## 2026-12-16 · Link independent IR programs and run postponed codegen

`--root` uses the same parallel discovery queue as .olean loading.
An explicit root separates independent programs such as LakeMain
and LeanIR. For the checked frontend add `--root Lean` to LeanIR
to include all validated functions. The shell collects operands as
it scans options, including Lake's setup arguments after the source.

Release tests, IR probes, Lake CLI, cache and codegen comparisons,
verified modules and the stage-two shell bootstrap passed. Replayed
the new test on the installed and rebuilt toolchains. The sample
matches stock declarations and generated C. Compacted file layouts
can differ. The stock executable still seeds the shell and checks
the client. See FASTER.md for startup and uncached kernel costs.
Next inspect compacted field reads before changing representation.

## 2026-12-16 · Share expression reconstruction across substitution passes

The new child mapper carries depth as an argument. The direct and
delayed assignment passes share spine rebuilding. The OCaml probe
checks order, per-depth reuse and fresh caches. The Lean probe shares
a projection between a let value and a body under additional binders.

Release tests, Lake CLI and cache, AOT, profiles, both IR runners and
verified modules passed. All 2,588 companions decoded. Balancing saved
allocations across three pairs with mixed timing. See FASTER.md.
Next measure the remaining replacement cache costs.

## 2026-12-16 · Share the verified module contract with slean

Start with [VERIFIED-MODULES.md](VERIFIED-MODULES.md). The quota example
requires the two exact outcomes as well as the machine bound.
`make verified-modules` checks the same 20 examples by definitional
equality in Lean and through the OCaml public interface. slean-kcheck
87a233a53 accepted the LeanOx exports of both sources on one and eight
workers. Rust library generation and contract checking remain to port.

## 2026-12-16 · Defer the expression comparison table

`Ir_expr_compare` owns cached data, equality and both orders.
Only recursive pairs need a table. Keep the identity keys below
the root and the cache local to one comparison. The order checks
alpha equivalence once at the root before comparing fields.

Release tests, AOT boundary, profiling, Lake CLI and cache,
verified modules and both IR runners' stock comparisons passed.
The new stock probe covers shared terms, binders and metadata.
The OCaml test forces collisions, sharing and a long application
spine. All 2,588 companions decoded. Coverage is unchanged.

See FASTER.md for the interleaved measurements. Next profile cache
use in `Ir_expr.replace` and `for_each` before changing traversal.

## 2026-12-16 · Dispatch text and expression metadata directly

Profiled Balancing and Operations. Their next ten shared functions
had little weight on three other workloads, so keep the AOT selection.
Direct primitives cut allocated words by 8–9% on the list pair and
Balancing. See FASTER.md for timings and peak RSS.

`Ir_text` owns UTF-8 and byte-array operations, including the helpers
formerly in `Ir_runtime`. A mapped slice must decode its payload before
distinguishing strings and byte arrays. The frame test caught this and
now compares a mapped Unicode slice with the equivalent heap value.

Release build and tests, AOT boundary, profiling, Lake CLI and cache,
verified modules and both IR runners' stock comparisons passed.
All 2,588 companions decoded. Coverage remains 866 native or by family,
66 exported and 97 open. Next measure expression equality allocations.

## 2026-12-16 · Run source builds with the checked frontend

Use `make std-collections AOT=1 JOBS=2` for the 20-module pilot or
add `AOT=1` to a source bootstrap target. The default remains the
interpreter. Dune owns the generated directory. Consecutive builds
reuse units, while a default full build clears them. The standalone
executable from `make ir-frontend` survives.

One and two compiler processes passed the declaration, IR and client
comparisons. The two roots replayed on one and eight domains. See
FASTER.md for the timings and RSS sampling. Next inspect the shared
work of DTreeMap.Internal.Balancing and Operations.

## 2026-12-16 · Check escaped Lake targets and unknown facets

Added the numeric path and facet cases from slean 9a1ffe6ab to
`test/lake_cli.py`. Both runners matched the pinned Lake CLI on
12 commands and 24 artifacts with both the installed and isolated
rebuilt libraries. The quoted dot stays in one directory component for builds and archives. The unknown facet reports the
same failure as stock. Lake still invokes stock Lean for package builds.

## 2026-12-16 · Check generated code against its linked program

The compiled table belongs to one program. Before installing any
function, the runner checks every selected body and each unselected
callee's interface. Both engines charge the same fuel, including
immediate returns after a call. Rebuilding over a read-only executable
now uses a fresh file and rename.

Release tests, IR profiling, Lake CLI and cache, the rebuilt runner's
IR evaluation suite and `@test/aot/ir-aot` passed. The latter checks
five versus six steps, 32 calls on eight domains, changing a live
interpreted body, replacing it by an extern and changing compiled code.
All 235 Induction declarations matched. See FASTER.md for measurements.

## 2026-12-16 · Compile the common frontend functions

`make ir-frontend` builds `_build/ir_frontend.exe` for the pinned library.
The selection is the intersection of two instruction profiles. With
direct primitive resolution, median execution fell 25% on two list
proofs, 15% on HashMap.Basic and 17% on held-out Decide. All 125
declarations matched. See FASTER.md for the costs and measurements.

Release runtests, the compiled runner's IR comparison suite, shell
argument forwarding and `@test/aot/ir-aot` passed. The latter checks
the compiled/interpreted boundary and rejects a missing body before
generation. Rechecked the original generator modes on Sample.lean.
The experimental runner trusts names and charges fuel only for
interpreted work. Keep it separate from kernel replay.

## 2026-12-16 · Share process environment updates across IR domains

`Ir_environment` coordinates reads, writes and concurrent launches.
The new `osSetenv` and `osUnsetenv` probes cover Unicode, empty values,
overwrite, deletion, invalid inputs and child inheritance. A separate
128-call batch matched stock Lean byte for byte on one and eight domains.
Release runtests, IR profile, Lake CLI and cache, verified modules and
the IR evaluation suite passed. See FASTER.md for launch measurements.

All 2,588 companions decoded. Of 1,029 externs, 866 have native or family
implementations, 66 use exported Lean and 97 remain open. Only
`Lean.Dynlib.Symbol.runAsInit` remains open in the default frontend scan.

## 2026-12-16 · Keep direct frame stores and test the allocator

Removed both immediate-result forwarding experiments and the
optional-slot representation. See FASTER.md for counts and timings.
The exhaustive jump test now checks the frame allocator against the
same independent model. It passed with a 32k-word minor heap.

## 2026-12-16 · Check binder boundaries and metavariable keys

Pulled and rebuilt Gruszka 757d777 and slean-kcheck 488e74392.
Gruszka's binder_indices test passed. LeanOx's selector has two
valid binders, so truncation to either would accept an invalid term.
The new assignment probe exercises the three insertion paths in
slean 41b831fb4 with 96 keys. Keep the name hash confined to private
name tables. The shell test checks the shared frontend categories
without requiring native startup or interpreter timings.

## 2026-12-16 · Inline expression dispatch at bindings

The two busiest CPU symbols on the long list proofs were Ir_eval.run
and expr. Inline only the binding call site and keep tail calls in
tail position. Inlining the leaf reader as well lost instructions.
The diagnostic counts and interleaved runs are in FASTER.md. Both
full proofs matched before and after. Measure the use immediately
following a binding before attempting any further fusion.

## 2026-12-16 · Reuse the first closure target at each site

Ir_code stores one machine-local function cell per application site.
Ir_eval reads fresh captures on each call and uses a string-specific
table for all other names. Replacing entries on every miss hurt
alternating and rotating workloads. See FASTER.md for comparisons.
The frame test shares a closure between two machines with different
extern bindings. The Lean probe rotates functions and captures.

On slean's fast_kernel_own_terms, every typeclass request was OfNat.
All 24,004 cache trace lines matched stock Lean in order on eight
domains and both theorem bodies agreed. Only one lookup hit.
Next sample the work inside those searches with tracing disabled.

## 2026-12-16 · Separate timer freshness from scheduling latency

The eight-domain comparison observed an already completed third
promise on a short repeating timer. A preempted caller may see this
legitimately. Wait for the actual short tick and use a long period
after the immediate first tick to check that a fresh promise is
pending. The controlled clock now checks that exact third promise
and its deadline before racing stop with a detached callback.
The runtime timer code is unchanged.

## 2026-12-16 · Measure Lean frontend phases across fibers

Ir_profile implements Lean.profileit and displayCumulativeProfilingTimes.
The per-machine option cache skips repeated getter calls. Each worker
detaches its current frame at Await. The ir-profile oracle checks
nested timings, output order, redirection, thresholds and worker totals
against stock Lean on one and eight domains. The separate shell-only
blocked Task.get counter in slean c6dc5e614 remains outside this change.

The 1,500-element list proofs matched stock Lean. Typeclass inference
took 13 worker seconds. Next measure which class heads dominate and
how often the same goal recurs. See FASTER.md for the disabled path.

## 2026-12-16 · Gather resolved arguments into fresh frames

Ir_frame keeps arity checks and closure binding. A small C allocator
fills the caller-supplied slots before publishing the frame. Keep the
Ir.arg representation and the unit encoding in sync with this stub.
The new wide-frame test forces a collection with a young argument.
It passed with default and small minor heaps. Release runtest, the
verified modules, both Lake comparisons and the one/eight-domain IR
suite passed. See FASTER.md for the list and map comparisons. The
kernel additions took about 20 ms across both 1,500-element proofs.
Next address the missing Lean.profileit timings in Ir_os.

## 2026-12-16 · Compare bitvector evaluation and initializer failures

Reviewed slean through c6dc5e614 and rebuilt slean-kcheck. Gruszka
remained at bdaa3bd. The one/eight-domain IR comparison now evaluates
the same terms whose hashes it checks, plus division by zero and
shared operands. The plugin oracle checks that a second action never
runs after a failure. The linker test also checks that a failure
stops the next import. All three passed. The source fixture
fast_kernel_own_terms is a candidate for profiling, see GOAL.md.

## 2026-12-16 · Record swaps as reversible edits

Both swap primitives use Varray.swap. A swap reverses itself under
the family lock. An assignment restores the saved value. The update
helper shares the history bound and copy path. Keep both callbacks
inline. The compiled benchmark allocates 33.28 million words with
them and 38.48 million without. See FASTER.md for alternating runs.
The array tests read every saved version after mixed swaps and writes.
The IR test compares repeated insertion with stock Lean.

## 2026-12-16 · Classify runtime values by header

A constructor's identity word distinguishes it from an ordinary host
block. Check the wide exception before casting. The layout tests cover
host payloads and the 254/255 boundary across compaction. Release
runtest, both Lake comparisons and the one/eight-domain IR suite passed.
See FASTER.md for the paired map, compiler and import timings. For
the next experiment see Array.swap in lib/ir_primitive.ml and the
version reversal in lib/varray.ml.

## 2026-12-16 · Cross-read Lake dependency caches

Run the release Dune alias @test/lake-cache. It also runs under
@oracle and on compared source builds containing LakeMain. The two
drivers matched seven cache files and four package URL map cases.
Both use the installed Lean compiler for package jobs. See GOAL.md
for the upstream revisions and the memory scheduling question.

## 2026-12-16 · Preserve frozen array versions

Reproduced an out-of-bounds access on the original array after a
snapshot of its popped version. Frozen cells now record the full
extent. A single inlined callback brackets buffer operations and
releases the lock on decoding failure. The interface hides cell state.
Release runtest, the IR differential suite, Lake CLI and verified
modules passed. See FASTER.md for the allocation check and mixed
eight-domain timings. Import diagnostics point to tree insertion
as the next target for profiling.

## 2026-12-16 · Measure shared scoped extension traversal

Run make bench-lake-import JOBS=8. ImportBench reuses Lean's own
ScopedEnvExtension.addImportedFn on the imported arrays after
finalization. A control descriptor counts global entries and leaves
namespace grouping in place. The first profile found 71 scoped
controls among 214 callbacks. The control was small relative to
simp and instance registration. Measure DiscrTree.insertKeyValue
and the persistent maps used by both before optimizing the common loop.

## 2026-12-16 · Keep mapped constructors in direct primitive calls

Ir_eval uses Ir_value.leaf for direct primitives. The general extern
adapter still uses view. The frame regression pushes a mapped
constructor and string into a mapped empty array and checks physical
sharing for the constructor and host decoding for the string.
Release @runtest, @test/lake-cli and test/ir_eval.py passed. All
94 HashMap.Basic declarations matched in every measured build.

Against 470d3a5 the import probe fell from 3.029 to 2.867 s with
extensions. Allocated words fell from 621 to 563 million on one domain.
Cached Lake setup fell from 4.102 to 3.944 s, fresh from 4.764 to
4.565 s. See FASTER.md for minimums, medians and controls.

Run make bench-lake-import JOBS=8. Its separate callback profile
found the three largest costs in scoped extensions for simplification,
parsing and instances. Trace Lean/ScopedEnvExtension.lean next.
Each entry can depend on the accumulated state.

## 2026-12-16 · Index linked IR by direct entry references

Ir_index builds a read-only table in link order. The OxCaml non_float
bound on Ir.entry permits unboxed nullable slots. Tests cover the empty
index, both orders of duplicate loads and eight-domain shared decoding.
Release @runtest, @test/lake-cli, ir_link_test and ir_reach.py passed.
The latter reached 185,716 functions starting from the Lean startup
actions and runFrontend, with one open plugin initializer.

See FASTER.md for alternating pairs against e7c2f95. Eight-domain
median linking fell from .411 to .306 s, with a smaller overall
gain compiling Promise. HashMap was flat. Kept the full logical
reader. Run python3 -B tools/bench_lake.py 8 _build/default/tools/ir_run.exe
to compare stock, serial and parallel. Next isolate the extra time in
cached Lean lakefiles compared with TOML. Both fresh and cached paths
load the environment with extensions in Lake/Load/Lean/Elab.lean.

## 2026-12-16 · Run LakeMain on the evaluator

Run the release Dune alias @test/lake-cli for installed IR, or
python3 -B test/lake_cli.py _build/default/tools/ir_run.exe
_build/bootstrap-toolchain-isolated-3d7121d/ours for the isolated tree.
Compared source builds containing LakeMain now run this after clients.
Inspired by slean 98fae50df, the two-provider workspace matched
stock Lake on nine commands and 22 files including an archive.
A separate Lean project passed both directions of compiled configuration
reuse and invalidation. The Lake driver runs on LeanOx, while child
jobs still use the pinned Lean executable. Measure startup separately
from lakefile elaboration and child processes.

## 2026-12-16 · Compare compiler IR and rebuild the shell twice

The frozen d6c6830 stage in _build/bootstrap-lean-stage2 finished.
All 2,419 modules, 212,738 logical declarations, 288 example declarations,
19 stock clients and 43 uncached eight-domain checks passed. Keep both
stages intact. Separate --ir comparisons against stock and between
stages matched 392,837 decoded declarations each. New source builds
check companion IR before publishing a manifest and before selecting
a compiler. Proof checking still runs with IR disabled.

Run make bootstrap-shell STAGE1=_build/bootstrap-lean-stage2 JOBS=8.
The stock Front entry builds Run, which builds itself and then the
second shell builds LeanRoot. Both shells matched stock on 74 logical
and 161 IR declarations. All three clients and kernel checks passed.
Release tests, the mismatched and missing IR tests, Init.Prelude
and make verified-modules verified-scheduler passed.

Reviewed slean through 98fae50df and rebuilt slean-kcheck. Gruszka
remains at bdaa3bd. Next compare LakeMain CLI behavior with stock
Lake using _build/bootstrap-toolchain-isolated-3d7121d.

## 2026-12-16 · Rebuild and exercise the LeanOx shell

Run `make bootstrap-shell STAGE1=_build/bootstrap-clean-d6c6830 JOBS=8`
to compile Run.lean with the verified compiler IR, then compile
LeanRoot directly with that shell. The 74 and 2 declarations matched
stock Lean. Both clients agreed. Uncached checks covered 161,051
and 212,554 declarations with zero errors. This gate leaves the
compiler tree unchanged. The frozen second stage passed 2,393 matches
and continues independently. Stock Lean accepted the new positive examples, including a remaining
non-proposition goal (use-custom-data-stock). The fast parser and kernel
smoke test uses a minimal local provider in use-custom-fast.

The shell shares option spellings and parses grouped short flags.
Plugin loading goes through Lean's option handler and the existing
explicit IR bindings. Release @runtest, ir_main.py and ir_plugin.py
passed, including the partially consumed -r group, nested loading,
an initializer error and an absent binding. See FASTER.md for timing.

## 2026-12-16 · Closure calls in the interpreter

Resolved saturated closures fill the frame directly from the captured
list and the caller. Reuse the existing direct call path for ordinary
calls. The IR frame test covers cold and warm calls, operand permutation,
partial application, host overapplication, mismatched arity and fuel.
Release @runtest and test/ir_eval.py passed, including benchClosure
against stock Lean on one and eight domains.

The closure loop allocated 29% fewer words on one domain and took
23% less time by median paired ratio on eight. A randomized duplicate
baseline helped investigate direct recursion. No clear change for
ordinary calls or full HashMap compilation. See FASTER.md for the
controls and constant profile. After startup, lazy constants consumed
only .016% of Induction interpreter steps. Prioritize repeated work
when selecting AOT targets. The frozen second stage is still running
and passed 2,266 matches.

## 2026-12-16 · Measure startup from the linked IR

The evaluator and ir_reach share Ir.iter_initializers. The scan uses
actual actions and includes partial applications. Pass a module after
the worker count for startup alone. Add --constants to include every
lazy nullary definition. The Init comparison found 56 names at startup
and 22,862 with constants. Profile executed constants next. See FASTER.md
for timings and the comparison with slean 891f5ee26.

Release @runtest, ir_link_test, ir_reach.py, ir_plugin.py and ir_eval.py
passed. Eager frontend reports matched on one and eight domains. The
census decoded 2,588 companions without failures. Of 99 open externs,
only Lean.Dynlib.Symbol.runAsInit appears in the frontend graph.
The frozen second stage passed 2,040 matches and continues separately.

## 2026-12-16 · Functions in verified modules

The arrow converter supports OCaml callbacks and returned Lean
closures. Generic.foldPair and Generic.compose exercise both directions.
The Lean proof assumes pure total functions. Host exceptions propagate.
Dependent signatures fail before either output file is replaced.

Release @runtest and make verified-modules passed. Generic checked
1,271 declarations with zero axioms and emitted identical files on
one and eight domains. Access retained identical linked machine code
despite variable parallel timings. See FASTER.md for the repeat.
The frozen second stage continues past 1,935 matches.

## 2026-12-16 · Polymorphic verified exports

Lean type binders become OCaml type variables. Local extensible variant
constructors carry opaque values through generated code. The generic
client tests an exchange across two universes, a reference shared by
two leaves, an erased slot between data arguments and a polymorphic
constant. Quantified propositions are rejected. The JSON driver keeps
its concrete entry restriction.

Release @runtest and make verified-modules passed. Generic checked
1,267 declarations with zero axioms. Both generated files matched
across one and eight domains. Relative to the first prototype,
sharing converters within each call reduced the duplicate probe
from 568 to 440 bytes. Access stayed at 272 bytes per ticket.
See FASTER.md for the compiler and client measurements.

Pulled slean to 8d06f4ea0 and rebuilt slean-kcheck. Gruszka remained
at bdaa3bd. The frozen second stage continues past 1,874 matches.
It uses the original runner, independently of these binding tests.

## 2026-12-16 · Type parameters in verified OCaml modules

Entry_schema distinguishes declaration parameters, applications and
uniform references within a family. A module request shares reductions
for its closed entries. The generated module constructs closed codecs
once. The concrete API still rejects indexed and value-dependent types.
The new test covers two uses of Tree, a two-parameter record, a mutual
family, a large Nat and a rejected negative leaf. Steps also tests
unboxing a universe-polymorphic family at Nat.

Release @runtest and make verified-modules passed, including stock Lean
checks for Generic.lean and Inductive.lean. Generic checked 1,259
declarations with no axioms. One and eight domains emitted identical
files. The per-call prototype allocated 2,856 bytes per four operations,
the final code 992. Access stayed at 272 bytes per ticket. The isolated
compiler probe allocated 10.8% less than 6c94dd4. See FASTER.md.
The frozen second stage passed 1,696 matches and remains in progress.

## 2026-12-16 · Mutual families in verified modules

The generated Steps module crosses both ways between EvenSteps and
OddSteps. Stock Lean checked examples/Inductive.lean. LeanOx checked
1,310 declarations without axioms and required twoSteps. One and eight
domains emitted identical files. The linked OCaml test exercised depths
through 100. An indexed sibling fails generation and leaves previous
outputs intact. Release @runtest and make verified-modules passed.

The original family traversal allocated more on Access. Sharing closed
schemas within a generation request reduced allocation 14.4% versus
ad980bc in the isolated binding probe. Whole-compiler median wall time
was flat. See FASTER.md for the distinction. The frozen second stage
continues with 1,490 matching modules. General type parameters and
indices remain open at the OCaml boundary.

## 2026-12-16 · Recursive verified modules

Entry_schema now separates public type discovery from term lowering.
A self reference uses the enclosing variant's codec. The access example
checks both directions on finite rule trees. Stock Lean checked the
source, and LeanOx checked 1,265 declarations with zero axioms.
Release @runtest and make verified-modules passed. The original policy
and quota outputs matched byte for byte. Compiler timing and the
remaining uncertainty in eight-domain instruction counts are in FASTER.md.
The scheduler still explicitly trusts propext and Quot.sound.

Dropped the explicit-release slot experiment after allocation samples
showed less than 1% savings. The interpreter layout remains unchanged.
Second-stage submissions continued throughout, passing 1,291 modules.

## 2026-12-16 · Lean shell frontend options

`LeanOx.shell` passes frontend options to Lean 4.36's own processor.
`LeanOx.run` uses that same path, including the switch that forces
IR emission. The generated FFI configuration now holds the compiler
target. The old banner reported Darwin 25.2.0 on this host, while
the compiler was built for Darwin 24.6.0. Both one and eight domains
matched the stock banner. The expanded test/ir_main.py passed,
including importing the output with stock Lean and rejecting an
unsupported process limit. A separate eight-domain stdin probe
evaluated 21 * 2 and printed 42 on both runners. Release @runtest passed.

Pulled five slean commits through 3f8e6b57c and rebuilt slean-kcheck.
Gruszka remained at bdaa3bd. The frozen second stage continues in
`_build/bootstrap-lean-stage2` with over 1,000 matches.
Two scratch profiles in FASTER.md point to slot packing across ordinary
calls. The 79.8 million word gap is an estimate. The evaluator's layout
is unchanged.

## 2026-12-16 · Recursive frame tests and allocation profile

Kept fresh IR call frames. Both reuse variants sped up rotations but
neither cleared the eight-domain map comparison in FASTER.md. The
tests cover simultaneous parameter moves, arity, exact step budgets
and collection of the previous iteration's local during a non-tail
probe. Release @runtest, ir_frame_test and make verified-modules passed.
The isolated toolchain snapshot passed all seven checksum checks.

Second-stage submissions paused for measurements from 02:26:33 to
02:30:04, 02:30:45 to 02:37:03 and 02:37:39 to 02:43:43 local time.
The coordinator resumed and passed 825 matching modules. Leave it
running. Profile ordinary direct calls next.

## 2026-12-16 · Isolated first stage through the full toolchain

`_build/bootstrap-toolchain-isolated-3d7121d/run.sh` exited successfully.
It reused the 2,419 verified modules from d6c6830 and built another
172 with two workers in 1,678 seconds including pauses. Its manifest
matches the 2,591 installed module names. All 224,237 declarations and
proofs matched. The rebuilt compiler matched the ten examples (288
declarations). All 21 clients and 50 distinct uncached checks passed.
The run used 3d7121d binaries with the new queue. Preserve the frozen
snapshot and comparison manifest. The separate Lean second stage had
697 matches when its queue paused at 02:26:33 for the tail-call test.

## 2026-12-16 · Unix event polling options

Ir_poll enables cumulative idle measurement and SIGPROF masking for
Loop.configure. Release @runtest and test/ir_eval.py passed. The first
run missed all three reset windows under load. Only a missed deadline
now doubles the next trial's window. The test still fails immediately
for an on-time reset with an early firing. See FASTER.md for the local
callback and descriptor list measurements. ir_census decoded 2,588
companions without errors, with 864 native or family implementations,
66 exported definitions and 99 open.

The rebuilt toolchain matched all 288 declarations in the ten examples
and passed its clients. Its uncached checks are running. Benchmarking
paused new submissions from 02:18:44 to 02:19:41 and from 02:21:41 to
02:22:42 local time. Both queues resumed.

## 2026-12-16 · IR step boundaries and binding dispatch

Release ir_frame_test passed with the retained dispatcher. A nested
call mutates a cell. The test stops at every fuel boundary to verify
when the write happens. The separate loop over Let and Clear increased
instructions and paired time. See FASTER.md.

Both bootstrap coordinators resumed after a benchmark pause from
02:09:44 to 02:13:28 local time. The isolated comparison matched all
2,591 modules and 224,237 declarations. Examples and checks remain.

## 2026-12-16 · Run source programs through Lean's shell

The trusted IR runner accepts --entry NAME followed by literal argv.
See README.md for tools/Run.lean. The shell calls runMain with the
newly elaborated environment. A missing main cannot accidentally run
the linked LakeMain entry. Proof replay has no path into this runner.

Release @runtest, test/ir_main.py (eight stock --run comparisons),
test/ir_plugin.py, test/ir_eval.py and all fourteen test/front_end.py
fixtures (2,861 declarations) passed. The census decoded 2,588
companions without failures. 863 externs have native or family support,
66 have exported implementations and 100 remain open.

Updated and rebuilt slean-kcheck b5a345d3d and gruszka bdaa3bd.
Gruszka 0.3.6 packages the cache sizing measured in FASTER.md.
slean 29b85399e checks spent heartbeats and remaining native stack.
Our task-local budget already charges previous checks. Exhaustion
and Stack_overflow surface as kernel errors. The counters and stack
models differ. See FASTER.md for the new IR binding profile.

The isolated toolchain extension matched 172 of 172 modules. Its
remaining gates and the separate second-stage run are still pending.

## 2026-12-16 · Case dispatch measurements and regression coverage

Retained the linear interpreter after six alternating pairs. See
FASTER.md for the measured cost of direct branch tables. The frame
tests now check nonzero tags, gaps, duplicates, max_int, defaults,
missing branches and exact fuel use. Release @runtest, make
verified-modules and make verified-scheduler passed on the retained
code. The parallel example printed 10 26 19 => 55.

Both bootstrap coordinators resumed after the benchmark pause from
01:47:02 to 01:51:08 local time. Elapsed times include that pause.
The second stage had 194 matches and the toolchain extension had
111 at 01:53. Both runs are still in progress.

## 2026-12-16 · Verified module rejection tests

Extended test/verified_module.sh with two well-typed theorems that
cannot justify the requested interface. One uses the export only in
the proof of a reflexive equality. The other takes the desired integer
bound as a hypothesis. The release CLI rejected each with the expected
diagnostic and preserved both generated files byte for byte.

## 2026-12-16 · Clean Lean closure and longest-path scheduling

The frozen d6c6830 run exited successfully. All 2,419 module pairs
matched, including 212,738 declarations and their proofs. Its rebuilt
compiler matched the ten examples (288 declarations). All 19 stock
clients and 43 independent uncached checks passed. The three binary
digests still match. Preserve `_build/bootstrap-clean-d6c6830` while
the second stage uses it.

The second stage in `_build/bootstrap-lean-stage2` verified the first
stage and started from its IR. It uses the original frozen driver.
The separate `_build/bootstrap-toolchain-isolated-3d7121d` run uses
3d7121d binaries with this checkpoint's scheduler. It verified all 2,419
copied modules and started building Lake. Both have private snapshots,
a run.sh and a build.log. Neither comparison is complete.

Following slean d129492e0 crates/slean-build/src/dag.rs, the Python
coordinator now keeps ready work in a heap and sends only jobs with a
free worker to the executor. See FASTER.md for the trace replay and
live paired measurements. Release @runtest passed, including queue
ordering, failure, cycle and repeated-import cases. The smoke run
matched all 90 declarations across eight modules with installed Init.

## 2026-12-16 · Lean plugin initialization from linked IR

The Unix runner accepts repeated `--plugin-ir LIB SYMBOL MODULE`
bindings. Each build supplies a trusted pairing. The native library
and symbol must load, and the named module must have IR and an object
file on the search path. No native Lean pointer crosses into OxCaml.
An unbound symbol fails. The default census still counts runAsInit as
open because general native plugin loading remains unsupported.

The first prototype tracked recursion by domain. Lean tasks can yield,
so the final version reuses Ir_sync's recursive mutex, which identifies
the task when inside the pool. Imports and plugin loads use the same
once-only traversal. An initializer's IO error is catchable in Lean.
Like the emitted C, the traversal marks a module started before imports.

On macOS test/ir_plugin.py built one library with three initializers
and checked nested loading, a shared reference and error recovery
against stock Lean. Both 64 calls on eight domains and 64 tasks with
a suspending initializer ran each module once. Negative tests covered
missing, unknown and duplicate bindings. Release @runtest and the full
IR oracle passed. Linux and native-only plugins remain untested.

## 2026-12-16 · Unix dynamic libraries and process lifetime

Checked the pinned Lean.LoadDynlib and slean d129492e0
slean-frontend/src/cpp/dynlib.rs. Ir_dynlib loads globally and resolves
symbols. A symbol holds the library. Runtime.markPersistent and
Runtime.forget now retain the whole reachable graph for the process
lifetime, including a nested handle. Repeated calls retaining large
snapshots can increase memory in a long-running runner.

Release @runtest and test/ir_eval.py passed. The loader probe matched
stock Lean on macOS for 256 calls each on one and eight domains. A
separate library with a destructor confirmed that collection while a
symbol survived kept the handle open, collection after the symbol died
closed it and a forgotten wrapper retained its library until exit.
FASTER.md records the source compilation control. Linux remains untested.

The census found 862 native or family implementations, 66 exports and
101 open calls. From 39775 roots ir_reach visited 195233 functions.
Only Lean.Dynlib.Symbol.runAsInit remains open in this closure. A native
initializer returns a Lean IO result and may install native registrations.
Neither is represented by calling an arbitrary symbol and ignoring its
result. The interpreter still rejects that operation.

## 2026-12-16 · CPU, memory and interface records

Compared slean d129492e0 uv/sys.rs and uv/net_addr.rs with Lean 4.36.
The pinned libuv 1.52.1 already handles platform-specific CPU speeds,
memory constraints and network interface ordering. On this Mac a
stock probe returned different amounts for free and available memory.
LeanOx now uses the same archive for these six queries. No extra event
loop is started. The public record sizes and offsets were checked
against the local libuv 1.53 header. Linux remains untested.

Release @runtest and the IR oracle passed. The latter checks both
domain counts, including CPU time progression and a digest of every
interface field. A further 512 calls with a small minor heap gave the
same output at one and eight domains. See FASTER.md for the DNS control.
The full census decoded 2588 companions with zero failures. Of 1029 externs, 860 have a native or family implementation,
66 use Lean exports and 103 remain open. The same three Dynlib calls
are reachable. With LEANOX_UV=off the census returned to 109 open and
four domains checked all 96 declarations in test/data/demo.ndjson.

## 2026-12-16 · Native I/O promises and socket cancellation

The TCP control for c580a85 exposed a full collection during a wait
that only the event loop could satisfy. Ir_task now registers a weak
reference once both conditions hold. Lean has requested the result
task and the native owner has let go. The order is immaterial.
Ir_dropped owns the weak table and the idle-pool collection policy.
Watching every cancelled timer initially cost 111 ms versus 83 ms
for 4096 timers. The final version skips unobserved cancellations.

Ir_async.Read shares a ticketed read slot between TCP and UDP.
Reviewed slean 38b02f38d uv/tcp.rs and checked overlap, cancellation
and reuse against Lean 4.36.0. In particular, a caller retaining the
promise after cancelRecv still sees it pending. The old TCP adapter
filled it immediately. A detached callback cannot consume a later read.

Release @runtest, make verified-modules and test/ir_eval.py passed.
Repeated timer and TCP cancellation on one and eight domains passed.
FASTER.md records 21 pairs for the mixed timer batch and nine for TCP.
Ordinary dropped promises still depend on GC timing, and a watched
promise elsewhere can still trigger collection during a native wait.

## 2026-12-16 · Ordered alarms and repeating timers

72f0a3f raised Z.Overflow on a live UInt64 timeout and rebuilt the
entire future queue on each event-loop wake. Ir_loop now splits off
due deadlines. Only earlier alarms poke the nonblocking pipe. Ir_timer
pairs the active promise and key in one constructor under a per-timer
lock. As in slean's uv/timer.rs at 38b02f38d, zero-period repeaters use
a 1 ms period and a timer with no outstanding promise need not be kept
alive by the loop. LeanOx skips idle ticks arithmetically on demand.

Release @runtest and test/ir_eval.py passed. The clock functor exercises
stale callbacks without sleeping. Lean probes checked wide timeouts,
resume after missed ticks, reset, cancellation, and TCP and UDP traffic
on one and eight domains. See FASTER.md for the 8,192-timer queue
measurement (695 to 48 ms median), the small cases and socket controls.
The isolated bootstrap resumed on its original binaries.

## 2026-12-16 · Toolchain-specific compiler flags

Reviewed slean 38b02f38d's config.rs and slean-leanc. LeanOx captures
the installed 4.36.0 values, including leading spaces, at build time.
The IR oracle passed on one and eight domains for raw and expanded flags,
both link modes and paths with spaces. In _build/bench/resources/ffi,
Link.lean evaluated by LeanOx supplied arguments for the bundled clang.
Both modes linked hello.c. Static execution printed Lean ABI after a
Lean string allocation. The shared mode was only linked.

The census found 854 native or family implementations, 66 exports and
109 open externs. The same three Dynlib calls remain reachable. With
Lean absent from PATH the checker built and checked demo.ndjson. That
build lacks both CaDiCaL and flags, leaving 160 open. The isolated source
bootstrap is still running against its own frozen binaries.

## 2026-12-16 · Exercise optional returns in plain module generation

The full release suite still expected Policy.optional to fail after
c501ab1 added Option support. Its generated interface now participates
in bindings_test, where a 100-bit Nat must return as Some of the same
value. The previous-file check now uses an unsupported higher-order
argument and still checks duplicate names. Stock Lean accepts both
definitions.

## 2026-12-16 · Unix process resources and Windows database diagnostics

Compared slean 38b02f38d (`uv/system.rs`, `uv/sys.rs`, `io.rs`) with
stock Lean 4.36.0. Its bundled libuv normalizes Darwin peak RSS to KiB.
The process ID narrows to 32 bits, while priorities outside -20 through
19 must fail before narrowing. The release IR oracle passed at one and
eight domains. It compares all sixteen resource counters for monotonicity,
checks priority reads, a same-value write, missing processes and invalid
priorities, and compares both Windows database errors on Unix. Linux and
actual priority changes were not exercised.

The census decoded 2,588 companions with no failures. Of 1,029 externs
850 are native or handled by family, 66 are exports and 113 remain open.
From 39,775 roots the front end reaches only three missing dynamic library
operations. With LEANOX_CADICAL=off it reaches thirteen. A native plugin
needs a compatible runtime and initializer ABI, including object ownership
and library lifetime. Loading a symbol alone would leave those obligations
open.

## 2026-12-16 · Verified policy decisions

Require readerReviewDenied alongside the two editor cases. The OCaml
client checks all four role and lock combinations with zero and 2^100.
The contract suite accepts coverage through a predicate and rejects an
indirect axiom dependency and a bound on swapped arguments. Both clients and the
failure tests passed with `make verified-modules`. In a temporary copy,
granting readers access failed only readerReviewDenied and produced
neither file. The valid generated access.ml stayed byte-identical.

The saved IR index experiment was removed. See FASTER.md for the
comparison including initialization and execution.

## 2026-12-16 · Full toolchain comparison passed

The frozen 6f01d2a extension in _build/bootstrap-toolchain exited zero.
Its compared-library.json matches the exact set of 2,591 names under
the pinned Lean 4.36.0 library. The log reports zero differences on
224,237 library declarations and 288 example declarations. The script
ran all 21 stock clients, then 50 distinct uncached root checks with
four domains and zero errors. This was a staged build from 2,584
reused modules. It predates the latest runtime additions. Keep the
fresh isolated rebuild and the second-stage comparison separate.

## 2026-12-16 · UDP on the shared event loop

All fifteen UDP externs resolve. The release IR oracle passed at one
and eight domains. Probes include empty and oversized packets, loopback
multicast membership, cancellation with and without a retained promise,
IPv6 and rebinding. Stock Lean on macOS accepts a second bind, requiring
SO_REUSEPORT. Unverified areas include multicast delivery, nonlocal
networks and other platforms. Census 844 native + 66 exported leaves
119 open. The frontend reaches the same five.

Four alternating pairs on eight concurrent TCP probes before and after
the shared socket changes gave .451 / .578 → .343 / .471 s in execution,
1.900 / 2.135 → 1.990 / 2.260 s whole process, 712 / 713 → 712 / 715
peak MB, min / median. Identical 36,168 steps. Builds overlapped and
the timing spread exceeds the differences.

slean advanced 32 commits to 38b02f38d and slean-kcheck rebuilt
with --locked --release. Gruszka stayed at 3e395ad. The first scheduling
comparison following 3e5a66683 is in FASTER.md. Keep the current cap.
The toolchain build matched 2,591 modules, all ten examples and all 21
stock clients. Check the final uncached root checks and exit status
before recording the full pass. The clean Lean build continues.

## 2026-12-16 · Async DNS, random bytes and the Lake comparison

The release IR oracle passed at one and eight domains with forward
and reverse DNS and System.random. The separate queue grows to four
domains. A stress batch of 128 blockingQueries calls matched the pinned
Lean result at both domain counts (726,912 steps each). Inputs were
local. Unverified cases include IDNA conversion and resolver failures
outside the local machine. Census 829 native + 66 exported, 134 open.
Reachability remains three dynamic library calls and two Windows queries.

Three alternating pairs of eight concurrent TCP probes before and
after sharing address conversion gave min / median .441 / .461 →
.240 / .362 s, 711 / 715 → 716 / 722 MB peak. Each ran 36,168 steps.
Source builds overlapped and timings are too noisy to infer a speedup.

The bootstrap-lake session exited zero. All 165 new sources, 2,584
modules (224,183 declarations), ten examples (288 declarations), 20
stock clients and 45 independent four-domain root checks passed.
The extension in _build/bootstrap-toolchain started after those gates
and verified its 2,584 reused modules. It runs the frozen 6f01d2a
driver with the earlier runtime. The independent clean Lean build
continues. Check both logs before updating GOAL.md.

## 2026-12-15 · Fourteen more Unix system externs

Std.Internal.UV.System now shares the IO path operations. Ir_system
implements synchronous process, account, clock, environment and OS
queries. The release IR oracle passed on one and eight domains, including
an empty TMPDIR, repeated trailing slashes, TMP fallback, embedded equals
in an environment value and group IDs with high bits set. The census
decoded all 2,588 companions. 826 native + 66 exported leaves 137 open.
The frontend still reaches the same three Dynlib and two Windows calls.

Three alternating eight-domain map pairs on top of both source builds
reproduced all outputs and 97,695,042 steps. Run min / median seconds
.953 / 1.334 → .955 / 1.090, peak MB 911 / 938 → 905 / 911. Contention
dominates those timings. No speedup claim.

The Lake run matched all 224,183 declarations across 2,584 modules.
Its follow-on examples, clients and kernel checks have to pass before
the queued toolchain extension begins. That extension uses the frozen
6f01d2a driver and binaries, independently of these runtime changes.

## 2026-12-15 · Account for the complete installed module inventory

bootstrap-toolchain extends bootstrap-lake with five roots. Lean's
header parser finds exactly the 2,591 installed .olean names, including
three legacy programs that have no separate IR. Both reuse and recording
check the output layout against the source header. Ten stage tests passed.

The pilot under _build/bench/toolchain-pilot used installed dependencies.
It first lacked LeanExport/Parse and Lake.olean in its partial search
tree. After supplying both, all seven additional modules matched stock
Lean including 54 declarations. All five roots checked uncached with
four domains. Stock Lean imported both generated LeanCheckers and replayed
the LeanRoot example from _build/bootstrap-lean. A separate init_build.py
run compared Leanc and LeanIR with 25 declarations. This still leaves
the complete bootstrap-toolchain source comparison to run after the Lake
stage. Keep the clean Lean rebuild and its second stage independent.

## 2026-12-15 · Optional values in verified modules

The library boundary derives OCaml option codecs in both directions.
Access proves the full role and lock policy for arbitrary optional
tickets. The client exercises all four states with absent, zero and
100-bit tickets and rejects a negative payload. make verified-modules
passed, including stock Lean, the scheduler and the newly included
contract rejection and output preservation tests at test/verified_module.sh.

The preceding release suite passed, with the late empty-tree frontend
check run separately. All 20 slean kernel comparisons passed at e2c976ddb.
Two closure-dispatch pilots increased frontend memory (FASTER.md).
Keep the typed loop. The Lake extension and clean Lean rebuild are
still running. Check their logs before recording completion.

## 2026-12-15 · Isolate frontend imports and start the Lake comparison

slean fast-forwarded aae365118 → e2c976ddb and slean-kcheck rebuilt
with --release --locked. Gruszka stayed at 3e395ad. The new Front
driver gets its import path explicitly, independently of compiler IR.
An empty tree rejected Init. The isolated second-stage pilot with the
new jump code matched all 2,372 declarations in the same three modules.
The eight bootstrap stage tests passed. The release suite and 20
slean cases are still in progress.

`make bootstrap-lake JOBS=4 EXTEND=_build/bootstrap-lean` adds the
separate source tree under src/lean/lake. The TOML and CLI client
passed on installed Lean. The ongoing 165-module extension started
before import isolation and has private copies of the tools in
`_build/bootstrap-lake`. Check build.log for results. The independent
clean 2,419-module run is also still in progress.

## 2026-12-15 · Resolve IR jumps to simultaneous frame moves

Ir_moves schedules last reads before writes, then rotates remaining
cycles with swaps. The interpreter now carries just the plan and the
shared destination code. The frame test and all 35,415 assignments
through arity five passed, plus a 100,000-slot chain and cycle. Six
alternating pairs after warmup reproduced map results and steps and
all 94 HashMap.Basic declarations. See FASTER.md for timing, memory
and allocation. Keep the typed frame. A generic array version retained
float dispatch in the execution loop.

The source coordinators paused new submissions during the quiet runs
and resumed at 23:29:35. Their totals and individual times across the
pause include that wait. Treat them as correctness runs. The broad
release and oracle suites were running at this checkpoint.

## 2026-12-15 · Separate compiler inputs from fresh library builds

Started the full clean comparison at d6c6830 with eight jobs, stable
copies of the three executables, SHA-256 sums and the expanded Make
recipe under `_build/bootstrap-clean-d6c6830`. Check its live process
and build.log before starting another. Still in progress at this point.

`bootstrap-lean-stage2` validates the complete compiler stage, then
rebuilds all sources without --extend. Seven stage tests passed.
With the earlier full stage as compiler, Init.Prelude, Init.Grind.ToInt
and Lean.Server.Test.Refs matched on 2,372 declarations. See GOAL.md
for the full second-stage command after the fresh run passes.

## 2026-12-15 · Reach Lean and compile examples with the rebuilt frontend IR

`make bootstrap-lean JOBS=8 EXTEND=_build/bootstrap-meta` adds 178
modules. The staged run reused 2,241 pairs and compared all 2,419
pairs, 10,523 direct imports and 212,738 declarations. The library
stage used the pinned frontend on the OxCaml runtime. A separate
replay from its manifest passed all 19 clients and 43 uncached
eight-domain checks. The new client found nextWorker in the compiler
IR and used its axiom-free proof. All 14 regular fixtures passed.

After comparison, the driver now links the rebuilt IR and the pinned
Front.compile shim to compile the examples. Tested that step separately
on the completed tree. All 288 declarations, ten clients and ten
eight-domain example checks passed again. A clean full build and a
full library rebuild with the new IR remain to do.

A Dune relink interrupted the first SAT example. Renaming a running
interpreter reproduced the missing file. IO.appPath now snapshots the
path at startup. The synchronized rename test and the 250 ms SAT
reproduction passed. A fresh executable moved after 10 ms was killed
by signal 9 on one run. A warm launch passed at that timing. Keep
long-running builds on a stable executable. The release and oracle
suites passed before the final ENOENT fallback, then the IR suite,
SAT reproduction and verified libraries passed with the fallback.

## 2026-12-15 · Generate verified OxCaml libraries with Dune

Run `make verified-modules` for the policy and scheduler clients.
`--verified-module` requires named theorem statements to cover the
exports through their definitions. The proof and executable dependency
walk rejects unlisted axioms. The scheduler explicitly accepts propext
and Quot.sound. `--int-bound` checks a universal Nat.le bound against
one input before offering OCaml ints. Review the actual properties.
The translation and host remain trusted.

The generated .mli shares its signature with the sealed implementation.
Nonrecursive records and sum types work across the boundary. Access
round-trips a request and a 100-bit ticket. Quota covers max_int and
negative rejection. A changed implementation, unrelated statement,
missing proof, axiom and partial bound failed without altering the
previous pair. One and eight domains emitted identical files.
The previous and new scheduler plans had identical raw text sections
under ocamlopt (otool -t), with 7,015 bytes of __TEXT and 3,208 of
__DATA each. The release runtest and oracle suites passed. The earlier
conversion checkpoint also passed all 20 slean fixtures.

## 2026-12-15 · Unfold wrappers before forcing closed Nat operations

Adapted slean 6459bbbda at aae365118. Store classifies successor and
binary operations once. Conversion can inspect the head without forcing
operands. Wrapped.lean checks both orientations, successor and a control
that must compute. The allocation regression and all 232 serial baseline
versus parallel export comparisons passed. See FASTER.md for the paired
runs. The broader release and fixture reruns were still running at this
checkpoint.

Regenerated the scheduler demo's Plan with both kernel checks. It matched
Dune's output byte for byte and the executable printed `10 26 19 => 55`.

## 2026-12-15 · Compare Lean.Meta and rewrite under binders

Ran make bootstrap-meta JOBS=8 EXTEND=_build/bootstrap-elab. The
2,232 earlier pairs kept their recorded digests. Nine new modules
matched in 72 s. Across 2,241 pairs the comparator checked 9,789
imports and 201,241 full declarations. All 286 declarations in nine
examples agreed. The 18 stock clients matched, and all 39 roots
passed uncached replay on eight domains.

LeanMeta uses viewSubexpr and replaceSubexpr to turn the projection
of the outer variable into its successor. An imported client checks
four applications by definitional equality. The library comparison
used a5acc01. Replay used the pending natural arithmetic change.
Lean.Compiler adds another 98 modules.

## 2026-12-15 · One scheduler source for the OxCaml demo and Lean.Elab

With 303a2f4, ran make bootstrap-elab JOBS=8 with
EXTEND=_build/bootstrap-all-tactics. The 2,178 earlier pairs kept
their digests. The 54 new modules matched in 385 s on eight processes
while other tests ran. Across the 2,232 pairs, all 9,700 direct
imports and 200,593 full declarations matched. The eight examples
matched on 285 declarations, all 17 stock clients agreed and all
37 roots passed uncached checks on eight domains.

The bootstrap now accepts example paths so it can compile the same
proofs/Scheduler.lean that generates Plan for the demo. Stock Lean
imports both versions and proves that each live index has a unique
owner. The demo prints 10 26 19 => 55. The separate comparison using
installed imports also matched all twelve scheduler declarations.
The previous 19 build plans are unchanged.

The release tests and oracle suite passed, including the comparison
of 10,642 counts and ranges. The twenty slean source fixtures passed
again on the final runtime at bd489c740. Next, Lean.Meta adds nine
modules. Lean.Compiler adds another 98.

## 2026-12-15 · Share each lock retry and publish task outcomes atomically

Ir_task_cell unifies a waiting or running task's callbacks with its
final outcome in one atomic state. The first publication wins. The
race test passed 24 rounds of 4,096 cells with eight observers per
cell, competing publishers and concurrent startup. Ir_sync now owns
the Lean synchronization primitives. Ir_monitor accepts a cell
implementation so tests can suspend and resume callers explicitly.

An exclusive release needs only one pending retry, even if another
caller acquires and releases the lock before the selected waiter
resumes. An abandoned retry wakes its peers. The deterministic tests
also cover losing the lock race and notifications before suspension.
The IR oracle matched 351 calls with Lean on one and eight domains.

FASTER.md records the failed one-wakeup-per-unlock experiment,
the mixed workload that prompted the atomic cell and the final
alternating runs. Eight-caller medians improved from 1.308 to .572 s
under repeated contention and 1.377 to 1.177 s on mixed tasks. The
nested tree benchmark was flat. These are task execution times.

## 2026-12-15 · Compare the Lean.Elab.Tactic umbrella

The new bootstrap-all-tactics target builds from source by default.
EXTEND=_build/bootstrap-grind reuses a previously compared library.
Only closed subsets of the planned graph qualify. The driver checks
both trees against the pinned sources and the recorded digests.
Examples and clients always run again. Five manifest tests passed.
In a separate two-stage build, extended Init.Prelude with
Init.Data.OfScientific.Basic and compared all 2,363 declarations.

For the large run, compared both existing Grind trees again to
seed the manifest. At 2597df1 built another 164 modules in 415 s
with eight processes. The 2,014 earlier digests stayed identical.
All 9,455 imports and 197,671 full declarations matched across
2,178 pairs. The seven examples matched on 273 declarations and all
16 stock clients agreed. The new cache proofs use no axioms. All
28 library roots and seven examples passed uncached kernel checks
on eight domains. The Lean.Elab root adds another 54 modules.

## 2026-12-15 · Compare channel shutdown and cancellation with Lean

Fast-forwarded slean from 4586985d4 to bd489c740 and rebuilt
slean-kcheck with the lockfile. Gruszka stayed at 3e395ad. Reviewed
the channel and cancellation ports in aeedf886c and 714208fc0.
The new probe runs Lean's definitions through our existing task,
promise and lock primitives. It distinguishes a blocked send to
a full buffer from a rendezvous after close. A second test cancels
a subtree and waits for a descendant before cancelling the root.

The IR suite matched all 344 calls on one and eight domains.
The twenty slean source fixtures still match the pinned Lean.

## 2026-12-15 · Verify bit-vector hashes and large-literal proofs

Pulled slean from 46b98a4fb to 4586985d4 and rebuilt slean-kcheck
with the lockfile. Gruszka stayed at 3e395ad. The computed field
ports in 820b48927 and the library build switch in bb2ec838c
suggested two tests. LeanOx uses the existing Lean definitions.
The hash probe covers all BVExpr constructors and both operator
families on one and eight domains. The omega example proves bounds
for a 128-bit offset split at 2^64. Stock Lean imports the proof
and uses it to construct two finite values. We compare proof terms
and results, without requiring the bignums to share storage identically.

Recompiled the six examples with 213c20f against both staged Grind
trees. All 265 declarations and 15 stock clients agreed. Replayed
the 27 library roots and six examples uncached on eight domains with
zero errors. The release test and oracle suites passed, including
eleven frontend comparisons. All twenty slean source fixtures matched.

## 2026-12-15 · One IR index for ownership and decoding

Ir_decl contains the immutable syntax and decoder. Ir loads companions,
shares one decoder per image and hides the atomic publication of bodies
behind Ir.decode. Removed the second owner table and the program-wide
decoded table and mutex. The linker and tools now share directory
discovery. The runtime and code generators share the callee traversal.

Compared against f0cae08 with the pinned library. The serialized module
orders, imports, exports, initializers, declaration names and selected
owners matched byte for byte across 2,588 modules, 420,770 selected
declarations and 211 exported symbols. Census and reach reports matched,
as did the 11,660-function frontend AOT listing and generated frameCalls
units. The shared reader test passed 25 times at limits 1, 2, 3, 8 and 10.

The old ir_show --entries failed on Init/Prelude.ir, .olean.server and
.olean.private because it omitted earlier parts. The inspector now uses
the reader's checked images. Scanned 12,940 parts with 158,011 extension
entries and checked every declaration count against the index. A search
directory ending in a separator now preserves the first letter of the
module name.

FASTER.md has the paired runs and the discarded frame experiment.
Median eight-domain link time fell from .543 to .411 s. The full
HashMap.Basic wall time improved in all six pairs. Uncached checks
of Lean on eight domains and Init on one stayed near parity.

## 2026-12-15 · Compare both frontends through Grind

Extended the verified BVDecide build by 90 modules with f0cae08.
Checked the pinned sources and copied artifacts on both sides before
reuse. The extension took 501 s on eight processes with other work
running. The planned imports, compiled headers, public and full
declarations including proof terms matched for all 2,014 module pairs
and 192,040 full declarations.

The six example pairs agreed on 262 declarations. All 14 stock Lean
clients matched. The new one uses three imported grind proofs and
reports only propext, Classical.choice and Quot.sound for each.
All 27 library roots and six examples replayed without errors on eight
domains with caching off. LeanGrind reached 181,747 declarations.

Run `make bootstrap-grind JOBS=8` for the full stage. The complete
Lean.Elab.Tactic root adds another 164 modules.

## 2026-12-15 · Match the source bootstrap through BVDecide

Extended the existing 1,728-module comparison by 196 modules on
eight processes. The first pass took 859 s with concurrent work.
After 888ecfc rebuilt Cutsat.Types and all 24 dependents on both
frontends in 496 s. Reused the other 1,899 modules after checking
their inputs and artifacts. This was a staged build. The last
worker wakeup adjustment was tested separately in the release suite.

The import plan, headers and ordered declarations including theorem
proofs matched across 1,924 module pairs and 188,236 declarations.
All five compiled examples matched on 256 declarations. Stock Lean
ran 13 clients against both trees. All 26 generated library roots and
five examples replayed uncached on eight domains with zero errors.
The Sat client reports a generated native verification axiom for
each bit-vector theorem on both builds. Proof checking kept IR off.

Run `make bootstrap-bvdecide JOBS=8` for the full stage. Next add
Lean.Elab.Tactic.Grind, another 90 modules on this toolchain.

## 2026-12-15 · Resume a suspended task directly on its worker

Ir_task_pool owns the shared queue, the private queues and the
sleepers. Ir_task supplies the handler for fresh work. A continuation
has that handler already. One outstanding count protects idle detection
and a fresh wakeup can pass to another sleeper before resumption.

The original runner crashed twice on batches of 21 depth-eight
task trees. The version that only removed the extra handler finished
twelve such batches. The retained pool finished 48 in separate
processes, all 1,008 answers equal to 6,561. This narrows the fault
without establishing its cause. The oracle now compares a batch with
stock Lean. The previously failing DTreeMap.Internal.Balancing also
matched on all 356 declarations and replayed without errors.

Repeated the budget and domain test 30 times at each of five domain
limits (1, 2, 3, 8 and 10). Release tests and oracles passed, including
all nine frontend proof comparisons. See FASTER.md for the paired runs.

## 2026-12-15 · Check cross-width arithmetic from the slean review

Pulled slean 425d51c3d to 46b98a4fb and rebuilt slean-kcheck
with the lockfile. Gruszka stayed at 3e395ad. The changes in
9e44a75f5 made word remainders by naturals, machine-width powers,
Nat.blt and Rat.ofScientific useful comparison cases. LeanOx executes
the pinned definitions already. Kept one oracle covering zero,
divisors above each word width, signed and unsigned wraparound and
both exponent signs. All six inputs matched on one and eight domains
and all twenty slean kernel fixtures agreed with Lean.

## 2026-12-15 · Restore nested mutual declarations in Lean's order

The first 1,924-module comparison found one discrepancy at private
declaration 218 of Lean.Meta.Tactic.Grind.Arith.Cutsat.Types.
The names EqCnstr.rec and LeCnstrProof.ofDiseqSplit share ten low hash
bits. Checked the restoration sequence against Lean 611c117bf in
src/kernel/inductive.cpp and slean 425d51c3d. Kept constructors
grouped by family and replaced a repeated indexed list traversal with
a linear pairing of the declarations and cases.

All 748 declarations of the rebuilt module agreed. The smaller
LeanDeclaration regression fails at declaration 22 on ad35ea2 and
matches all 112 declarations with the corrected bridge. Stock Lean
imports both outputs and checks the two recursors and the auxiliary
one for List Step. The rebuild of all 24 dependents is in progress.

## 2026-12-15 · Batch import discovery and verify the schedule

The pinned Lean parser now processes groups of source headers.
All 10,523 direct import names agreed with the per-file scan across
2,419 modules. FASTER.md records four alternating full scans.
The comparator also rejected a missing meta import on one and eight
domains and checked all 1,728 previous module pairs.

An initial collection run hit SIGBUS while starting a worker job for
DTreeMap.Internal.Balancing. Rebuilding it alone matched all 356
declarations. The subsequent four-process run matched all 20 modules
and 3,183 declarations. Both roots passed independent checks. The
driver now distinguishes process and output failures from differences
and rejects stale output. A separate nested-task stress test also
exposed failures in the original runner.

## 2026-12-15 · Recheck the two input formats against Rust

Six rotating rounds on eight workers with LeanOx 281ee2d, slean
425d51c3d and Gruszka 3e395ad. Median times on installed Lean
modules were 2.315 s for LeanOx and 3.340 s for slean. On the same
raw Init export they took 1.530 s and .700 s, with Gruszka at .580 s.
See FASTER.md for the counts, memory, instructions and commands.
The verified scheduler example still prints `10 26 19 => 55`.

## 2026-12-15 · Meet earlier abbreviation applications in lazy delta reduction

Reviewed the 30 slean changes up to 425d51c3d and rebuilt its release
checker. Gruszka remains at 3e395ad. Applied the idea from 7319dd97f
to our own bounded comparison history. A typed chain of 256 aliases
now takes eight steps in either direction, down from 264 against
7258ad5. Distinct arguments still fail on one and eight domains.
The original CFSG workload remains unmeasured here.

All 232 small export results and diagnostics agreed across the old
one-domain and new eight-domain builds. Release tests and the oracle
passed. Whole-library times stayed close. FASTER.md records them and
the paired ratios now printed by tools/ab.sh, inspired by ac7096c4b.

## 2026-12-15 · Compare parallel elaboration and tactics

The e97b399 evaluator built the next 15 modules in 115 s on eight
processes after revalidating the 1,713 earlier pairs. Both views
matched across 1,728 modules and 174,452 full declarations. All 25
generated library roots and four compiled examples passed uncached on
eight domains. Twelve subsequent stock clients agreed on both trees.
The new example matched 38 declarations and reaches 127,685 including
dependencies. All nine regular frontend fixtures matched too.
Rebuild with `make bootstrap-tactics JOBS=8`.

A 12 s sample at 2 ms intervals during `Lean.Elab.Tactic.Induction`
put 1,068 top-of-stack samples in `Ir_eval.run`, 692 in `expr`, 362
in `caml_modify` and 182 in `Ir_frame.gather`. Keep measuring whole
modules when changing dispatch.

## 2026-12-15 · Resolve IR once and build constructors directly

Moved instruction resolution and frame numbering into `Ir_code`.
The OxCaml evaluator passes a frame directly through the instruction
loop. Constructors read the frame into their final slots. FASTER.md
records the two intermediate experiments, the final alternating
one- and eight-domain results and allocations against f442bc5.
The eight-domain HashMap.Basic median fell from 4.915 to 4.568 s
after startup. All 94 declarations agreed after every run.

Lean permits 255 object fields and the mixed-block header can
describe 254. Wide blocks now keep their raw suffix behind a final
pointer. Tests cover both layouts under compaction, including
identity, and exact fuel at a clear. A generated 255-field Lean
structure with a trailing UInt64 produced 378 at input 41 with
stock Lean, the interpreter and `ir_aot --values`. The release
tests and oracle passed, including that structure on one and
eight domains.

## 2026-12-15 · Structures and deriving

At f442bc5, revalidated the sources and artifact copies for 1,696
pairs, then built all 17 additional modules in 116 s on eight processes.
Ordered public and full comparisons agreed on 1,713 modules and 173,553
full declarations. The new assignment example matched 91 declarations,
including the derived instances. All three examples matched 159 in total.
Eleven stock clients agreed against the two trees. The 17 generated roots
and three examples passed uncached on eight domains. The assignment
example reaches 119,866 declarations. `make bootstrap-deriving JOBS=8`
rebuilds this comparison from source.

## 2026-12-15 · Compile declarations and import a mutual recursion example

The e65f35f runner extended the staged Omega comparison after verifying
the prior 1,595 pairs against their source and artifact trees. All 101
new modules through `Lean.Elab.Declaration` matched in 436 s on eight
processes. Both views of all 1,696 modules agreed on 172,908 full
declarations. Fifteen library roots passed uncached on eight domains.
The Declaration root reaches 114,627 declarations.

`make bootstrap-declaration JOBS=8` rebuilds from source. The driver
now compiles examples before running clients that import them. Tested
that path on copies of the staged trees by rebuilding `Init.Prelude`
and running all ten clients and both examples. The examples agreed on
68 declarations and checked uncached. The leaf counter reaches 128,582
declarations and its theorem uses no axioms. FASTER.md compares the
two interpreter samples. Structure and Deriving add 17 modules next.

## 2026-12-15 · Compare declarations in every frontend fixture

The regular oracle and the bootstrap now share one comparison of
public and full declarations, including proofs. All 2,652 declarations
across seven fixtures agreed. The new `LeanDeclaration` example
uses mutual induction and recursion. Its 62 declarations matched with
installed dependencies. The uncached checker accepted 128,582
declarations including dependencies, and stock Lean used both outputs.

Release tests and oracle passed. A staged bootstrap smoke test rebuilt
`Init.Prelude`, ran the simp client and compared the six declarations of
`LeanOmega` against the Omega trees. FASTER.md records the interpreter
sample from compiling `Lean.Meta.WrapInstance`.

## 2026-12-15 · Time Gruszka on raw NDJSON alongside LeanOx and slean

Pulled slean 56015c282 and Gruszka 3e395ad and rebuilt both release
checkers with locked dependencies. All 20 slean kernel cases agreed.
`make bench-references` records revisions, rotates starts and checks
verdicts. Both input modes passed. `PACKED=1` adds a separate
measurement after packing a fresh Susz file.

At eight workers installed Lean took 2.540 s median in LeanOx and
3.430 s in slean. Init NDJSON took 1.615 s, .780 s and .635 s in
LeanOx, slean and Gruszka respectively. Gruszka took .530 s with
packing excluded. See FASTER.md for commands, counts and memory.

## 2026-12-15 · Reuse decoded blocks across export batches

Two sets of growable arrays alternate between workers and the coordinator.
The coordinator clears references after delivery. No new record type or
input restriction. See FASTER.md for allocation, minimum and median time,
memory, the rejected visitor and the parallel packing estimate.

Against d406c1f, six interleaved pairs saved about .15 s in Init load
on eight domains in either order. Std total fell from 3.243 to 2.935 s
median. The ordinary reader improved too. The 232 small export diagnostics
and exit codes matched. Init and Std snapshots matched byte for byte
across one and eight domains. Release tests and oracle passed, including
retained records across reused batches and oversized strings.

## 2026-12-15 · Run omega with both frontends and compare proofs

The d406c1f runner extended the staged comparison from 1,574 verified
pairs through `Lean.Elab.Tactic.Omega`. All 21 new modules matched in
336 s on eight processes. Both ordered views agreed on 1,595 pairs
and 166,555 full declarations. All fourteen generated library roots
passed uncached checks on eight domains.

Ten stock clients agreed. The new `--example` option also builds the
arithmetic client with each frontend, so we compare actual proofs of
chunk bounds, integer inequalities and a modular identity. The six
declarations matched. Its generated closure checked 118,105 declarations
with no errors. Exercised the driver on a copy of the staged trees by
rebuilding Init.Prelude and running both simp and omega clients.

Reproduce from scratch with `make bootstrap-omega JOBS=8`. The next
closure through `Lean.Elab.Declaration` adds 101 modules.

## 2026-12-15 · Check a running timer before judging reset

An eight-domain oracle run disagreed on one reset duration. Stock
Lean reproduced the failure with a 40 ms one-shot timer and a reset
after 45 ms. A finished timer correctly ignores reset. Moved the
probe to `Probe/Timers.lean` and measure whether reset completed
before the original deadline. Only missed windows get a fresh trial.

The ordinary case and a forced first miss passed. Removing reset failed
the duration check, and forcing all three misses raised a test error.
The release build, test and oracle suites passed, including all 320
IR calls on one and eight domains. No runtime code changed.

## 2026-12-15 · Compare built-in commands and simp

Rechecked sources and both artifact trees for the preceding 1,528
modules before extending the staged build. At 04a14bc all 46 new
modules matched in 202 seconds on eight processes. The ordered public
and full declaration comparisons agreed across all 1,574 pairs and
164,430 full declarations. All thirteen generated roots passed uncached
checks on eight domains, including 99,688 declarations for
`Lean.Elab.BuiltinCommand` and 102,149 for `Lean.Elab.Tactic.Simp`.

Reran the nine stock Lean clients from `make -n bootstrap-simp JOBS=8`
against both trees. The new client tests scoped names, simplifies a
goal and a hypothesis and reduces the exported function to 42. Use
`make bootstrap-simp JOBS=8` for a clean rebuild. The import closure
of `Lean.Elab.Tactic.Omega` adds 21 modules.

## 2026-12-15 · Link proved partition functions into OxCaml

`make verified-scheduler` builds a typed `Plan` module from
`proofs/Scheduler.lean`. The caller checks the positive grain condition
and sums three ranges in parallel. It prints `10 26 19 => 55`.
`compile --emit-module` derives both sides of a sealed OCaml signature
from Lean entry types. The proof covers the partition. Compiler, runtime,
parallel dispatch and client arithmetic remain trusted.

The release test and oracle suites passed, including 10,642 comparisons
of the production scheduler with the proved model. Both generated modules
compiled with Dune's development warning policy. Adding one to the stop
index in a scratch copy broke the proof in LeanOx and Lean. LeanOx left
the previous output intact.

Compared with 04a14bc, the standalone source for fib, sumDown and zipSum
changed only in two comments. In 16 interleaved pairs, minimum/median
generation time in ms was 0.4/0.5 on one domain for both versions and
1.3/1.6 then 1.3/1.5 on eight. Median peak RSS in MB was 36.6 then 36.6
and 69.5 then 69.2 respectively. No material change.

## 2026-12-15 · Compare generated Lean.Elab.Frontend and incremental edits

Verified the 1,515 preceding module pairs against the installed sources
and staged artifacts. The same a6483cf runner matched the next 13 in
84 s on eight processes. Both declaration views agreed across all
1,528 modules, covering 160,961 full declarations. Eight stock Lean
clients agreed. The new client carries a snapshot through a broken
edit and its correction, checking for stale declarations and messages.

All eleven generated roots passed uncached checks on eight domains.
The frontend root reaches 146,094 declarations. Reproduce from scratch
with `make bootstrap-frontend JOBS=8`. Lean.Elab.BuiltinCommand adds
18 modules, Lean.Elab.Tactic.Simp adds 42 and Lean.Elab.Declaration
adds 147 relative to this set.

## 2026-12-15 · Read canonical exports in place and verify direct links

Pulled slean d76565a21 to d82f94223 and rebuilt the locked release
checker. Gruszka remained at 3e395ad. All 20 slean kernel fixtures
agreed with Lean. Added oracle cases for free variable identity,
metavariable assignment and DIMACS numbering beyond 64 bits.

Follow slean-ndjson's in-place decoding. Inspecting allocation by
record class also revealed a closure per integer. Worker allocation
fell from 2,180 to 744 MB on Init. Gruszka addresses Susz expressions
by their ids. Export_ids verifies the offset on every insertion before
omitting a table entry. An alias can end this prefix at any point.
Tests cover crossing a page after that transition, malformed lines,
read boundaries, metadata and sparse ids. The Init and Std packed
snapshots were byte-identical and all 232 small verdicts and
diagnostics agreed. Release @runtest and @oracle passed. Arena passed
226 exports in each mode.

Six alternating pairs against a6483cf at eight domains reduced median
Init time from 1.982 to 1.742 s and Std from 3.698 to 3.248 s. Three
one-domain Init pairs went from 8.003 to 6.905 s. FASTER.md records
allocations, peak memory and the new Rust comparisons. Time the
coordinator and packer before considering another representation.

## 2026-12-15 · Generate and check Lean.Elab.Command

Verified the sources and generated artifacts of the prior 1,425
module pairs before extending both builds at a6483cf. The additional
90 modules matched in 533 s on eight processes. The comparison of
public and full declarations agreed on all 1,515 modules (159,420
full declarations). All seven stock Lean clients agreed. The new
one checks scope restoration and elaborates a definition used in
a later proof. All ten generated roots passed uncached checks on
eight domains. Lean.Elab.Command reached 98,870 declarations.

Use `make bootstrap-command JOBS=8` for a fresh build. The staged
run reused trees from earlier checkpoints. Command took 76.8 s
against 3.0 s for Lean. Lean.Elab.Frontend adds 13 modules and
Lean.Elab.Declaration adds 154 to the current set.

## 2026-12-15 · Accept piped NDJSON in the CLI

A smoke test found that Arg.parse rejected the documented lone dash
before the channel reader ran. Treat it as an input in argument order.
The usual check streams directly. For oracle replay the two readers
need the same input, so keep one temporary copy with Frontend.temp.
The new test covers both kernels and the oracle. File and pipe
diagnostics agreed in 18 comparisons over the nine local exports.
A pipe carrying Init checked 59,979 declarations. Temporary snapshots
were removed after success and rejection. Both checker modes passed
the 223 small and three core Arena exports.

## 2026-12-15 · Check generated declarations through Lean.Parser

Pulled slean 313a2b657 to d76565a21 (11 commits) and rebuilt the
release checker. Gruszka stayed at 3e395ad. All 20 selected kernel
fixtures matched. The array append regression from 1fc68eae1 showed
linear growth here. Added repeatedAppend to the IR comparison.
See FASTER.md for new eight-worker results and the image cache review.

The source comparison in 9b2714c56 and its name diagnostics in
de3031245 prompted a parallel comparison of our two generated module
trees. Reuse the decoder and structural equality for types, bodies,
proofs and rules. Preserve module order in diagnostics. The new
oracle caught changed public and private definitions, types, names
and declaration order. Release @runtest and @oracle passed.

Extended the verified 1,421-module trees with the same pinned runner
(4bb23d0). All four new modules matched in 37 s. Six clients agreed,
including parser reprinting and rejection. All nine generated roots
passed uncached checks with eight domains. Lean.Parser reaches 88,969
declarations. The new comparator matched all 153,657 full declarations
in 1,425 modules on one and eight domains, also checking public views.
This comparison excludes extension state, IR and expression metadata
erased by decoding.

Rebuild with `make bootstrap-parser JOBS=8`. A fresh smaller comparison
using the current runner and installed Init passed all 20 set modules,
3,183 declarations, the client and both generated roots. A three-second
sample of Std.Data.DTreeMap.Internal.Operations again found Ir_eval.body
and Ir_eval.expr hottest. The Lean.Elab.Command closure adds 90 modules.

## 2026-12-15 · Integer links for checking exports

Follow slean-ndjson's use of compact links. One reader checks the ids,
names, declarations and blocks. For checking, it keeps applications
and binders inline in pages of unboxed entries. Freeze only reachable
nodes in the same order as an in-memory environment. Each worker
materializes the syntax required by primitive and block checks on
demand. A trial using the binary checker directly changed 20 error
reports. The shared export checker preserves all 232 verdicts and
diagnostics across Arena and test/data. Both Arena modes passed 223
cases each. Release @runtest and @oracle passed.

Compare with 4bb23d0 on the M1 Max. The checker totals below include
packing, now timed in load. Figures are minimum/median in seconds,
with the median of peak RSS readings in decimal MB.

| Input | Jobs | Pairs | Before | After | MB before/after |
| --- | ---: | ---: | ---: | ---: | ---: |
| Init NDJSON | 8 | 5 | 2.941/2.964 | 1.877/1.896 | 1365/985 |
| Std NDJSON | 8 | 5 | 5.234/5.394 | 3.392/3.406 | 2171/1479 |
| Init NDJSON | 1 | 3 | 8.731/8.739 | 7.221/7.405 | 1070/699 |
| Lean .olean direct | 8 | 5 | 2.207/2.347 | 2.175/2.268 | 1235/1235 |
| Init .olean direct | 1 | 3 | 4.100/4.160 | 4.113/4.154 | 407/412 |

`tools/bench_export.exe JOBS FILE [SNAPSHOT]` uses the environment
path by default and the new reader with `LEANOX_GRAPH=1`. On one
domain, loading and freezing Init allocated 3,439 MB before, 2,867 MB
via the revised environment path and 2,657 MB via the graph. Snapshots
of all 6,137,092 nodes, latest lines and side tables were identical.

An initial shared writer slowed standalone environment packing to
435 ms median from 364 ms. Return an unboxed record and reuse the
environment's existing header. Four pairs gave 376 to 369 ms median
and the last six gave 359 to 367 ms with minima of 334 ms on both sides.
Packing allocated 30.54 and 30.55 MB respectively. Treat that small
difference as unresolved timing noise, with no speedup claimed there.

## 2026-12-15 · Build the rest of Lean.Data

Extended the two matched source trees from 1,209 to 1,421 modules.
Checked the dependency closure, each prior source and each side's four
artifacts against its own previous build before reuse. The runner at
4bb23d0 and Lean 4.36.0 agreed on all 212 new files in 1,029 s at
eight processes. Stock Lean agreed on all five clients, including
JSON-RPC, LSP positions and persistent name prefix lookup. Uncached
checks of all eight generated roots passed at eight domains. Lean.Data
reaches 99,059 declarations. The roots overlap.

Use `make bootstrap-lean-data JOBS=8` for a fresh comparison.
Lean.PrettyPrinter.Delaborator.Builtins took 91.4 s against 3.3 s.
A three-second sample found Ir_eval.body and Ir_eval.expr hottest,
with most workers asleep. Lean.Elab.DocString took 114.2 s against
4.4 s. Investigate worker utilization on long single modules.

## 2026-12-15 · Build Lean.Data.Json and Lean.Environment on generated Std

The first 42-module extension stopped after 28 successes. Json and
PrefixTreeNode disagreed with the kernel on the recursor for a tree
map. Its dependent value field became an application of a substituted
lambda. Share Ir_beta with Ir_mvars, expose the head for classifying
recursive fields and keep the field itself unchanged. The checker
still compares every rule. The new Branch fixture failed on 2215fdb
and passes with the fix, including a stock client proof by reduction.

Restarted the extension from the 1,167 matched modules, rechecking
source files and both artifact trees before reuse. All 42 matched in
238 s on eight processes. All four clients agreed under Lean. Seven
roots passed direct checks at eight domains. The JSON and environment
closures contained 54,598 and 56,075 declarations with overlap.
Use make bootstrap-environment JOBS=8 for a fresh build. The staged
total is 1,209. Next extend the comparison to Lean.Data.

Release @runtest and @oracle passed, as did all twenty slean
313a2b657 fixtures. The scheduled pull advanced slean by 16 commits.
Gruszka stayed at 3e395ad. See FASTER.md for the benchmark conditions.

## 2026-12-15 · Transfer arguments straight into interpreted frames

Ir_frame owns the parameter layout. A function's parameters start at
zero. A join starts at its lexical depth. Callers no longer construct a
list for each resolved call or look up parameter slots in a separate
array. Calls still own fresh frames. Jumps read every argument before
assignment. Added an oracle for permutation, currying and tail calls,
plus a direct test of overlapping slots and two arity errors.

Release @runtest and @oracle passed. Reran all twenty external fixtures
on slean 313a2b657. All matched. FASTER.md records the interleaved
runs, the repeat for the noisy binder result and the allocation counts.
The 100,000-update map probe saved 11.1 million minor words. Complete
HashMap.Basic median including startup went from 6.060 to 6.010 s.

The first 28 additional Lean modules matched. PrefixTree and Json.Basic
both expose a missed induction hypothesis for a function-valued
parameter in a nested container. The exact recursor check caught it.

## 2026-12-15 · Match the joint source closure through Std

Revalidated the 882 prior successes against Lean's installed sources
and the two build trees. The remaining 285 matched in 1,046 seconds
on eight processes with the 21fa522 runner. No retries in this stage.
The 1,167 total counts distinct modules across the stages. Timings
exclude dependency discovery and earlier stages.

Stock Lean agreed on all three clients. The new one tests a simp proof
on bit vectors, leap days and IPv4. The uncached checker passed Init,
Std.Data.HashSet, Std.Data.TreeSet, Std.Data and Std at eight domains.
The last root has 111,901 declarations, four axioms and 1,029
inductives or quotients. Use make bootstrap-std JOBS=8 for a fresh
build. The next source target is Lean.Data.

## 2026-12-15 · Restore timeout precedence and report constructor errors in scope

The previous checkpoint's focused recursion test passed, but the full
run found a regression in the earlier heartbeat test. Continuing the
same head reduction was consuming levels. Fixed that and added a chain
of 32 aliases at depth one, which catches the bug without Fibonacci.

Replayed rejected inductive signatures with a private family extension.
The direct probe matches Lean on the full local context, both mutual
names and the absence of every constructor. Reused the same telescope
opener for inductive construction, casesOn and error reporting.

Release @runtest and @oracle passed. All twenty slean fixtures agreed
at f4c93788d. Reran the only changed fixture after the 18:15 pull to
313a2b657, including the nested projection case. The rebuilt checker
accepted 204,450 declarations on installed Lean. Gruszka stayed at
3e395ad. See FASTER.md for the region rollback findings. Kernel
unfolding statistics and complete auxiliary environments remain open.

## 2026-12-15 · Honor both checked entry points' recursion limits

The 8,000-application test from slean f8e4e82e5 used to pass at both
limits. LeanOx now agrees with Lean on the rejection at 256 and
success at 100,000. Both checked entry points also match the focused
probe at depths zero, one, two and the USize wraparound. The counter
belongs to one substitution checker. A telescope uses one level and
unwinding restores that level. Exact cutoffs can still differ when
the two kernels take different paths.

Release @runtest and @oracle passed. FASTER.md records the paired
binder runs against 21fa522, including the small cost of a finite
limit. The direct checker over a frozen store is independent of this
change. The next slean discrepancy is exception_env.

## 2026-12-15 · Extend the joint source comparison through Std.Data

Recomputed the import closure from Lean's headers. Checked the 825
previous successes against the sources and both sets of generated
modules, then built the remaining 57 with the 21fa522 frontend. All
matched in 251 s at eight processes. This is the incremental time.
The original 825 used 4df2dbe. Each side imports its own output.

Both the set client and the data client matched under stock Lean.
The latter exercises extensional maps, slices and signed parsing.
The uncached checker accepted Init, both set roots and the 92,454
declarations reachable from Std.Data on eight domains. These counts
overlap. The Make target bootstrap-data builds from scratch with both
clients. The next source target is Std.

## 2026-12-15 · Match kernel numeral limits and refresh the Rust comparison

Kernel_nat owns Lean's byte accounting and refuses oversized powers
and shifts before allocating. Both evaluators use it. Generated code
and the IR runtime still use Natural. Its separate 8,000,000-bit
resource budget remains. The small-limit test exercises rounding
to limbs and verifies that runtime arithmetic is unaffected.

All eighteen selected slean f4c93788d cases matched, including seven
rejections. Release @runtest and @oracle passed. The stock client
and the uncached checks of the three previously generated roots
passed again. No new source rebuild was required for those checks.

Compared against the rebuilt slean-kcheck and Gruszka 3e395ad.
External and internal timers, command differences and open mismatches
are in FASTER.md. Five alternating pairs on eight domains against
4df2dbe took the median Init export check from 5.539 to 3.014 s
and peak RSS from 1805 to 1355 MB. Reading and packing still take
1.905 s. The next coverage target is the Std.Data closure.

## 2026-12-15 · Reject term indices before they wrap

The slean f4c93788d kernel and Meta projection fixtures agreed with
Lean. Testing the analogous export uncovered a false acceptance.
On the previous checker And.left accepted field 4294967296 in place
of zero. Store.bound_support and Store.projection_index now protect
both sources of packed terms. The export regression covers the sign
bit, the packed range and indices above 32 bits at one and eight
domains. The change and timings are in FASTER.md.

The d35ce77 release and oracle suites passed. The new large projection
fixture and the extension to the heartbeat fixture matched Lean on
the IR runner. The slean review also identified three outstanding
frontend differences and a separate limit on kernel numerals.

## 2026-12-15 · Check the combined Init and Std set build

The two builds with the 4df2dbe frontend agreed on all 825 modules
after one retry. The original run matched 821. Retried FinRange
with the same binary, verified the successful files and their sources
and ran the three remaining modules on both sides. The stock client
agreed. There is no uninterrupted timing or known cause for that wait.

The independent Init check was still running after six minutes.
LEANOX_TRACE isolated a comparison of two unshared copies of a
Nat.rec application. Use the same bounded congruence test for
recursors as for definitions. The small regression exhausted fuel
before this change and now covers equal, unused and different
branches. See FASTER.md for measurements.

With the normal fuel and no store cache the independent checker
accepted Init (66,150 declarations), Std.Data.HashSet (74,694) and
Std.Data.TreeSet (55,610) on eight domains. These totals overlap.
The next combined root, Std.Data, adds 57 modules.

## 2026-12-15 · Wake an IR caller on a worker exception

The negative_literal source fixture from slean 77ec0492d used to
leave the frontend sleeping on a promise after the worker failed.
The caller now reports the invalid word conversion and exits with
status 1. This deliberate rejection is separate from the sixteen
ordinary comparisons. All sixteen matched again. The release and
oracle suites passed. The IR oracle checks that one failure between
two valid calls leaves both results intact on one and eight callers.

Ir_task_call keeps the first host exception for each invocation.
Lean IO errors remain values. A worker ends the wait before signaling
so the collector does not mistake a wakeup for a dropped promise.
Any worker can take a fresh job, so the pool signals one sleeper.
A fiber still resumes on its own worker. Forty repeated suspension
tests passed. See FASTER.md for the prototypes and timing variation.

The combined source build remains on 4df2dbe. The archived runner
stalled on Init.Data.Array.FinRange. Its caller and all workers were
asleep. Retrying that module separately with both the new runner and
the original one matched Lean. The cause of this stall is unknown.
Use only successful comparisons when resuming the dependency graph.

## 2026-12-15 · Reject negative Nat fields on every module path

Changed the sign of the GMP numeral in a fresh Imported.olean.private.
The whole checker rejected it. Checking by name accepted huge and
exporting by name emitted a negative Nat. Compact.nat_field now serves
the store, named declarations and persistent extensions. The regression
first checks valid topScalar and huge values and then requires all three
commands to reject the malformed module. Both release suites passed.

Nine pairs of named checks on one and eight domains and seven direct
Lean pairs are in FASTER.md. A separate run of slean's unsafe source
fixture exposed a frontend wait after a worker exception. The waiting
caller was blocked on a different promise. Preserve the normal promise
semantics while propagating host exceptions to the originating call.

The cumulative comparison against 4df2dbe took Init from 5.62 to
3.05 s at eight domains. Repeated the external comparisons with
slean 77ec0492d and Gruszka 3e395ad. The export reader remains the
largest gap. See GOAL.md for the current figures and input formats.

## 2026-12-15 · Split export lines on worker domains

Record_stream owns the input and hands the same bounded batch of
record-aligned buffers to the pool for each read. It reuses the
buffers after the join. Results reach Reader in source order. The
file and string inputs share the scheduler. Tests cover records much
longer than a block, blank lines and the last record without a newline.

Against 2794220, eight-domain Init took 3.01 s median after 4.08 s.
Std took 5.32 s after 6.97 s. At one domain Init went from 9.03 to
8.70 s. Peak RSS fell in all three comparisons. See FASTER.md for
the two prototype comparisons and Std's small instruction increase.
The packed Init and Std stores were identical. Both release suites
passed. Next, share the sign check between both compacted Nat readers.
The malformed negative Nat found while following up on slean's
unsafe fixture was rejected only by the whole-module path.

## 2026-12-15 · Exchange wide integers and resolve anonymous constants

The slean 77ec0492d review supplied two more failing inputs. Compacted
GMP integers now share one calculation for the short header field.
The reader validates the full limb counts and rejects an overrun even
when the short size agrees. Stock Lean and LeanOx exchanged signed
integers through 2,097,153 bits. Runtime Name.anonymous is distinct
from an empty string component. The file key check is unchanged.

All sixteen selected slean fixtures matched Lean 4.36.0. The release
tests and oracle passed with the inlined budget code. The independent
checker accepted the generated wide module and both set roots. The
installed Lean control changed direction on repetition. See FASTER.md
for both series and the comparison with slean 77ec0492d and Gruszka
3e395ad. The eight-domain Init NDJSON wall time is still 4.01 s
against slean's .71 s. Measure splitting lines on worker domains next.

The full source build of Init and both set roots is still running on
4df2dbe in _build/bootstrap-sets. It includes pauses for measurement.

## 2026-12-15 · Track kernel declaration budgets by task

Updated slean through 77ec0492d and rebuilt slean-kcheck. Gruszka
remained at 3e395ad. Reproduced the new heartbeat fixture's missing
timeout and added it to make slean-kernel. Both checked environment
APIs now share one scope. Task suspension preserves its counter.
The allocation component is sampled at checker boundaries and the
units can differ from stock Lean. The standalone checker keeps its
own fuel. This does not implement general IO heartbeat accounting.

All eleven fixtures, release tests and the oracle passed before
final inlining. The repeated binder timing against 6f02c5d showed
level elapsed time on one and eight domains. See FASTER.md for the
one-domain instruction cost. Recheck the final build with the
anonymous-name and large-number fixes. Both discrepancies surfaced
in additional slean fixtures. The lazy and own-term checks agreed.

## 2026-12-15 · Share one binder decoder and grow id tables by pages

Reviewed slean's canonical binder grammar and counted 834,224 binder
records in the Arena Init export. Record decodes both shapes, Reader
preserves the metadata and checks names even when the kernel discards
them. The typed and JSON paths agree on binder flags, escaped strings
and the first bad reference. Dense tables grow one page at a time,
with a duplicate test at the dense/sparse boundary.

Three rotating reader comparisons supported both changes. With direct
packing included, Init went from 5.58 to 4.05 s median on eight
domains, 12.33 to 9.12 s on one, against 4df2dbe. See FASTER.md.
Both packed snapshots still matched. The release tests and oracle
suite passed. The full bootstrap uses the earlier frontend. Its run time includes measurement pauses.

## 2026-12-15 · Verify the full Std set roots on installed Init

The 47 previously verified modules formed a closed set of dependencies
with sources identical to the pinned toolchain. Built the other 110 on
4df2dbe and stock Lean with four processes. All messages matched.
The run overlapped the fresh bootstrap and paused for measurements,
so the elapsed time is unsuitable for a speed comparison.

The stock client produced identical output, including the slice
[3, 5, 7] and both iterator proof reports. With the cache off, the
90617fb checker accepted 74,694 declarations through HashSet and
55,610 through TreeSet at eight domains. The closures overlap.
Use make std-sets for a clean rerun on installed Init. The separate
825-module bootstrap is still in progress in _build/bootstrap-sets.
The saved runner and revision there identify the frontend. Wait for
the build log to finish before running the client and checking all
three roots.

## 2026-12-15 · Freeze reachable terms once

Applied slean's direct-placement idea from the NDJSON reader to
LeanOx's environment packer. Store_pack owns traversal and relocation.
The store owns the word layout and visibility rule shared by both
loaders. Store.of_env remains the public entry point.

The release tests and oracle passed. The final specialization removed
a partial application in the inner loop. The mixed-id arena test
and both complete export comparisons passed again. Init and Std had
byte-identical snapshots for 6,137,092 and 9,928,514 packed terms.
Use tools/bench_export.exe for packing allocations, tools/ab.sh for
the whole check. Five alternating pairs against 4df2dbe brought Init
NDJSON from 5.57 to 4.45 s median at eight domains. The installed
Lean closure was effectively level. See FASTER.md.

Two source builds are checking the full Std set roots with the
4df2dbe frontend. The separate build from Init.Prelude uses only
its own outputs for source dependencies. Verify the clients and
generated roots before claiming either result.

## 2026-12-15 · Preserve error order on pending cancellation

Reviewed slean 5143adf36 → f639ef078. Gruszka stayed at 3e395ad.
Rebuilt slean-kcheck and verified the Lean closure and Init export.
The expanded query fixture already passed, including metadata from
Nat.add. A separate comparison found that cancelled declarations
could still extend the environment and that missing Eq during quotient
initialization returned a generic error.

The two environment APIs now share the checked and unchecked call
adapters. A set token interrupts checking after structural validation.
The 13 new results bring the focused comparison to 112 matching lines
on one and eight domains. This handles pending requests at the start
of validation. Polling during inference and heartbeat accounting remain
open.

The release test and oracle suites and all ten slean kernel fixtures
passed on this build. Both Std lemma roots checked again at eight
domains with the cache off. The source build used the earlier runtime
and the installed Init as recorded below.

## 2026-12-15 · Parse exports while resolving the preceding batch

Adapted slean's chunked reader to the existing domain pool. A block
of 256 records shares one scheduling slot. The coordinator consumes
the previous batch in order while the workers decode the next. A
65,537-application test spans multiple batches and exercises both a
short tail and an earlier bad reference. Release tests and oracles
passed. `tools/ab.sh` now also accepts file paths and reports load time.

Five pairs of complete checks on Arena Init NDJSON at eight domains
gave 6.62 → 5.55 s median and 1833 → 1787 MB peak RSS. Both accepted
59,979 declarations. Isolated loading improved on both one and eight
domains. See FASTER.md for timings and the Rust input formats.

## 2026-12-15 · Exercise slean's kernel cases and the Std set lemmas

`make slean-kernel` ran the pinned Lean and LeanOx frontends on ten
unmodified slean 5143adf36 sources. Six accepted and four rejected
files had matching messages. Rejections must include a kernel error.
This is an optional source comparison and needs no Rust build.

`make std-lemmas JOBS=4` built 47 modules on the installed Init with
037b2c8. All messages matched in 1,052 s. Stock Lean proved the set
client against both builds. The independent checker rechecked both
generated roots with 1a722fa and caches off. The overlapping closures
reported 39,809 and 48,358 declarations with zero errors. Next are
the complete HashSet and TreeSet roots, then the local Init build.

## 2026-12-15 · Check unsafe inductives and report errors under binders

slean 3a4fbcec8 prompted a comparison of kernel exceptions. Rejections
now reconstruct local declarations on the failing path. Ir_kernel_error
owns the Lean representation. The shared decoder skips elaborator
metadata for kernel lookups. Unbound query variables can reduce as
neutrals, while inference still requires their types. Unsafe inductives
retain the field, result and recursor checks on both addition APIs.
Explicit unchecked replacement of an existing name remains stricter
than Lean. Heartbeats, cancellation and some inductive diagnostics
remain open.

The release test and oracle suites passed. All 99 lines of the focused
declaration, query and inductive probe matched Lean 4.36.0 at one and
eight domains. See FASTER.md for the Rust review through slean 5143adf36
and Gruszka 3e395ad and the measurements on valid declarations.

## 2026-12-15 · Keep decoded constants and their names on the checking domain

Ir_kernel_env now owns both caches and the term arena in one domain
local key. This drops two global mutexes and the 65,536-domain lifetime
limit. An atomic read serves the initialized primitive reference.
Probe.KernelBench exercises independent environments with identical
names. Its focused checks passed on one and eight domains.

Against eaef0b7, seven pairs on eight domains gave .455 → .273 s
median for dependent definitions and .227 → .196 s for independent
ones. The first set cost about 4 MB more peak memory. FASTER.md
records the setup, one-domain control and frontend measurements.
The 47-module source build is running with this binary.

## 2026-12-15 · Check unsafe and partial definitions in the runtime

slean fd5508989 prompted an audit of environment extensions. At
1c1f749, 11 invalid entries in a sequence of 52 declarations succeeded.
They included bad bodies, a self-referential standalone partial
definition and inconsistent mutual blocks. The bridge now checks every
signature before a recursive body becomes visible and only returns a
successful extension. It also returns structured exceptions for the
declaration and preserves the original Name and Expr values.

The focused probe matched Lean 4.36.0 on all 52 declarations plus a
successful lookup and a failed lookup in the original environment.
FASTER.md records the interleaved overhead checks. The initial release
suites passed, with a second run planned for the expanded probe and
domain-local caches. Unsafe inductives and term-level diagnostics are
separate work.

## 2026-12-15 · Rebuild both basic Std set libraries with the IR front end

test/frontend_oracle.py shares the pinned compiler setup, message
comparison and stock Lean client checks between the fixtures and the
library builder. Lean's own dependency parser and TopologicalSorter
schedule the source build. The graph for Init still has 668 modules.
The default build from Init.Prelude took 24.8 s for LeanOx and 1.4 s
for Lean in a separate smoke test. Both products passed the client.

`make std-collections JOBS=4` from a fresh output directory passed
20 of 20 Std modules on installed Init in 308 s while other tests ran.
Lean used both products for duplicate insertion, erasure, enumeration
and membership. The checker verified 32,652 declarations under HashSet
and 25,960 under TreeSet with zero errors. Those counts overlap.
The release suites passed. Full Std and the joint source rebuild on
LeanOx's Init remain open.

## 2026-12-15 · Inspect the values made by a slow proof

Reviewed slean a134b94ae..b7da773b9, including the new value census
28c4a3c6d. Gruszka remains at 3e395ad. The standalone nbe_profile
replays named proofs and definitions with private worker sessions.
The normal checker has no new instrumentation. See FASTER.md for
usage and the differing profiles of two bit-blasting proofs.

The release oracle compares the tool's two smallest sample censuses
with the ordinary evaluator counters and compares serial and parallel
reports. The release suites passed. Six declarations from Lean also
replayed with one and eight workers. Larger proofs can have slightly
different counts under the different memo tables. Unknown names and
inductive types produced diagnostics.

## 2026-12-15 · Keep signed Int values intact across runtime boundaries

Reproduced Z.Overflow taking ptrAddrUnsafe of a negative Int and
using the result as a USize. Ir_value.Integer now implements Lean's
small signed representation. Heap integers stay distinct from the
same magnitude stored as a scalar Nat. The runtime and kernel bridge
use the same conversions. Compact_write writes the sign and magnitude
of a GMP integer and Ir_region preserves the heap form on disk.

Probe.Primitive tests identities, tag bits and arithmetic around the
boundaries. Probe.Region tests independent reads and writes in each
direction between stock Lean and LeanOx. Release @runtest and @oracle
passed. An initial integer implementation cost 10% more instructions
on a signed loop. Native conversions restored the count. Against
b023f14, five pairs on eight domains gave 7.88 → 6.85 s median elapsed
for Std.Data.HashMap.Basic and nine warm Init pairs gave .627 → .626 s.
FASTER.md records details.

## 2026-12-15 · Direct IR calls share one primitive implementation

slean d24e2f070 and its signed arithmetic rollback 9a09861b6 prompted
a review of dispatch. Ir_primitive describes operations by arity.
Fully applied calls to known externs can now take their operands
straight from the frame. Indirect calls use the same functions.
The release suites passed and the expanded IR oracle passed again
with Probe.Primitive on one and eight domains. The census still finds
812 native externs, 66 exports and five open externs reachable.

Against b023f14, median elapsed time for Std.Data.HashMap.Basic fell
from 7.65 to 6.43 s in three alternating pairs with eight domains.
FASTER.md records both changes and the separate dispatch measurements.
A further unsafe test found that taking a negative Int's address and
using it as a USize raises Z.Overflow. Fix the signed value boundary
and exercise compacted integers next.

## 2026-12-15 · Native machine arithmetic for interpreted IR

Ir_word implements the signed and unsigned families at every width
over Int64. Ir_value owns unsigned word conversions, shared by scalar
fields, expression metadata and hashes. The old double conversion
dropped significant bits above 2^53. Probe.Words reproduces the error
against b023f14 and now agrees with Lean including at Float32 midpoints.

The release IR runner passed test/ir_eval.py on one and eight domains
with the new word oracle and both loops from Probe.WordBench. Five
alternating pairs on eight domains gave median evaluation .470 → .341 s
for scramble and .515 → .388 s for mapBench. FASTER.md records scope
and counts. Lean's front end already compiled Std.Data.HashMap.Basic
and Std.Data.HashSet.Basic against that output in the baseline run.
Next measure the call boundary and exercise the full dependency chains
from the installed Init library.

## 2026-12-15 · Read existing stores before reserving cache output

slean 36773e605 avoids filling a cache that cannot be written. LeanOx
now tries the actual temporary output on a miss. A failed open selects
the ordinary on-demand reader and retains the diagnostic. Cache_io
owns creation, cleanup and publication. A decode exception propagates,
a failed write leaves the loaded store usable, and a failed rename
cannot close another domain's reused descriptor. The comparison tool
still gets both stores. An intermediate change broke that interface
and the clean build caught it.

Release `@runtest @oracle` passed from an empty build directory, including
the final solver changes, read-only hits and misses, blocked publication,
malformed input and temporary file cleanup. The comparison tool matched
45,588 proofs and 5,101,021 arena terms. A freshly archived macOS preview
also passed its smoke tests. No preview was published.

Seven final alternating pairs with eight workers on the full Lean root
and an empty read-only cache gave median 2.4762 → 2.4498 seconds and
1289 → 1211 MB peak RSS. The kernel portion takes longer when decoding
proofs on demand. Init elapsed time varied in both directions. See
FASTER.md for the measurements, the Rust review through a134b94ae and
the measured bound on slean's experimental rollback. No rollback or
instrumentation was added to the checker.

## 2026-12-15 · Bind incremental CaDiCaL for Lean's IR front end

Reviewed slean-cadical 4bdc95963, 70f3d17c2 and c14a95130. The pinned
4.36 runtime needs 47 calls, including the private signature. The
solver owns a finalized handle. It can be interrupted from another
domain through a native atomic flag. No OCaml callback runs there.
The archive is the one shipped with Lean, with the matching MIT header
from CaDiCaL rel-2.1.2. The standalone checker also built with
`LEANOX_CADICAL=off`. The enabled macOS executable grew by 1.0 MB.
The source preview now includes the foreign stubs and the license.

Of 1,029 externs, 812 are native or covered by a family, 66 exported
by Lean, 151 open. `tools/ir_reach` found five open out of 195,233
functions reached, down from 15. The oracle compares the solver's
signed model and incremental states, interrupts a pigeonhole search,
reuses the solver, and checks five invalid calls in LeanOx alone.
Lean imported the module written by the IR front end and used its
`bv_decide +uf` theorem. The tactic requires the toolchain's command
line solver on PATH. The release tests and oracles passed before a
follow-up adjustment to status and output options. Recheck with the
cache changes.

M1 Max, seven alternating pairs, eight workers, 47cf148 vs this build.
Warm Init minimum / median seconds .6104 / .6491 vs .6172 / .6267,
median retired instructions 33.76 / 33.79 G, peak RSS 397 / 401 MB.
The same 114 calls on the old Probe (kernel queries and additions,
expressions, metavariables, hashes and words) produced identical bytes.
Elapsed .70 / .74 vs .69 / .73 s, median peak RSS 781 MB on both.
No claim of a speedup. The next pull moved slean to a134b94ae and kept
Gruszka at 3e395ad.

## 2026-12-15 · Invalidate queued timer callbacks

An IR comparison differed once on a canceled one-shot promise. That
observation alone could mean the timer had expired already. Reviewing
the loop exposed a distinct reproducible race. Once the loop took an
alarm out of its queue, disarming it could no longer prevent its
callback from acting on the replacement promise or rearming a stopped
repeating timer. A callback now verifies its alarm key under the timer
lock before touching current state.

The deterministic test removes the callback from the queue and then
resets, cancels and restarts, or stops the timer before invoking it.
It failed on the old code and passed ten consecutive runs with the
fix. The comparison against Lean leaves a wider cancellation window
and prints a unified diff on failure.

Release `@runtest` and `@oracle` passed on the combined build. Both
Arena paths passed all 273 pinned exports again with three workers
per run. All verdicts matched, including the 30 marked either. The
two Arena runs overlapped the tests and are for correctness only.
FASTER.md also records the second Rust sync and comparison.

## 2026-12-15 · Preserve expression metadata in kernel query answers

A second pull moved slean from 1066636f3 to fe9fbfbba while Gruszka
stayed at 3e395ad. Rebuilt slean-kcheck and checked Init, Std and Lean
at eight workers. Its f96b766dd and dd9b67df7 landed the same query
family and identified lost metadata. Four new comparisons failed
before the fix. Ir_query_syntax now preserves each occurrence's maps,
including annotations on variables through binder substitution.
Inference preserves annotations on types. Weak-head reduction consumes
the outer one. The oracle matched all 21 observations per input.

One full IR test differed on the non-query cancellation timer. A
repeat with a byte diff was clean on one and eight domains. The next
checkpoint addresses a timer callback race uncovered in the review.
The timer discrepancy was consistent with cancellation after expiry
and does not establish that the race caused it. See FASTER.md for the
updated performance checks. No arbitrary-metadata completeness claim.

## 2026-12-15 · Check recursive shape before local reductions

Gruszka's kernel/induct.rs keeps syntax during nested occurrence
discovery. In LeanOx a constructor DAG containing beta redexes, lets
or projections selects the existing Recursor validator through
Store_bridge. The decision precedes validation. Ordinary blocks use
Store_recursor, separated from Nbe. All paths still check positivity,
visibility, signatures and rule types. See FASTER.md for the measured
cost of using syntax unconditionally, for every lambda, and selectively.

Stock Lean's generated RecursiveSyntax module gave two metadata errors
before the change and zero afterwards. Release `@runtest` and `@oracle`
passed. On Arena b26c629, four workers, small, core, perf and Cedar,
each path passed all 273 tests and every individual verdict matched.
Both now accept nested-redex-aux and vanishing-occurrence. Additional
tests at one and eight workers rejected an altered recursion flag in
the validator and a missing nested family in the export reader.

## 2026-12-15 · Pair open inference results and refresh the Rust comparison

Gruszka c6d3c56 reuses a checked type when the environments agree
on all variables read. LeanOx kept the previous environment and type
in two 8,192-entry tables. Memo_cache.Pair now returns them from the
same row as an unboxed pair. This saves 128 KiB per worker and removes
a cross-table invariant. The ordinary and paired caches have distinct
abstract slot types. The forced-collision test and block_test passed.

FASTER.md records fresh release builds of both Rust projects, the
different declaration counts and input formats, two discarded
application-prefix trials and the cache measurements. With the sealed
interface and reversed order, seven further eight-worker pairs against
15a939f gave .618 → .601 s on Init and 1.440 → 1.398 s on Lean.
Time savings were modest, with smaller cache storage guaranteed by
construction. RSS for the whole process varied by several MB.

## 2026-12-15 · Read-only kernel queries for Lean's front end

Implemented `Lean.Kernel.check`, `whnf` and `isDefEq`. The checker
retains no IR evaluator for proofs. Query-only tables preserve binder
syntax across substitution, level specialization and lambda inference.
The local context is resolved by FVarId. As in Lean 4.36, kernel
reduction unfolds local let values even for nondependent lets. The
environment bridge now lives in Ir_kernel_env. Closed declarations
cannot use the query's free variables.

Release `@runtest` and `@oracle` passed. The IR probe compares 15
observations with Lean for six arguments on one and eight domains.
The Queries fixture calls Meta.checkWithKernel, normalizes an open
application, checks conversion, and imports the resulting module into
stock Lean. Across 2,588 IR companions, 765 externs have an OxCaml
implementation or family, 66 use a Lean export and 198 remain open.
The front end reaches 15, down from 16. Heartbeats, precise exception
variants and arbitrary expression metadata remain open.

Compared to 79985fc with tools/ab.sh at eight workers, seven pairs
gave minimum / median totals of 1.436 / 1.442 → 1.433 / 1.452 s on
Lean and .600 / .619 → .619 / .643 s on Init. The Init difference
shrank to .602 / .617 → .601 / .619 s over 13 more pairs in reverse
order. Median instructions were 33.709 → 33.713 G and RSS 399.9 →
399.8 MB in the repeat. These exercise the bulk checker. The new
query path has no earlier implementation to time.

## 2026-12-15 · Keep proof-only terms lazy on direct loads

The combined changes through 17e46aa used 79 MB more median peak RSS on
Lean with caching disabled than the starting build 538ab34. The walk
now prepares independent proof blocks only when writing a store. File
readers share through the existing session memo. Both layouts use the
same decoder. In fresh direct runs peak RSS on Lean was 1209 → 1214 MB,
and the median total was 2.440 → 2.413 s. See FASTER.md for final
warm, cold and uncached measurements against 538ab34.

Release @runtest and @oracle passed, including the 34 stock modules.
Cold and warm checks of Init, Std and Lean passed with eight workers.
cache_compare matched Init and Lean in sessions of 64. The five slean
audit inputs were rejected on all three paths at 1, 4 and 8 workers.

Arena b26c629, small, core, perf and Cedar, four workers, default fuel,
273 exports and zero failures on each of the default and flat-store
paths. These runs overlapped other tests, so use them for verdicts only.
The paths differ only on nested-redex-aux and vanishing-occurrence.
Both allow either outcome. The default checker accepts them and the
flat store rejects their inductive metadata, also true at 538ab34.

## 2026-12-15 · Verso sees the documented signature

The release oracle exposed a pre-existing failure on the stock
Init.Data.Iterators.Consumers.Total source. The original binary could
not resolve it.ensureTermination inside the method's own docstring.
Verso.context opens the checked signature using the declaration's
labels and dependent domains. It keeps section locals and the binder
metadata for functions and instances. The implementation alone cannot
introduce a name in an explicitly typed signature.

test/verso.py compares dot notation, self-reference, dependent binders
and a body-only name with Lean 4.36.0. The native checks ran at one
and four domains. All 34 default stock modules passed, including both
iterator consumers. Lean replayed 12 declarations from each.

## 2026-12-15 · Schedule only the largest jobs, release finished workers

Kernel_schedule keeps a min-queue of the 512 largest bodies. One
inverse permutation marks selected jobs and restores result order.
Parallel.init_near_indexed assigns a worker index for the batch, so
evaluators and bridges can live in local arrays. No global worker list,
mutex or lingering domain-local reference is needed. Each check returns
the final session's proof chunks. The CLI still reports statistics and
slowest declarations. The library now accepts an optional counts array
from Kernel.counts and passes that array to Kernel.report_counts.

schedule_test compares the order with a stable sort including ties and
large weights, exercises concurrent dispatch, and checks chunk return
and store collection while counts remain live. Against 220453f, median
warm eight-worker total time dropped 3.3% on Init, 5.6% on Std and
9.2% on Lean. See FASTER.md for the repeated measurements and the Rust
ideas tested and deferred. tools/ab.sh now isolates the two caches.

## 2026-12-15 · Visibility within declaration blocks

Replayed slean's five audit cases from 2f720ea98 at 1, 4 and 8 domains
through the default, flat-store and substitution paths. The flat store
had accepted the second case and our own ctor-type-names-own-ctor.
Block_visibility now shares the substitution checker's rule with NbE.
Store_walk visits only subtrees reaching this block. All five inputs
are rejected. The two unsafe NDJSON cases stop at the reader, so they
do not exercise the kernel.

Adapted slean 19200fe30 to Olean_order. Lean 4.36's PartialBlock.lean
copies Nat.rec's family names into a partial definition. Before this
change the loader rejected it at Nat. Now its entire 113,290-declaration
closure passes. block_test covers a warm inference cache, valid and
invalid constructor dependencies, and false mutual groups. Init, Std
and Lean passed cold and warm at eight domains. The 12:15 scheduled
pull advanced slean to 1066636f3.

## 2026-12-15 · A shared decoder and batched proof relocation

The six loader modules divide by responsibility. Start at Olean_store
for assembly and Olean_expr.Make for the object layout. Olean_walk
records the first proof to reach a term in the segment memo. Proof_block
uses the arena's chunk order to write and reserve term ids. Format 2
and the kernel's term layout are unchanged.

Release tests passed. cache_compare agreed on every term and table for
Init with sessions of 1, 64 and all proofs, and Lean with 64. The oracle
suite now checks Init automatically. FASTER.md records the A/B results.
The refactor reduced peak memory with caching off. Timings varied by
workload. Next fix the flat store's too-permissive visibility within
inductive blocks, exposed by slean's second audit case.

## 2026-12-15 · Reference checkouts and review standard

The development Mac's user LaunchAgent `local.leanox.pull-references`
runs an installed copy of `tools/pull-references.sh` every six hours at
00:15, 06:15, 12:15 and 18:15 local time. The script is under
`~/Library/Application Support/LeanOx/` and its log is
`~/Library/Logs/local.leanox.pull-references.log`. The first live run
exited zero. Local tests exercised fast-forward, dirty, topic and
diverged checkouts and independent progress after a failure.

The pulls advanced slean cde3f9a7f → f0ae2226f and Gruszka 5f61b5d →
3e395ad. They change sources only. Rebuild before taking new comparison
numbers. Look at slean's sparse frames and worker memory budgets and
Gruszka's per-core L2 sizing. AGENTS.md records the human review and
performance requirements.

## 2026-12-15 · Shared proof terms in the frozen store

Integrated compact-blocks (90e2554, e36902e) with format 2. The reader
also rejects negative proof sources, which would bypass relocation.
Kept the stored metadata. The smaller recompute experiment repeats the
decoder's rules and costs extra instructions. It remains on its branch.

Release runtest passed on e36902e. cache_compare matched direct decoding
of Init's 45,588 proofs in sessions of 1, 64 and all, and Lean's 89,752
in sessions of 64. The merged reader passed test/olean.sh and checked
Init, Std and Lean cold and warm with eight workers and zero errors.
Seven warm
interleaved runs per build at eight workers, min/median seconds against
538ab34, gave Init 0.633/0.678 → 0.582/0.658 and Lean 1.548/1.570 →
1.493/1.527. Separate scratch caches are essential since the writer's
identity includes its executable. Cache sizes fell to 185 and 431 MB.
With caching disabled, Lean median peak RSS rose from 1,236 to 1,417 MB.
See FASTER.md for the design and the first comparison.

Next for Beta is the kernel query bridge, especially Kernel.check on
expressions with free variables and binder metadata. For kernel speed,
the remaining gap to Gruszka needs a cache-miss profile by instruction.

## 2026-12-15: proof blocks own only their proof (branch compact-blocks)

State: branch compact-blocks off checkpoint/simp-index (67dfe8e), not
merged; a second branch compact-blocks-recompute holds one more commit,
the recompute variant, for the open decision. dune runtest passes; Init
(66150) and Lean (212552) check with 0 errors cold and warm, both
branches; cache_compare identical on Init (sessions 1, 64, all) and Lean.

- Measured: Init's blocks held 7.84 M terms for 5.78 M objects; 0.68 M
  objects are reached by two or more proofs of their module. They now go
  in the store, as Gruszka's MAIN holds every term not reached by one
  theorem alone: the load's walk decodes an object into the module's
  segment when a second proof meets it. Store terms Init 1.60 -> 2.28 M,
  Lean 7.20 -> 8.37 M. A proof then decodes to the same terms whatever
  its session did before, so relocation is one pass with no memo pages
  and the arena is still exactly the file decoder's.
- Cache format 2: block terms 6 words (object word gone). Init cache
  267 -> 185 MB, Lean 570 -> 431 MB. Warm, min/median of 5 against
  67dfe8e: Init -j 1 4.03/4.16 -> 3.89/3.95 s, -j 8 0.67/0.68 ->
  0.62/0.63; Lean -j 1 9.07/9.49 -> 8.72/9.10, -j 8 1.59/1.69 ->
  1.51/1.62. Cold -j 8 Init 1.45 -> 1.29 s, Lean 3.46 -> 3.32 s
  (medians). Peak RSS within 15 MB warm; with LEANOX_CACHE=off the load
  is 0.03-0.06 s longer and RSS +30 MB Init, +155 MB Lean.
- Open decision (the user's): recompute variant (format 3, branch
  compact-blocks-recompute): kind and operands only, the rest made again
  at relocation. Init cache 124 MB, Lean 330 MB; warm time between base
  and stored (Init -j 1 3.93/4.01 s, +0.6 G instructions over stored;
  a 7-run repeat put it 2-4% behind stored on Init -j 1).
  Table in FASTER.md, last section.
- tools/cache_compare now writes into a directory of its own (it failed
  on its temp file's name since `evict`).

## 2026-12-15 (night): caching eval_at measured, not kept; environments done

An agent measured caching eval_at (branch chain-memo, WIP e25fd76): 15-20%
of evaluations repeat, but each is cheap; the best variant (codomains in
check_chain) cut Lean instructions 2.5% with cycles within noise and Init
+2%, -j 8 slower: not kept. Init's remaining 2.03 M environments are
closures' frames (44%, their identity) and binders opening a free
variable (44%, infer's cache key): FASTER.md recommends no more
environment work; the remaining gap to Gruszka is elsewhere. Next:
re-profile the kernel by category against Gruszka with today's build
(FASTER.md's table predates casesOn/matcher shortcuts, runs and eval_at).

## 2026-12-15: beta without environments (branch fewer-envs)

State: branch fewer-envs off checkpoint/simp-index (7237f14), not
merged; dune runtest passes; Init (66150) and Lean (212552) check with
0 errors (LEANOX_CACHE=off).

- Counted where Init's 8.26 M environments came from (table in
  FASTER.md, last section): checking application spines 2.85 M new,
  beta 2.6 M, the matcher's argument environment 0.9 M, binders 1.1 M,
  trims 0.8 M. Only 18% of beta's arguments are unread, and Gruszka's
  ARG_SKIP alone (`bind`/`bind1`: placeholder for an unread variable,
  empty environment below a body that reads nothing of it) gave 3.4%
  fewer environments and no speed. Kept as `bind1` on the binder side.
- Built `eval_at`: a term in an environment extended by stack slots,
  evaluated without making it (variables read from the slots, closed
  terms in the empty environment, spines the same way, closures' frames
  straight from the slots via `frame_of`, shared with `trim`). Every
  beta (`apply_from`; `apply` is `apply_from` on one slot), the
  matcher's arguments and `check_chain` use it; `extend` is gone.
  Environments Init 8.26 -> 2.03 M, Lean 16.2 -> 5.6 M.
- Init cycles min -8% / median -12%, instructions -1.1%; Lean cycles
  -4.5% / -4.8% but instructions +5.8% (`check_chain` domains are
  evaluated again: `eval_at` results are not cached); check -j 8 Init
  1.15 -> 0.99 s, Lean 2.93 -> 2.66 s; Lean -j 8 RSS 1.33 -> 1.21 GB.
  Binding lazily at the first compound domain cut Lean instructions but
  was slower: environments cost more than the instructions.
- Next: cache `eval_at` results by term and the slot values read (no
  environment), and count the 2.03 M environments left.

## 2026-12-15: environments as runs (branch list-envs)

State: branch list-envs off checkpoint/simp-index (c024b1e), not merged;
dune runtest passes; Init (66150) and Lean (212552) check with 0 errors
(LEANOX_CACHE=off).

- Asked: environments as hash-consed cons lists (FASTER.md said Gruszka
  uses them). Built three list shapes as replacements; all lost on Init,
  one domain: plain cons cells +4% cycles (209 M walk steps for 33 M
  lookups), placeholders without cells +8%, skew-binary jump pointers
  +7%. Details in FASTER.md.
- Gruszka 0.3.5's environments are in fact runs in one slot pool, read
  in one index, appended in place when the parent ends at the top of the
  pool. Kept that: `lib/nbe.ml` environments are one kind of run (no run
  limit, no frame/run branch in `lookup`, no `collapsed` table). Init
  cycles min -0.8% / median -2.1%, Lean -2.5% / -2.8%, instructions
  -1.3% / -1.4%; check -j 8 Init 1.10 -> 1.07 s, Lean 2.80 -> 2.64 s.
- Next for environments: fewer of them (skip pushing an argument the
  body never reads; first-order recursor rules without an environment),
  not another layout.

## 2026-12-15 (evening): store cache merged

store-cache (76446bc, ad36e51) merged; test/dune sets LEANOX_CACHE=off
for the suite (it was writing Wide-*.store files into the user's cache
directory, one per temporary directory). All tests pass; Init and Lean
0 errors cold and warm. Warm check -j 8: Init load 0.046 s (was 0.24),
Lean 0.14 s (was 0.85), peak RSS Lean 808 MB (was 1.29 GB). Cold run:
Lean load ~5 s (decode every proof into blocks, write 570 MB).
Eviction: writing a cache removes the other caches of the same root
name (Store_cache.evict), so the directory grows with the roots checked.
Open:  blocks are 7 words a term and repeat
subterms shared between a module's proofs: recomputing mask, spine
length and latest at relocation (4 words) or sharing a module's common
terms would halve the file and the cold cost (the agent left this as a
decision: it trades the "relocation computes nothing" design).

## 2026-12-15 (late night): the store cache (branch store-cache)

State: branch store-cache off checkpoint/simp-index (1f651d9), not
merged; make test (dune runtest), IR oracle and front end pass; Init
(66150) and Lean (212552) check with 0 errors cold, warm and with
LEANOX_CACHE=off.

- `lib/store_cache.ml`: `check FILE.olean` gets its store from a cache
  file per root and search path ($LEANOX_CACHE, else the user cache dir;
  `off` disables). Terms and `latest` map (MAP_FIXED, private) into their
  reservations; tables by Marshal (+cases/matchers); each proof a block a
  worker relocates, sharing within a session by object word exactly as
  decoding does. `tools/cache_compare.exe FILE.olean [session]` checks
  every proof relocates to the same ids, words, latest and arena tables
  as decoding (Init: 45,588 proofs, sessions 1, 64, all: the same).
- Validity: writer identity (format + executable stat), every part's
  dev/ino/size/mtime/ctime, every import re-resolved, hashed header and
  body, bounds; any failure rebuilds (`test/olean.sh` covers missing,
  changed source, corrupt, truncated, off). Temp file + rename. Trust
  model in ARCHITECTURE.md.
- Numbers (FASTER.md, last section): warm load 0.05 s Init / 0.14 s
  Lean; Lean -j 8 2.39 -> 1.66 s total; kernel -j 1 -10%; peak RSS Lean
  -j 1 981 -> 421 MB. Cold run ~3 s extra on Lean (decode all proofs +
  macOS flushing 570 MB in `close`).
- Deviations: blocks are read with `pread` into a per-domain buffer, not
  mapped, so they never count in RSS and need no reader counts or page
  dropping (that machinery stays only on the files' path). Include dirs
  are not stat'ed: every import is re-resolved instead, which also sees a
  new file shadowing a module in a nested directory. A bug found on the
  way: the pread/pwrite stubs must root their bigarray across the
  released runtime lock (another domain's GC freed a buffer mid-pwrite).
- Next: smaller blocks (the cold run and disk), e.g. share a module's
  common proof terms in one block, or recompute mask/latest.

## 2026-12-15 (night): line rule complete; cheap walk (branch cheap-walk)

State: branch cheap-walk off checkpoint/simp-index (f765de0), two
commits, not merged; make test, IR oracle, front end pass; Init (66150)
and Lean (212552) check with 0 errors.

- Commit 1: .olean stores keep `latest` (by term id, store and arena: a
  parallel pass per module after "order"; `Proof.add` for proof terms;
  string literals count String, Char.ofNat, String.ofList). `Nbe.closed`
  now holds every declaration's terms to earlier lines whatever the
  inference caches answer; eval and delta need no test (lines strictly
  fall along any chain of unfoldings). Cost: ~+0.8% instructions,
  +15-50 MB peak.
- Commit 2: the load's walk keeps, per object, the set of the module's
  own constants below it, walking each proof object once per module; a
  theorem's deps are its type's plus its proof's own-module constants.
  Found on the way: realized theorems declared in two modules
  (e.g. `...split._unary.induct_unfolding` in Split.Pred and Split.Char);
  the loader kept the later, whose proof mentions constants of the
  earlier module ordered after it: now the first is kept when the two
  subsume each other.
- Result: smaller than hoped. Only 26% of walked objects were re-walks
  (7.83 M -> 5.79 M on Init), walk 0.49 -> 0.40 s on one domain; load
  -5% at -j 8, kernel unchanged, peak RSS about as before the line rule.
  Numbers in FASTER.md's last section.
- Next: per-object cost of decoding (`where`, checks), which the walk and
  the workers share.

## 2026-12-15 (later): the line rule rests on complete load deps (finding)

An agent checking the argument for a cheaper proof walk found that the
kernel does not check the line of every constant a declaration reaches:
`infer` answers from `w.infers`/`seen_in`, kept for the session across
declarations and keyed without `w.limit`, and the guard meant for that
(`closed`, testing `store.latest`) is inert for .olean stores
(`latest = Ints.make 0 0`). Eval and delta read constants without a line
check. So forward references and cycles are excluded today only because
the load's deps include every constant of every term, proofs included.
That holds now (sound), but any change to the deps must first make the
kernel's rule complete: give .olean stores `latest` (one bottom-up pass
per module after "order"; arena terms from their children in
`Proof.add`), so `closed` covers cache hits. Then the cheap walk (own-
module deps only) is sound. In progress on branch `cheap-walk`.

## 2026-12-15: lazy proofs merged (user's choice: merge, then win back speed)

State: checkpoint/simp-index; lazy-proofs (82e5d32) merged plus a reader
count per module so pages are never given back while another domain
decodes a proof of that module (macOS remaps the file over the same
addresses). All tests pass; Init and Lean 0 errors.

- Memory, check -j 8: Init ~690 -> 660 MB, Lean 1.55 -> 1.27 GB; -j 1:
  Lean 1.42 -> 0.95 GB. Store holds 1.60 M terms on Init (was 7.39 M).
- Cost: kernel +12-16% (workers decode proofs, ~70 ns an object; 0.42 s
  of Init's one-domain kernel), load not faster (the walk re-walks an
  object once per declaration reaching it).
- Next (the user asked to win the speed back): decode faster; walk each
  shared object once at load; shrink per-worker state (~25 MB each).
- Measured after the merge: the extra kernel time is decoding itself
  (12.7% of samples), not page faults (keeping pages resident: same
  time, 810 MB). Ideas in FASTER.md's last section.
- slean (the old `_ref/slean` build) rerun after lazy proofs, wall
  seconds best of 2: Init 1T 3.88 vs 5.54, 8T 1.22 vs 1.06; Lean 1T 8.96
  vs 11.18, 8T 2.92 vs 2.61. Still ahead of slean at eight threads.
- Kernel fragility found by the agent: Lean.Grind.CommRing.Mon.mul_k_eq_mul
  did not finish when proof terms did not share ids with the module's
  terms (same structure): the kernel's heuristics depend on sharing and
  cache state. Worth understanding.

## 2026-12-21: lazy proofs built (branch lazy-proofs)

State: branch lazy-proofs off checkpoint/simp-index (627a1ce), one
commit, not merged; make test, IR oracle, front end pass; Init (66150)
and Lean (212552) check with 0 errors.

- Theorem proofs are not decoded at load. `S.Thm p` indexes
  `store.proofs` ({source module; root object; size}); `Store.proof`
  decodes into the worker's `Store.arena` on first use in a session
  (check, unfold, `relevant`). One decoder, `Olean_store.Decoder`, a
  functor over the target (segment, walk, arena).
- The load walks each proof for its constants (same deps and order as
  before), stops at objects the module's types already decoded, and
  records those terms and every Name's constant; the arena's memo pages
  are seeded from that, so proofs share the module's terms. Without that
  sharing Mon.mul_k_eq_mul ran into hugeFuel (see FASTER.md).
- Mapped modules with proofs stay mapped, pages given back after the
  load walk and once the module's last theorem is checked
  (`Compact.drop`: macOS remaps MAP_FIXED, since MADV_DONTNEED/FREE do
  not drop private file pages there; Linux madvise).
- Session lifetime: `Nbe.reset` calls `Store.clear` (chunks back to the
  store's free list, tables cleared); wide supports of arena terms are
  per session (`arena_wides`); `masks` holds only bit masks.
- Peak RSS: Init -j 8 686 -> 635 MB, -j 1 609 -> 462; Lean -j 8 1550
  -> 1219, -j 1 1416 -> 949. Kernel +12-16% (decode moved in); load
  unchanged (the walk costs what decoding did). ab.sh Init: cycles
  +13%, instructions +9%.
- Next: a cheaper walk; per-worker state at 8 domains (~25 MB each).

## 2026-12-20 (later): lazy proofs chosen (user), designed and bounded

The user chose lazy proofs (Gruszka's design) over a compact term layout
(which would save 5-20%). Bound, design and steps are at the end of
FASTER.md ("Lazy proofs, bounded and designed"): peak RSS Init 720 -> 350
MB, Lean 1.78 -> 1.09 GB with proofs not decoded; theorem unfoldings are
rare. Key decision: no branch in `node` (measured +5%); one reserved
index space, store in the prefix, worker chunks above from an atomic
counter. Step 1 done (store in a reservation, Ints.reserve, flat);
next step 2: the chunk allocator and S.Thm holding a proof reference
decoded by the worker. Note: Bigarray's CAML_BA_MAPPED_FILE finalizer
aborts outside the Unix library; reservations are CAML_BA_EXTERNAL with
a Gc.finalise unmap.

## 2026-12-20: .olean files mapped, unmapped per module after decoding

State: branch checkpoint/simp-index, olean-mmap merged (1330ccc); make
test, IR oracle, front end pass; Lean checks with 0 errors.

- Compact.part.data is a mapped bigarray (Unix.map_file) read through
  Compact's checked readers (u8/u16/i32/i64/word/sub/contents); one
  reader for the loader and the IR runtime. Olean_store.decode releases
  (munmap, C stub lib/compact_stubs.c, length set to 0 first) each
  module's parts right after decoding it: only the owner of an image may.
- Peak RSS, check -j 8: Init 985 -> 680 MB, Lean 3.08 -> 1.70 GB (1
  worker 1.45 GB). Lean load +5-10% wall on 8 domains (page faults);
  cycles -3%. Gc.compact after load measured and not kept (150 ms).
- Next for memory (FASTER.md): the peak is now decoding: per-module node
  buffers plus the assembled store copy. Decode into the final array (or
  release segment buffers as assembled) to reach the store plus modules
  in flight. Gruszka: 167 MB Init, 324 MB Lean.

## 2026-12-14 (night): casesOn and matchers reduced directly (from Gruszka)

State: branch checkpoint/simp-index, committed; make test passes, Init
and Lean check with 0 errors.

- b837a00: `Store.cases_of` recognises a casesOn from its value (recursor
  applied in order, minor wrappers dropping the induction hypotheses);
  `Nbe.unfold` applies the picked minor premise directly. Rule selection
  is one function, `with_rule`, shared with `reduce_rec`.
- 1e64d41: `Store.matchers_of` (a body that is a casesOn application);
  unfolding evaluates only the major premise and the picked minor.
- Together on Init, one domain: instructions 43.45G -> 38.61G (-11%),
  values 8.37M -> 6.75M, unfoldings 1.95M -> 1.58M. Lean: 92.4G -> 85.2G.
  Cycles are noisy (machine loaded); re-measure with tools/ab.sh when
  quiet and update FASTER.md's head-to-head table.
- Redesign phase B merged (5b80523): Ir_value is Lean_obj. Numbers Z.t;
  strings OCaml strings; constructors mixed blocks (fields, scalar words,
  one trailing identity word claimed by C CAS); host values (Float,
  Array, Bytes, Closure, Cell, Thunk, Foreign, Packed region objects) as
  an extensible variant. Floats are host values because flat float
  arrays are on. Lean_obj.t is abstract with kind `value non_float`
  (else arrays take the float-checking path, 10% slower). Tags read from
  the header inline (%get_header). set_tag fails clearly (unreachable:
  every object is shared). Interpreter bench 4.86 -> 4.29 s; --values
  AOT 3.66 -> 3.19 s; front end at parity. All tests pass after merge.
  Next for the runtime: compiled code reading fields directly once
  regions are frozen in OCaml format (step 4), and the memory plan in
  FASTER.md (map .olean files; free decoder memos; compact after load):
  1.03 GB -> about 200 MB expected on Init.
- 8b0b6e2: decoder memos from a pool (-40 MB peak). Measured phases on
  Init with one decoding domain: the file strings 346 MB, then per-module
  node buffers +280 MB at decode, the final store +146 MB at assembly;
  freed heap is never returned. Running: an agent mapping the .olean
  files (branch `olean-mmap`, worktree under .claude/worktrees). After
  it: avoid the assembly copy (decode into the final array) so the peak
  is the store plus the modules in flight.
- Unfoldings compared per constant with Gruszka (its `knobs` build at
  ~/src/lean/gruszka/target-knobs, `SK_UNFOLD_HIST=1`): our extra ones
  are repeats lost at session resets; larger sessions cut them below
  Gruszka's but cost more cycles (cache). The lever is a smaller working
  set (value and environment size), see FASTER.md.
- Next kernel ideas from Gruszka's tc.rs (~/src/lean/gruszka/src/kernel):
  see its other "direct" paths (rec_rule, unfold_raw, delta_info),
  hash-consed list environments (bound in FASTER.md).

## 2026-12-14 (late): Gruszka comparison; Ir_value abstracted

State: branch checkpoint/simp-index, everything committed. make build,
make test and the IR oracle pass after the merge below.

- **Ir_value is abstract in practice** (merge of `ir-value-abstraction`,
  1da9c43): no module outside lib/ir_value.ml builds or matches `value`'s
  constructors; access is `of_z/to_z`, `of_string`, `tag`, `field`,
  `scalar`, `set_field`, `classify` (generic code only), etc. This is
  phase A of redesign step 2. **Next (phase B):** reimplement Ir_value over
  `Lean_obj` (lib/lean_obj.ml: Nat = Z.t, String = string, constructors =
  mixed blocks tagged by ctor index, built at run time by the C stub
  `leanox_alloc_ctor`; host values as an extensible variant). Then
  `ir_aot --values` code and the prototype runtime (tools/aot/rt) become
  one backend, which measured 13x the interpreter on the bench.
  lib/ir_value.mli now makes `value` (and `packed`) abstract: the
  compiler enforces it.
  `ir_aot --values` output (tools/aot/values, gitignored) must be
  regenerated after interface changes (ir_aot emits the new calls).
- **Gruszka** (~/src/lean/gruszka, built by the user; counters build in
  target-cnt): about 2x our kernel on Init and Lean at 1 and 8 workers, a
  tenth of the memory (FASTER.md, table). Same values made (7.65 M vs
  8.37 M on Init). Tried and NOT kept: environment first child beside it
  (flat), lazy arguments (82% of thunks forced; 6.06 s vs 4.5 s),
  env_run 4 and 16 (8 is best). Profiles compared (FASTER.md): our
  environments 1.06 s vs 0.26 s and evaluation 1.59 s vs 0.55 s are the
  gap. Next idea there: Gruszka's hash-consed linked-list environments
  with trimming; the counters say 10.1 M pushes copy 33.2 M values and
  52 M lookups, 11.7 M of them at index 9 or deeper, so a plain list must
  keep deep lookups cheap (trim to support first).
- slean is in ~/src/lean/slean (newer than our comparison table).
- All of Init (668 modules) builds on LeanOx equal to Lean (3299 s, 8
  processes). Compiled front end over Ir_value passes front-end tests
  (41.5 s vs 46 s interpreted; build 570 s).

## 2026-12-14: what the redesign is worth, measured

- `Varray` is one polymorphic module for the interpreter and compiled
  code, locked by one compare-and-set; region arrays are frozen behind a
  reader.
- `Ir_eval` exposes its value operations (`field`, `scalar`,
  `set_scalar`, `tag`, `the_obj`) and a registry of compiled functions
  (`Ir_eval.register`): a machine runs a registered function in place of
  its IR. `ir_run`'s main is `Ir_main.main`.
- `ir_aot --values --emit ROOT DIR` compiles over `Ir_value` and writes a
  runner (`DIR/aot_run.exe`: `ir_run` with the functions registered).
  Everything compiled code does not define goes through the machine, so
  initializers, constants and evalConst work unchanged.
- Bench n=100000: interpreted 4.80 s, compiled over `Ir_value` 3.53 s,
  compiled over OxCaml values 0.36 s. Front end (`compileFile`, 11,751
  functions, 239 units, 570 s to build): front-end test 41.5 s against
  46.0 s interpreted, all equal. So the representation is the redesign's
  win (about 10x); removing interpretation about 1.3x.
- Next: the interpreter and runtime functions over OxCaml values (GOAL.md,
  redesign step 2).

## 2026-12-14: all of Init on LeanOx

- `test/init_build.py ... 8 Init`: 668 of 668 modules equal to Lean, 0
  different, 3299 s on 8 processes.
- Bench on the idle machine, AOT in units: 350-385 ms (min 350) over five
  runs; one file was 392 ms. Splitting into units costs nothing measurable.

## 2026-12-14: AOT compiles in units; Init on LeanOx

- Full `Init` build on LeanOx: 441 of 668 modules equal to Lean, 1
  different (`Init.Data.String.PosRaw`: the kernel bridge did not know
  `String.ofList`, a name the kernel introduces for string literals; now
  built from its components). Rerun in progress.
- `tools/ir_aot --emit ROOT DIR` writes one unit per Lean module, with
  modules that call each other through exports merged (strongly connected
  components), and functions within a unit in strongly connected groups.
  The runtime is its own library, `tools/aot/rt`. `--stub` replaces the
  runtime functions by typed stubs, to measure compiling.
- The front end as one file did not compile in 40 minutes (16 GB); as 235
  units it compiles in 85 s (4.7 GB peak). Compiling all of Lean ahead of
  time is practical.
- Out-of-heap blocks with `NOT_MARKABLE` headers, mixed layout included,
  survive full collections and compaction (scratch test): frozen regions
  can be OCaml's own format.
- Bench: 392 ms with sound version arrays (one file, idle machine); 513 ms
  as units on a machine busy with the Init build: compare interleaved.

## 2026-12-14 · Runtime redesign: AOT prototype, 15x over the interpreter

- User: "Start the redesign".
- Workload `$S/pr/Bench.lean` (`bench n`: 100k names `Lean.Meta.Simp.x{i%97}.i`, Std.HashMap, NameMap, quickLt), exe `bench` for native timing.
- `tools/ir_aot.ml`: `--list ROOT` (functions reached, runtime functions with IR signatures; an extern Lean exports code for is followed), `--emit ROOT FILE` (OxCaml: one `let rec` group, f_N per function, nullary object functions cached in `consts`, join points as local functions, `case` on `Aot_rt.tag_of`, shapes `s_N_K` as variants with inline mixed records whose constructor index is the Lean tag, views `v_I` for a word at absolute field index I, sub-word scalars by shift/mask, Num to immediates/`big_k` Z constants/int64 literals).
- `tools/aot/aot_rt.ml`: values (immediates, Z.t Nats, mixed-block ctors, `word` box for UInt64/USize/Float, `arr`, `clo`), 63 runtime functions reusing `Leanox.Hash64` and `Ir_runtime.char_at/chars/push_char` (Hash64 now exported from `Leanox`). Arrays updated in place (prototype: unsound when shared); ptrAddrUnsafe a counter.
- `tools/aot/dune`: `aot_bench` over the generated `bench_gen.ml` (gitignored).
- Results (n=100000, same machine state): AOT 0.30 s, interpreter 4.6 s, native Lean 0.15 s; outputs equal (2729021). n=20000: 39 ms vs native 18 ms.
- Open design points listed in GOAL.md.

## 2026-12-14 · test/init_build.py; the bound for compiling IR ahead of time

- `test/init_build.py RUNNER OUT JOBS MODULE...`: builds Front once (Lake), reads imports from the pinned sources, schedules modules in dependency order on JOBS processes (one LeanOx process per module, as Lake), each importing LeanOx's own outputs; Lean does the same in OUT/theirs; prints per-module times and "same"/"DIFFERENT".
- Run: Init.Data.List.Basic, Init.Data.Nat.Basic, Init.Data.Array.Basic → 45 modules, 45 equal, 309 s on 6 processes (LeanOx 15–35x Lean per module).
- Bound from the 2-domain sample of Basics: dispatch group (Ir_eval body/expr/run/invoke/arg/strip, Array.make, caml_c_call, _tlv_get_addr) 46%, GC 16%, IO 5.5%, hash/compare 4.7%, Zarith 4.7%, regions 3.9%, other 19%. AOT over today's values ≤ 1.8x; the gap needs a value-representation redesign together with AOT. Decision left to the user.

## 2026-12-14 · Init chain on LeanOx

- Scratch driver (`$S/prelude/chain.sh MODULE...`): copies 4.36 sources into ours/theirs, `lean -o` in theirs, `Front`'s `compileFile` on LeanOx in ours (LEAN_PATH = ours, so each module imports LeanOx's outputs), diffs messages.
- Init.Coe 2.8 s (Lean 0.1), Init.Notation 61 s (1.9; 30 M steps), Init.Tactics 44 s (1.4), Init.SizeOf 4.1 s (0.1), Init.Core 28.5 s (1.2): all messages equal, all .olean written. No new coverage failures.
- Next decision (asked of the user): bound an ahead-of-time IR → OxCaml compiler first, or build the parallel module scheduler and accept the current speed.

## 2026-12-14 · Init.Prelude compiled on LeanOx

- Lean's front end on LeanOx compiles the 4.36 `Init/Prelude.lean` (module `Init.Prelude`, `prelude`): no messages (as Lean), writes .olean/.private/.server/.ir (3.6 MB olean vs Lean's 3.4 MB; .ir bytes differ, .ir.sig equal). 28 s vs Lean 1.2 s; 56 M steps.
- Fix: `Primitive.check` accepts an axiom of the reference type for any reference kind (the elaborator's `addAsAxioms` before `Nat.add`, `Nat.ne_of_beq_eq_false`, …; the reference is a model). `test/primitive_test.ml` states the new rule (axiom of the reference type accepted; wrong type or arity refused, axiom or not).
- Front-end test: fixtures are modules (dotted names → paths; source from data/front or the toolchain's `src/lean`); `Init.Prelude` with `Init.Prelude.use.lean` (pp.all checks, `rfl` on Nat.add, `#print axioms`): Lean importing LeanOx's Prelude prints the same as with its own. Test now 46 s.
- Pitfall: `lean --print-prefix` outside a pinned directory gives elan's default (4.37) sources.
- Next: the rest of `Init`, many modules at once on LeanOx (Lake-like scheduler over the import graph), comparing with `lean -o`.

## 2026-12-14 · Kernel bridge: init_quot

- `Ir_kernel.quotient`: Quot, Quot.mk, Quot.lift, Quot.ind built with Lean's own constructors (`mkBVar`, `mkForallEx`, `mkAppEx`, `mkConst`, `mkSort`, `mkQuotValEx`), binder names and kinds exactly as Lean's kernel (taken from `repr` of Init's constants); refuses without `Eq`; then `Kernel.Environment.markQuotInit`. LeanOx's `Quotient.check` checks them; the four are decoded on successive lines (`decode_new ~sequential`), each seeing the previous.
- Front-end fixture `Quot.lean` (`prelude`, Eq, `init_quot`, pp.all checks, theorems using Quot.lift's reduction and Quot.ind): messages equal Lean's; Lean importing LeanOx's .olean prints the same.
- Next: compile `Init.Prelude` itself on LeanOx, then `Init` in parallel.

## 2026-12-14 · Runtime-call fast path: no gain

- Tried passing runtime-call arguments through unchanged when all are relevant and none packed (skip `strip`): 6.9–7.1 s vs 7.0 s. Reverted.
- Conclusion recorded in GOAL.md: the interpreter's remaining cost is spread (dispatch ~27%, GC ~20%, C calls ~15%); the next step worth taking is bounding an ahead-of-time IR → OxCaml compiler with unboxed scalars (Lean compiles IR to C the same way), rather than more evaluator tuning.

## 2026-12-14 · IR-level profile of the front end (measurement only)

- Temporary instrumentation (reverted): time per runtime function, calls per compiled function, on `Basics.lean`.
- No single hot spot. Self-heavy externs are tiny primitives called millions of times: `Nat.add` 2.8 M, `Nat.decLt` 2.5 M, `Array.size` 2.3 M, `ptrAddrUnsafe` 2.2 M, `UInt64.shiftRight` 2.1 M, `Array.ugetBorrowed` 1.3 M, `UInt64.xor` 1.3 M, `USize.land` 1.1 M, `Name.beq` 1.0 M. Each goes through an argument list, `strip`/`view`, a list-matching native and an option.
- Hot Lean code: `Name.quickCmpImpl` 0.88 M calls, `Trie.upsert` loop 0.51 M (token table), `Name.quickLt` 0.39 M, `NameMap.find?` 0.34 M, `Kernel.Environment.find?` 0.32 M, `FilePath.normalize` 0.2 M (path normalization per lookup), parser `andthenInfo`/`epsilonInfo` 0.13 M.
- A per-call `Array.make`-free calling convention (caller writes the callee frame) measured 1%: not kept.
- Next: a calling convention for natives by arity (no list, no option) shared by all of them, so the hot primitives are one closure call; that is the general form of the remaining overhead, not a list of special cases.

## 2026-12-14 · IR frames by lexical depth, static join points

- Profiled `Front.compile` on `Basics.lean` (`sample`, per-thread): the main thread waits on the elaboration task, ~1.4 cores busy, critical path is interpretation; GC pace (`o=`) no change; LEANOX_MAX_DOMAINS 4 best (7.7 s) vs 18 (8.5 s; STW minor GC barrier across domains). C calls (`_tlv_get_addr` on macOS, `uniform_array_make`) ~15%.
- Instrumented (not kept): 21.5 M calls, frames 476 M words (avg 22; 419 k over 128 words) because frame = max var index + 1.
- `Ir_eval.resolve`: slots by lexical depth (`scope = {slots; depth; joins}`); case branches share; join params bound at the Join, its body after them; `Jump` carries the `join` record (no per-call join table, no Join step). Variables out of scope fail at resolve time.
- Basics: 8.0 s → 7.0 s run, max RSS 3.0 GB → 1.8 GB. Oracle ×2, front-end test, make test pass.
- Kernel.check/whnf/isDefEq stay open: kernel terms keep no binder names/info, so results can't be Lean's Exprs; only grind's `checkWithKernel` reaches check (ok/error only).
- Next for speed: per-call arg lists and `strip`/`view` for externs; C-call cost of `Array.make`; an IR-level profile to find hot Lean functions.

## 2026-12-14 · runInit

- `Lean.runInit` (`Ir_env.run_init`): `define` the initializer from the environment, run it (nullary value or closure applied to the world), and `context.set_initialized decl v` (program `initialized` table under `values_lock`, and this machine's fn becomes `Constant`). Unit initializers go through `evalConst` already.
- Front-end test fixtures may have dependencies compiled by `lean -o` first (`LEAN_PATH` = the work dir for both sides); `InitUse` imports `Inits` (a ref, a string and a unit initializer), output equal. dune deps: `(glob_files data/front/*.lean)`.
- Reach 16 open (Cadical 10, Dynlib 3, Windows 2, Kernel.check); census 201.

## 2026-12-14 · Front-end test

- `test/front_end.py` (oracle alias): Lake builds `test/data/front/Front.lean` (`Front.compile`: runFrontend with `oleanFileName?`, file/module/olean from `LEANOX_FILE`/`LEANOX_MODULE`/`LEANOX_OLEAN`); for each fixture (`Basics.lean`: t1 + t4) LeanOx's messages equal `lean -o`'s, and `lean` importing LeanOx's `.olean` prints what it prints importing its own (`Basics.use.lean`). Each work directory carries `lean-toolchain`: elan's default in a temp dir is 4.37, which both `lean` and Front's `lean --print-prefix` would pick. 11 s.

## 2026-12-14 · CompactedRegion.save: LeanOx writes .olean files Lean imports

- `Ir_region.save` writes a runtime value graph with `Compact_write` at base = Name hash (`u64_of key 0`, anonymous 1723) urem 0x7f0000000000, 64 KiB aligned (as `Lean_hash.base`); memo by `address` (sharing by identity; Compact_write also hash-conses ctors and strings); Packed values copied (`view` for non-ctors); Nat via `Compact_write.nat`, small negative Int as the boxed 32-bit pattern, Float as a boxed 8-byte ctor, ByteArray as sarray 248 width 1, Thunk 251 (value, null closure); closures and other kinds fail loudly. `Compactor {written; next}` chains parts (next = end rounded to 64 KiB, as olean_write). allowClosures=true is refused.
- Scratch `Dbg.compileFile` (`LEANOX_FILE`, `LEANOX_OLEAN`, `LEANOX_MODULE`): runFrontend with `oleanFileName?`. t1 compiled on LeanOx (5.9 s) → `T1M.olean` 184 KB (Lean's 170 KB); `lean` importing it prints the same as importing Lean's own (md5 equal) for #eval/#check/#print axioms.
- Probe `regionSave`: save, chained second part sharing objects, read both back: equal to Lean.
- Reach 17 open (Cadical 10, Dynlib 3, Windows 2, runInit, Kernel.check); census 202.
- Next: a test that compiles a module on LeanOx and imports it with Lean; `runInit` (user `initialize`); then compile a real package (Lean's own `Init` needs `prelude` + quotient declarations).

## 2026-12-14 · Front end 3× faster: precise stuck detection, IR decoded on demand

- Sampling t1 (`sample PID 10`) showed every thread idle and the collector domain asleep in its spacing pause: the front end waited on dropped promises, and `stuck ()` was true in gaps between jobs, so collections ran early, found nothing, and spaced the needed one 9× its 1.3 s later. Now `queued` counts queued jobs (`push` incr; `take` incr busy then decr queued), `stuck = busy=0 && queued=0 && waiting>0`, a fiber's continuation pushes its resume before ending its wait, and a main-thread wait is ended by the filler (`on_fill … decr waiting`). t1: 16.1 s → 5.0 s run. 20/20 8-domain runs of droppedPromises/tasks/timers equal the 1-domain output.
- The linked program was 700 MB of decoded IR; a full collection cost 1.1 s before anything ran. `Ir.t.decls` is now `entry iarray` (`id`, `decode`), indexed at load (`Ir.index`, names from the module's table, decode under a per-module lock); the files stay in memory (387 MB of strings, one block each). `Ir_eval.program` keeps `decls : entry` and a shared `decoded` cache (`compiled_decl`). Tools use `Ir.decoded`. Link 1.4 → 0.6 s, full collection 1.5 → 0.7 s.
- t1 5.5 s, t4 8.0 s wall (were 19.6 s, 23 s). Remaining: 0.6 s link, 0.6 s init, 0.7 s one full collection (31–58 promises the elaborator drops), evaluation. Next for speed: map .ir/.olean files instead of reading (Compact over bigarrays), then profile evaluation.

## 2026-12-14 · Nested inductive types

- `Ir_inductive.build` works over **families**: the declared types, then one per nested occurrence (`J As` with As mentioning the block, J's whole mutual block added, J's level params instantiated with `Lean.Expr.instantiateLevelParams`, parameters instantiated syntactically), discovered while processing each family's constructors' fields in order, as `Recursor.analyze` does. Aux recursors are `Main.rec_k` (`Name.appendIndexAfter`). `family_of` matches name, levels (`levels_eq`), parameter args (`Ir_expr.equal ~binders:false`), arity, and no block occurrence in indices. The family count is checked against LeanOx's `nested` before building. `build` takes `~find` (ConstantInfo lookup in the kernel env).
- Kernel messages no longer say "(kernel)" twice: Lean adds the prefix.
- Probe `inductiveAdds` gains a tree nested in `L` and a type nested twice (`L (L R2)`): constants identical to Lean's (`Tr.rec_1`, `R2.rec_1`, `R2.rec_2`).
- Scratch `$S/pr/t4.lean` (namespaces, class/instance, structure extends, deriving, fib, well-founded gcd with termination_by/decreasing_by, mutual even/odd, nested Tree with structural recursion, macro, notation, decide, omega, #print axioms, #check @Tree.rec, 6 #evals): output identical to Lean's, 21 s.
- Probe `timers`: compare the reset timer's wait with 5×ms (true ≈ 6×ms, without reset 4×ms): `monoMsNow` rounds down, and an 8-domain oracle run read 59 ms once.

## 2026-12-14 · evalConst, inductive types and casesOn in the kernel bridge

- **evalConst** ([lib/ir_env.ml](lib/ir_env.ml)): `Ir.Decls` is now a functor over `Decode.OBJECTS` (`Ir.Compacted` for `.ir` files; `Ir_env.Decls` over runtime values via the new `Ir_objects`, moved out of Ir_kernel; `OBJECTS` gains `array`). The program gains a `defined` table (`Ir_eval.define`, `find_decl`; `fn.decl` mutable, re-resolved when a name was looked up before being defined). `context` gains `decl`, `compiled_in` (the module the program compiled a name from) and `define`. Rules: compiled code is used only if `getModuleIdxFor?` names the same module (the program links every `.ir` on the search path, e.g. Probe's own `Point`); declarations differing from the program's under the same name, and their callers (fixpoint), get a fresh version `name\000k` (`Ir.rename`). Nullary → value, else closure. Unknown → `Except.error "unknown declaration 'n'"`.
- **Inductive types** ([lib/ir_inductive.ml](lib/ir_inductive.ml)): builder (locals as fvars `_ind_fresh.k`, `bind` via `Ir_expr.abstract` + `Lean.mkForallEx/mkLambdaEx`) following slean's `inductive.rs` (`mk_rec_infos`, `mk_rec_rules`, `declare_recursors`, `infer_implicit` = `Lean.Expr.inferImplicit _ big false`). Types read syntactically (Lean whnfs): a difference fails LeanOx's check. `Ir_kernel.analyze` decodes the types/constructors (placeholder flags), runs `Recursor.generate` with a checker whose decl is the main type at line 2, and returns elim param / k / flags. The final block (types, constructors, recursors) is decoded and every decl checked (`Kernel.verdict` → `Inductive.check` → `Recursor.validate`). Nested types fail with "not supported yet".
- **mkCasesOnImp** (`Ir_inductive.cases_on`, port of cases_on.rs), safety from `ConstantInfo.isUnsafe` of the constants used.
- Probe `inductiveAdds`: 9 inductive declarations (enumeration, recursive, parameter+universe, K, indexed Prop family, reflexive, mutual, two refused), every constant printed with `dbgToString` (binder names, infos, flags, rules) plus `casesOn`: identical to Lean's.
- A task that raises prints `LeanOx: a task failed: …` with the backtrace (`OCAMLRUNPARAM=b`): Lean never fails a task, so this is always LeanOx's error, and the waiter may only see a dropped promise.
- Front end: scratch `$S/pr/t1.lean` (inductive, structure, deriving Repr/DecidableEq, match, cases, induction+simp, three #eval) prints exactly Lean's output via `frontFile` (Dbg.lean: `LEANOX_FILE=t1.lean ir_run --init Lean frontFile 0`) in 17.5 s.
- Reach: 18 open externs (Cadical 10, Dynlib 3, Windows 2, runInit, Kernel.check, CompactedRegion.save). Census 203 open.
- Next: larger files (namespaces, classes/instances, `initialize`, mutual/well-founded recursion), nested inductives (`elim_nested_inductive`), quotients; then profile the 17 s.

## 2026-12-14 · Kernel bridge, shared decoder, runModInitCore, thread-safe arrays

- **One decoder** ([lib/decode.ml](lib/decode.ml)): `Decode.Make (O : OBJECTS)` decodes Name/Level/Expr/ConstantInfo into `Env.decl`; `Olean_decode` is its compacted instance (`Objects`, pointer keys; `names.ctx` replaces `names.image`; decoder `label` replaces `src`; `header src ptr` wrapper). `native-list-lookup` (uses this loader) 10.5–11.9 s after vs 11.0–12.7 s before: no regression. `olean_store.ml` remains a separate tuned decoder of the same format (for `leanox check`): a DRY debt to weigh with measurements.
- **Kernel bridge** ([lib/ir_kernel.ml](lib/ir_kernel.ml)): runtime-value instance `Values` (key = address lsr 2), per-domain decoders with interleaved shared arenas (stride 2^16, fails loudly beyond), names back-table (string → Name object, via the decoder's new `on_name`), constant cache by ConstantInfo object. `add` checks duplicates (`alreadyDeclared`), checks safe declarations with `Kernel.verdict` against an `Env` whose `fallback` reads Lean's `Kernel.Environment.find?` (unsafe/partial use refused), then folds Lean's private `Kernel.Environment.add`. Checked declarations get `line=1` (found constants are line 0). `required` primitives computed once against the pinned reference (mutex, not Lazy: Lazy raced across domains). Elab variants go through `Environment.toKernelEnv` and `updateBaseAfterKernelAdd`. Quot and inductive declarations return `other "... not supported yet"`.
- **runModInitCore**: `context` gains `initialize : string -> bool`; `Ir_runtime.module_of_symbol` reads the symbol with Lean's `Name.demangle?`. `Ir_eval.initialize_module ~startup` (IO.initializing only at startup); `init_lock` serializes initializations, `values_lock` guards `initialized`; a nullary declaration resolved before its module was initialized still gets the value.
- **Thread-safe persistent arrays**: the oracle caught `mkEmptyEnvironment` on 8 domains corrupting the shared `envExtensionsRef` array (`Array.mapMUnsafe` updates; rerooting mutates cells). Each family now has a lock (`cell.lock`, `Varray.locked`); `Frozen` region arrays read without it.
- `Clear` (from `dec`) no longer spends fuel. Importing `Lean`: 4.9 s, 96 M steps (was 9.4 s).
- Probe gains `kernelAdds` (9 declarations: axioms, definitions, a type mismatch, a non-Prop theorem, a duplicate, an unsafe axiom and its safe use, a universe-polymorphic definition), equal to Lean.
- Front end: `runFrontend` on `def x : Nat := 1 + 1 / #eval x / theorem / #print axioms` now stops at `evalConstCore` (#eval). Next: evaluate IR decls from the environment (`Lean.IR.findEnvDecl`): decode `Lean.IR.Decl` runtime values (share `Ir.decode_decls` through the object view), machines whose lookup falls back to an environment, closures that keep it.

## 2026-12-14 · Front end runs to the kernel: init all of Lean, dropped promises, bounded arrays

`Lean.Elab.runFrontend` on a one-command file now parses and elaborates until it calls `addDeclCheck` (the kernel bridge, next). Three general fixes got it there:
- **Persistent arrays bounded** (`Ir_value.Varray`): `Root of buffer * count`; once the differences against a buffer reach its length (min 4), the next update copies into a fresh root; growth also detaches. Old `PersistentHashMap` node versions had been 20–44k differences away from 32-slot buffers: initializing `Lean.Elab.Frontend`'s closure took 80 s, all of `Lean` now 0.55 s.
- **`ir_run --init MODULE`** initializes a module first, as a program linking it does; the front end needs `--init Lean` (its elaborators register from modules outside `Lean.Elab.Frontend`'s closure, e.g. `Lean.Elab.Declaration`). The `initialized` count line is flushed.
- **Dropped promises** (`Ir_task`): the finaliser mechanism (`drop`/`drain`, which ran only on the registering domain, so idle workers never noticed) is replaced by a weak table of unresolved promises; `busy` (workers in a job) and `waiting` (blocked main waits plus suspended fibers) define `stuck`; a worker finishing or suspending a job and a main wait call `request_collection`, which wakes a collector domain (started by atomic flag): minor collection and sweep, then if nothing found a full one, spaced to ≤10% of time. `LEANOX_GC_TRACE=1` prints the counts. The evaluator's new `Clear` (from `dec`/`del`) makes dead frame slots collectable; without it a dropped promise stayed reachable from its frame.
Probe gains `droppedPromises` (main thread and pool task), equal to Lean; oracle clean 4/4 and 20/20 repeated runs on 8 domains. Front-end probe (scratch Dbg.lean `frontProbe`, a `prelude` file): `--init Lean` 0.55 s, run 9.9 s to the kernel call with 6 minor and 1 full collection, so the time is evaluation, to profile.

## 2026-12-14 · importModules runs

With compacted regions read in place, Lean's own `importModules` runs on the IR runtime unchanged: `Init.Prelude` (2,352 constants), `Init` (66,150 constants, 668 modules) and `Lean` (212,552 constants, 2,419 modules) give the same constants, types and module counts as Lean. Time: `Lean` 9.4 s of evaluation, 95 M steps, 1.5 GB RSS; Lean's whole `lean R.lean` run takes 2.0 s. Probe gains `imported` (import `Init.Prelude`, the n-th constant by name with its type and module index), equal to Lean. Next: the kernel bridge (`Kernel.Environment.addDeclCore`) and `runFrontend`.

## 2026-12-14 · Compacted regions read in place

Decision recorded in GOAL.md (user, 2026-12-14): run Lean's own compiled front end on the LeanOx runtime with LeanOx's kernel.

`Lean.CompactedRegion.read`/`free` ([lib/ir_region.ml](lib/ir_region.ml)) load a part once per process (registry by path) and return its root as the new `Ir_value.Packed {region; at}`, `region = {part; deps}`. Measured first: an eager forward-sweep decode of all Init/Std/Lean parts took 28.4 s (1 domain) / 14.4 s (8) and 9.4 GB RSS, so it was replaced by in-place reading: 1.64 s / 0.16 s and 1.7 GB (the file bytes), walking all 524,698 constant names. `Ir_value.Region` reads pointers (odd = scalar, else an object in the part or a dependency), tags, checked shapes, fields, scalar areas and array lengths. `view` decodes one level (ctor with packed fields and its region address as id; array as a `Frozen` varray root, copied on first update; ByteArray/FloatArray; string; bignum; thunk); compacted refs and tasks fail loudly. `leaf`, `tag_of`, `field_of`, `scalars_of`, `u64_of`, `u8_of`, `is_ctor`, `same` (identity across reads). The evaluator reads Case tags, fields and scalars of packed values directly (`read_scalar` now takes bytes, start, length) and views extern arguments. Ir_expr/Ir_mvars go through the helpers and `same` instead of `Obj` patterns and `==`. Fresh addresses are now 4 mod 8, disjoint from region objects. `Compact.bignum` (signed, shared with `literal_nat`). Probe gains `oleans` (Lean's `readModuleData` of Init/Prelude: counts, names, a type's `dbgToString` and hash), equal to Lean. Open externs 210, reached by the front end 24.

## 2026-12-14 · Module initialization

`Ir.t` gains `imports` and `inits` (`Ir.init_entries` reads `Lean.builtinInitAttr` and `Lean.regularInitAttr` entries, (decl, initFn or anonymous), from the .olean main part and the .ir, deduplicated). `Ir_eval.program` gains `modules` (by name, from the path under a search directory), `owner` (decl to module), `initialized` (decl to value) and `started`. `Ir_eval.initialize m root` runs the import closure in order, each module once, calling init functions with the world argument and storing ok values; an error fails with `IO.Error.toString`. `lookup` gives initialized declarations their value; `Ir_os.initializing` is true meanwhile. `ir_run` initializes the modules of the called functions before running calls, reports `init` time, and with LEANOX_INIT_COUNT=1 prints module and value counts. Before this, every `builtin_initialize` reference (e.g. `envExtensionsRef`) reached `unreachable`; now `mkEmptyEnvironment` works and adding a declaration reaches `Lean.Kernel.Environment.addDeclCore`, the kernel bridge. Probe gains `initialize` declarations and `initialized`, equal to Lean.

## 2026-12-14 · TCP sockets

`Ir_async` gains Std.Internal.UV.TCP.Socket (all 17 operations): nonblocking descriptors created on bind/connect for the address's family (options such as noDelay queued until then), one-shot read/write watchers on the loop, promises of `Except IO.Error _` (error tag 0, ok tag 1), recv up to min(size, 1 MiB), EOF as none, cancelRecv/cancelAccept resolve the pending promise to none, SO_REUSEADDR on bind as libuv does, keep-alive delay through a C stub (`leanox_keepalive`, TCP_KEEPALIVE on macOS, TCP_KEEPIDLE elsewhere), SIGPIPE ignored when the loop starts. Addresses: SocketAddress v4/v6 tag 0/1, each obj [ip array] + u16 port scalar. Probe `sockets` (echo, tryAccept empty and after waitAcceptable, shutdown then EOF, peer address, refused connection with Lean's message) equals Lean; 20 runs clean.

The `tasks` probe was racy in Lean itself: `IO.waitAny [never.result?…, pure (n+7)]` sometimes returned 0 because Lean's reference counts dropped the `never` promise (resolving it to none) before the wait; it now resolves `never` after the wait. Open 229 to 212; reached 40 to 25 (SAT solver 10, Windows 2, the rest the front-end bridge).

## 2026-12-14 · Event loop and timers

New `lib/ir_async.ml`: one loop domain (spawned on first use; the wake pipe is created under a mutex before the domain, a lazy pipe forced from two domains raised CamlinternalLazy.Undefined and killed the loop, hanging later waits) selects on watcher descriptors plus the pipe, timeout from a `Map` of alarms keyed (deadline ns, sequence). `at ms f`/`disarm`, `readers`/`writers` one-shot watcher lists are ready for sockets. Timers (Std.Internal.UV.Timer mk/next/reset/stop/cancel) follow the docstrings; a repeating timer's first tick is resolved by the loop (Lean resolves it asynchronously too). Probe `timers` (an IO action) checks firing, same promise after firing, the next repetition, that stopped/cancelled promises never fire, and that reset delays; it avoids asserting when dropped promises resolve to none, which Lean's reference counts do at last use and the collector later. 40 consecutive runs clean. Open 234 to 229; reached 43 to 40.

## 2026-12-14 · instantiateMVars

New `lib/ir_mvars.ml`: `Lean.instantiateExprMVarsImp` and `instantiateLevelMVarsImp`, ported from slean `slean-frontend/src/cpp/instantiate_mvars.rs` (Lean's instantiate_mvars.cpp). Context access through Lean's exports (`Lean.MetavarContext.getExprAssignmentExp`, `getDelayedMVarAssignmentExp`, `Lean.assignExp`, `Lean.getLevelMVarAssignmentExp`, `Lean.assignLevelMVarExp`, `Lean.DelayedMetavarAssignment.fvarsExp/mvarIdPendingExp`), constructors `Lean.mkSortEx/mkConstEx/mkLevelSuccEx/MaxEx/IMaxEx`; the kernel's simplifying `mk_max`/`mk_imax` and `apply_beta` (zeta, through mdata) are here. Differences from the C++ that do not change results: pass 2's scope cache is a stack of tables (entries degrade to the level of their result scope when a scope ends) instead of generation lists; lifting of substituted values is cached per (value, amount) without the #14329 origin redirection; caches key every node rather than only shared ones. Probe `metavariables` (15 terms: direct, beta heads, levels, unresolvable and resolvable delayed assignments under binders, nested delayed, write-back of normalized assignments) equals Lean. Open 236 to 234; reached 45 to 43.

## 2026-12-14 · Expr.dbgToString

`Ir_expr.to_string` ports the kernel printer (slean `slean-frontend/src/cpp/print.rs`): binders opened as fresh free variables named by `Lean.Name.appendIndexAfter` against names used in the body, numerical binder names become `x`, numerical mvar roots `M`, arrows for non-dependent explicit Pi, `Type.{l}`/`Sort.{l}`, explicit levels as numbers, `max`/`imax` chains flattened, `[mdata k:v ...]`, projections 1-based, `"` escaped. Level zero is a scalar in the IR: `Ir_expr.tag` and `data` accept scalars (data 0). OxCaml locality: a local closure in tail position needs `[@nontail]`, and a closure passed to `String.iter` cannot capture a local one. Probe `printed` (24 forms) equals Lean. Open 237 to 236; reached 46 to 45.

## 2026-12-14 · Expression and level operations

New `lib/ir_expr.ml` (resolved after `resolve_object` in `Ir_runtime.resolve`): Expr.data/mkData/mkAppData, Level.mkData/beq, Expr.eqv/equal/lt/quickLt, instantiate/instantiate1/instantiateRev/instantiateRange/instantiateRevRange, abstract/abstractRange, hasLooseBVar, lift/lowerLooseBVars, findImpl?/findExtImpl?, replaceImpl. Semantics from slean's ports of Lean 4.36's C++ (`_ref/slean/crates/slean-leanobj/src/{expr,level,expr_eq,expr_lt,instantiate,abstract_,loose_bvars,for_each,replace}.rs`, entry conversions in `slean-frontend/src/cpp/`). Layout: tags bvar0 fvar1 mvar2 sort3 const4 app5 lam6 forallE7 letE8 lit9 mdata10 proj11; data word is scalar offset 0, binder info / nonDep byte at 8; levels zero0 succ1 max2 imax3 param4 mvar5 with data at 0. Constructors go through `ctx.call "Lean.mk*Ex"`, so Lean computes hashes. `name_eq` moved here from ir_runtime. Probe `expressions` (every operation, 196 order/equality pairs, hashes) equals Lean. Open 259 to 237; reached 68 to 46.

Next on this path: `Expr.dbgToString` (slean ports the C++ printer in `slean-frontend/src/cpp/print.rs`, 489 lines) and `instantiateExprMVarsImp`/`instantiateLevelMVarsImp` (`instantiate_mvars.rs`, 966 lines). The rest (kernel, environment, initializers, regions, dynlib) is the front-end bridge proper.

## 2026-12-14 · Pointer identity

`ptrAddrUnsafe`, `ShareCommon.Object.eq/hash` are implemented. `Obj`, closures, `varray` and references (now a record `reference`, was `value ref`) carry `mutable id : int [@atomic]`, zero until `Ir_value.address` claims a fresh multiple of 8 by compare-and-set; `obj`, `with_scalars`, `closure` constructors start it at 0, and `Varray.set/push/pop` give the new version id 0 (a new version is a new object). Small Ints are their boxed form `2n+1`. Strings, bytes, floats, big Ints use a weak ephemeron table under a mutex: equal content shares an address while the first keyed copy lives; afterwards an address may change, which only causes a cache miss. Thunks and host objects fail (Lean never asks). ShareCommon eq/hash compare one level: tag, scalars and field addresses. Probe `identities` (ptrEq, PtrSet membership) equals Lean. Open externs 262 to 259; reached 71 to 68. No measurable cost is expected (one word per object, untouched unless asked), but the kernel evaluator does not use these types.

## 2026-12-14 · Runtime odds and ends; pointer identity is a design question

`resolve_object` in `lib/ir_runtime.ml`: Nat.powMod, String.get?/Pos.Raw.get?/isValid, String.Slice hash and order, ByteSlice.beq, isExclusiveUnsafe (false: callers copy), isScalarObj, ShareCommon as identity (sound: sharing only saves memory), Void.mk, sorryAx (fails "executed 'sorry'"), BinderInfo.toUInt64 and Lean's limits (closure args 16, ctor tag 243, objs 255, scalars 1023, usize 8, from lean.h and Lean). `lib/ir_os.ml`: IPv4/IPv6 parse and print as libuv's inet_pton/inet_ntop (embedded IPv4, longest zero run, zone ids, leading zeros rejected), timeit (to the current stderr stream, Lean's ms/s format), allocprof, githash (`Compact.commit`), libuv/OpenSSL versions. test/ir_eval.py gains `runtimeMisc` (26 IPv6 and 11 IPv4 strings, UTF-8 positions, slices), equal to Lean. Open externs 291 to 262; reached 86 to 71.

Left open on purpose: `ptrAddrUnsafe` and `ShareCommon.Object.eq/hash`. Lean's `ptrEq` is `ptrAddrUnsafe a == ptrAddrUnsafe b`, and ReplaceLevel, ForEachExprWhere, PtrSet and Canonicalizer key caches on addresses, so equal addresses must mean the same object; a structural hash would make caches answer for a different expression. OCaml's moving collector has no stable address. The sound options are an identity word per object assigned on first use (Atomic counter, +1 word per Obj) or native expressions; this belongs with the decision on how Lean's front end runs.

## 2026-12-14 · Child processes

`IO.Process.spawn`, `Child.wait`, `tryWait`, `kill`, `pid`, `takeStdin` in `lib/ir_os.ml`, with `posix_spawnp` and `waitpid` in the C stub (fork is refused once domains run; create_process cannot set cwd or setsid). Exit status: code, or 128 + signal. A program that cannot run or a cwd that cannot be entered spawns `/bin/sh` printing Lean's own message ("could not execute external process 'x'", "could not change directory to d") and exiting 255, as Lean's child does. Lean closes a taken stdin when its last reference drops (`IO.Process.output` and the server's `lake setup-file` call rely on it); without reference counts, a taken stdin closes when the parent first reads that child's stdout/stderr or waits for it (handle field `closes_first`). Handles now carry `closed`, so an explicit close and the GC finaliser never close a reused descriptor twice, and operations on a closed handle fail with EBADF. Lean 4.36 rejects a structure instance with a trailing comma before a newline. test/ir_eval.py gains `processes` (output, exit codes, fed input, cwd, env changes, empty env, kill → 137, missing program and directory), equal to Lean. Open externs 297 to 291; reached 90 to 86.

## 2026-12-14 · Tasks, promises and locks on domains

New `lib/ir_task.ml`. A task is a cell filled once (spawn by a pool job, promise by resolve, map/bind by continuations). Pool workers (capacity − 1 domains, started on first use) run jobs as fibers: waiting for an unfinished task performs `Await`, the continuation waits on the cell and resumes on its home domain (whose interpreter machine it uses; `context.local` gives each domain its own machine). Mutex, recursive and shared mutexes and condvars wait on cells too, so fibers never trip OCaml's error-checking mutex. Main-domain waits block. Unresolved promises reclaimed by the GC resolve to none at the next safe point (finaliser only pushes onto an atomic list). Dedicated priority shares the pool (spawning domains beyond the core count hurts OxCaml's GC). test/ir_eval.py gains `tasks`: 3^5 nested waiting tasks, bind/map chains, failing IO tasks, promises, waitAny, cancellation, contended mutex, condvar; equal to Lean, and 20 repeated runs of the widest case agree. Open externs 333 to 297; reached by the front end 108 to 90.

## 2026-12-14 · The operating system for compiled Lean code

New `lib/ir_os.ml` with `lib/ir_os_stubs.c`: file handles (read-ahead like C's FILE; a write after reading lands at the OS position and truncate at the logical one, as Lean on macOS), the standard streams per domain (setStdout and friends, so `withIsolatedStreams` works), paths, directories, metadata with nanosecond times, rename, links, permissions, temp files and dirs, flock, environment, pid, cwd, exit, random bytes, monotonic and wall clocks, platform and target triple, Lean's version and shell defaults (read from Lean itself), dbgTrace and profileit. IO errors carry Lean's constructor and wording: the stub's table was read from Lean 4.36's own `lean_decode_io_error` (a C program against libleanshared) and is keyed by errno name; all 106 macOS errnos match. `Ir_value.foreign` is an open type for host objects; the runtime context gains `call` (a compiled function by name). ByteArray now resolves per operation (the family had claimed every name, hiding copySlice and compare from the census), gains both, and FloatArray is a persistent array of floats. test/ir_eval.py gains `files` (real files in a temp dir, errors, locks, truncate, captured streams), equal to Lean on 1 and 8 domains. Open externs 424 to 333; reached by the front end 154 to 108. Heartbeats are not counted (limits never fire); processes, tasks and promises are next.

Note: running `lean` in a directory without `lean-toolchain` made elan resolve `stable` and download 4.37.0 into ~/.elan; scratch Lean work belongs in a directory pinned to 4.36.0.

## 2026-12-14 · Float32 as the Float family rounded to single precision

`float_op ~single` serves Float and Float32: each result is rounded once to single precision (exact for arithmetic and sqrt; library functions such as sin are the double ones rounded). New operations from lean.h: frExp, scaleB, fma, IEEE minimum/maximum (a NaN operand is the result, -0 below +0) and their Number forms, saturating conversions to signed words (NaN to 0), ofModel/toModel (the bit pattern). Integers past 2^53 convert to floats with one rounding (leading bits plus a sticky bit), for words too. Families now choose their operation when the function is resolved. test/ir_eval.py gains `floats`, compared by bit patterns, matching Lean. Open externs: 424 (was 485); reached by the front end: 154 (was 159).

## 2026-12-14 · Signed machine words in the IR runtime

Int8, Int16, Int32, Int64 and ISize are the unsigned word family read through their sign (Lean stores them as bit patterns): `word ~signed bits`. Only division (truncating, by zero 0), remainder (sign of the dividend, by zero the dividend), abs, arithmetic right shift, shift amounts (modulo the width, non-negative), comparisons, toInt, toFloat, repr and widening conversions (sign-extending) read the sign. test/ir_eval.py gains `signedWords` (every width, minimum values, zero divisors, negative shifts, conversions) and arguments 41, 168, 300; it matches Lean byte for byte. Open externs: 485 of 1,029 (was 610); reached by the front end: 159 (was 235).

## 2026-12-14 · Toward elaborating Init: what Lean's own front end needs

`leanox native` on Init/Prelude.lean stops at line 35 of 6,168 (`set_option bootstrap.inductiveCheckResultingUniverse false in`): the hand-written front end covers a subset, while Init depends on syntax, macros and tactics defined in Lean.

The general path is to run Lean's own compiled front end on the OxCaml runtime (lib/ir_eval.ml) with our kernel. tools/ir_reach.exe measures what that needs: from Lean.Elab.runFrontend plus every initializer and built-in registration (39,775 roots), 195,233 compiled functions are reached and 235 of the 610 open externs. By family: fixed-width signed integers and Float32 about 81 (one shared implementation, as for unsigned words); Lean.Expr and Lean.Level operations 23; kernel entry points, metavariable instantiation and module initialization about 15; tasks, promises, mutexes 14; IO, files, processes, platform and time about 45; sockets, CaDiCaL and dynamic libraries about 30, not needed for Init.

`_build/default/tools/ir_reach.exe "$(lean --print-libdir)" 8` (4.4s).

## 2026-12-14 · Benchmark on Morrobay (Xeon W-2191B, 18 cores)

bench/morrobay.json, at ac21019 with slean b88a41db built there; Talmud's replay paused for it, load about 5 from system daemons (Photos media analysis, analytics).

| Seconds | LeanOx 1T | slean 1T | LeanOx 8T | slean 8T | LeanOx 16T | slean 16T |
| --- | --: | --: | --: | --: | --: | --: |
| Init | 6.56 | 5.00 | 1.70 | 1.53 | 1.27 | 1.29 |
| Std | 9.80 | 8.22 | 2.52 | 2.61 | 1.80 | 2.24 |
| Lean | 13.19 | 11.52 | 3.81 | 3.68 | 2.93 | 3.02 |

Sixteen-thread figures are three runs each, all close (LeanOx 0 errors). On this Intel machine LeanOx trails at eight threads on Init and Lean, unlike on the M1 Max, and pulls ahead at sixteen: it scales further (Lean 4.5x from 1 to 16 threads against slean's 3.8x). Stock leanchecker on one thread: 70.9s, 110.6s, 142.2s.

## 2026-12-14 · Design review: what each kernel layer is worth

Each layer switched off in turn; Init one domain instructions, and Lean (and Std) eight-domain kernel seconds, interleaved best and median of five against the same baseline build.

| Layer | Without it | Verdict |
| --- | --- | --- |
| Prefix-type cache (and the store's shared bit) | Init +1.3% instructions; Lean 8T no worse | Removed (96d6a52), 60 lines of kernel |
| Open applications reused where environments agree (seen_in, seen_ty) | Init +5.7% instructions; Lean 8T +3% best | Kept |
| Front table for closed terms | Init +10% instructions; Lean 8T +6% | Kept |
| Exact table for closed applications, lets, projections | Init +0.8%; Lean 8T +3% best, +6% median | Kept |
| Smaller tables above two domains (crowded) | Lean 8T +9%, Std 8T +10% | Kept: per-domain footprint is what eight domains pay for |

Not measured, kept as structural: per-value results (reduct, unfolding, type) beside each value; wide supports (without them one Std declaration made four times slean's comparisons); counters in an off-heap array, reached only through named accessors.

## 2026-12-14 · One evaluator again; design review against AGENTS.md

The user set the bar (AGENTS.md): beauty that enables performance; many threads are what count (losing to slean on one thread is acceptable if we win on many); sound and DRY over many small brittle optimizations.

Done under it:
- 62d9c33: fixed arena reservations (stage 1 of SHARED.md, neutral) reverted to growable arrays, since they added an "arena exhausted" failure on larger declarations; the run-values position moved out of packed bits in the marks word (silent overflow past 2^25 slots) into a sixth environment word. +0.4% instructions.
- Nbe2 merged into lib/nbe.ml, the duplicate (about 2,300 lines, 161 differing) deleted, the evaluator functor and LEANOX_EVAL removed; the export path and tests now use the improved evaluator too. tools/ab.sh compares two executables. Checks: make test, make arena and make arena-store (223 each, 0 failures), Init, Std, Lean at eight domains 0 errors.
- Not kept: counting compiled out (-1.2% instructions, but LEANOX_STATS would be lost).
- SHARED.md marked shelved.

Still to review against the bar (each a layer that needs its own invariant; measure what each is worth before keeping or removing): two caches for closed terms (front table and the exact closed table); seen_in/seen_ty with agree; the prefix-type cache in infer; per-value memo words; wide supports in two halves; the counters kept in a Bigarray (regs) to avoid write barriers, read through numbered accessors; crowded (smaller) tables above two domains.

## 2026-12-14 · Benchmark 4; operation counts against slean; compiler flags

ed1041e: chart rerun with Nbe2 (iCloud slean-vs-leanox-4.png). One domain against slean: Init 4.83s/3.38s (1.43x), Std 7.04s/5.75s (1.22x), Lean 10.94s/9.20s (1.19x); eight: Init 1.02/1.13, Std 1.57/1.88, Lean 2.51/2.89 (the machine was busier than for chart 3, slean included).

Init, one domain, counts: evaluations 52.6M (slean 44.7M), misses 13.7M (14.7M), new values 8.6M (6.75M), environments 11.3M (10.7M with frames), inferences 9.0M (12.3M), comparisons 2.43M (2.69M), unfoldings 1.95M (1.25M). The extra unfoldings are what slean's derived rules save; with them off its counts match ours (FASTER.md), so the gap is cost per operation.

Compiler flags on the leanox library, Init one domain, instructions: -O3 43.15G; -O3 -unsafe 42.74G (-1%, not worth losing bounds checks in the kernel); -inline 400 43.19G; flambda2 inline-large-function-size 400, max-depth 3: 43.17G.

## 2026-12-14 · Evaluation cache size at one domain

Nbe2, Std, one domain: evaluation cache 2^16, 2^17, 2^18 entries give 68.85G, 68.67G, 68.54G instructions, but 2^18 is slower in cycles (4 interleaved runs: 22.25-22.57G at 2^16, 22.96-24.41G at 2^18). Kept 2^16.

## 2026-12-14 · Nbe2 is the default store checker

Kernel.run_store uses Nbe2 unless LEANOX_EVAL=1. Checked with Nbe2 as default: make test exit 0, make arena-store 223 exports 0 failures, Init, Std, Lean at eight domains 0 errors. One domain against Nbe: instructions about -5% on Init, Std and Lean, cycles about -3% on Init and Std. Against slean on Lean: 93.5G instructions against 76.5G (1.22x).

## 2026-12-14 · Environment pushes: counted; not interning them is ruinous

Init, one domain, Nbe2: 24.8M pushes, 14.5M of them found already interned (59%), 80k collapse a full run into a frame; extend is 4.57M calls of 13.5M values (about 3 each); 3.0M trims miss their cache. Allocating every push without looking it up (closures stay canonical through trim) raised evaluations 20% (53.0M to 63.9M) as identical pushes stopped meeting in the evaluation cache, and instructions tenfold (table clustering): reverted. Interning pushes earns its probe.

## 2026-12-14 · Nbe2 profile; placeholder cached

Time Profiler, Init, one domain, Nbe2 (self time): eval 10.6%, infer 8.2%, intern_join 5.1%, eval_node 4.4%, Olean_store.expr 3.9%, extend 3.4%, check_chain 3.1%, trim 3.1%, frame_at 2.4%, check_args 2.2%, apply_from 2.2%, alike 2.1%. Environment work together (extend, trim, frame_at, add_env, agree, dummy) is about 12%.

Kept: dummy (the placeholder value) is cached per session in register 30 instead of interned at every call (it was 1.1% self): instructions -0.3%. Tried and reverted: env_run 4, 6, 11, 15 (8 is the fewest instructions); a branch-free trim that reads every variable and masks the unread ones (+1.6% instructions).

## 2026-12-14 · Nbe2: runs keep their values side by side

A new push also writes its run's values (at most env_run = 8), innermost first, to the slot pool, and records where in its marks word (bits 6 and up; slot pool reserved at 2^25). lookup is then one comparison and one indexed read inside the run, or one read in the frame below it: no walk down the chain, which was among the worst mispredicting sites. Only new pushes pay, since pushes are interned. One domain, Nbe2 against Nbe, interleaved (tools/ab.sh, minimum and median of 7 and 5 runs): Init instructions 43.6G against 46.1G (-5.4%), cycles 14.36G against 14.57G minimum, 14.55G against 14.94G median; Std instructions 68.6G against 72.7G (-5.7%), cycles 22.79G against 23.51G minimum (-3.1%). Init, Std, Lean at eight domains: 0 errors.

Measuring on the busy Mac: tools/ab.sh interleaves the two evaluators and reports minimum and median cycles; background load only adds cycles, so minima resolve 1-2%. Single runs vary by about 6%.

## 2026-12-14 · Shared closed values: stage 1 in, bound measured

b746bc1: Nbe2 reserves its arenas at full size and never moves them (neutral at one domain, 25MB less resident memory). Then measured what sharing could win: Lean at eight domains executes only 9% more instructions than at one (108.5G against 99.4G) but takes 27% more cycles (50.6G against 39.7G). Most of the eight-domain overhead is contention for caches and memory, not repeated work, so a shared closed-value store is bounded at about 7% of the eight-domain kernel. Stages 2-4 of SHARED.md are not started.

## 2026-12-14 · Duplicated work across domains is mostly closed

Lean, Nbe2, one domain against eight: closed values 6.90M against 9.22M (+34%), open values 9.25M against 10.11M (+9%); unfoldings of closed values 1.97M against 2.61M (+32%), of open ones 1.01M against 1.11M (+10%). About three quarters of the values and 86% of the unfoldings that eight domains repeat are closed: they depend only on frozen store terms and a universe instantiation, so one domain could compute them for all. Closed values are 43% of all values on one domain too, and are rebuilt after each of 118 session resets. This is the case for a shared, append-only store of closed values with published unfoldings and weak head normal forms (monotone facts about the frozen store), with environments, locals and lossy caches staying per domain.

## 2026-12-14 · Nbe2: joined applications; shared checked terms measured

7b01314: Nbe2 interns an application of an application in place (head's arguments in the spine arena, new ones on the stack), copying only new values. Init one domain: cycles about -2% against Nbe.

Idea measured, not built: a store-wide, cross-domain table of closed terms already checked (per term, safety mode and universe scope), so a repeat could be inferred without checking. Probe at one domain: repeated closed inference misses 93k plus 24k beneath them on Init (about 3% of 3.6M misses), 145k plus 46k on Std (3% of 5.75M). Session caches already catch most repeats.

## 2026-12-14 · Two evaluators side by side

cb6925b: Kernel.Store_check is a functor over an EVALUATOR signature; LEANOX_EVAL=2 checks the store with lib/nbe2.ml, which starts as a copy of lib/nbe.ml. Redesign experiments go into nbe2 and are compared with the current kernel in one binary (instructions and cycles with LEANOX_LOAD_JOBS=1 /usr/bin/time -l). The export path (Kernel.run) still uses Nbe.

First experiment, reverted: value-table slots of two words (id and 30 hash bits the index does not use, as slean's SwissTable rejects slots by tag). Init: instructions +0.5%, cycles about +2%; collisions are already rare and the larger table costs cache.

## 2026-12-14 · Evaluation misses by kind

Std, one domain, eval_node calls by kind against slean's misses_by_kind: sort 1.99M against 49k, const 2.28M against 280k, app 19.6M against 17.8M, lam 4.42M against 3.18M, pi 2.00M against 1.35M, proj 484k against 336k. Closed sorts and constants missing the front table are rebuilt (level substitution and intern), where slean keeps an exact table for every closed term. Routing them through w.closed as well: instructions -0.4%, cycles slightly worse (the exact table's probes miss the processor cache), so reverted. bf72394 looks up bound application arguments in place, slean's inlined fast path: instructions -0.9%, no measurable time.

## 2026-12-14 · Hardware counters and mispredictions

Instruments' CPU Counters template, calibrated on small C programs (columns: useful, processing, delivery, discarded), splits the Init checking thread: LeanOx 4.79s against slean's 2.79s, with useful work +0.93s, mispredicted branches +0.60s, backend stalls +0.47s. The gap is not mainly memory latency (FASTER.md corrected).

Misprediction sampling from the command line: copy the template, change its embedded JSON to "countingMode":"discarded_sampling", record, export the pmi-sample table, and find the load offset as the one that puts sampled addresses on branch instructions (scripts were in the scratchpad: pmiagg.py). LeanOx mispredicts more than slean in evaluation (3,100 against 1,820 samples), applications (870 against 320), environments (900 against 390) and trim (370 against 145); less in inference.

Kept:
- 661f94c: eval drops an irrelevant substitution with a mask, not a branch (mispredictions -2%).
- d63e36a: application nodes keep their spine length in the third word (store.ml, olean_store.ml decode and assemble); eval_node walks a spine once. Instructions -1.2%, mispredictions -2%.

Remaining big sites are inherent tests (bound variable at the top of eval, env chain walk shared with slean, hash probe hit or miss). Wall-time checks were not conclusive: the desktop load average was 9.

## 2026-12-14 · Unboxed locals tested; scheduling and import discovery for many threads

Unboxed locals: each Ints load is followed by two tagging instructions (about 10% of the static instructions in the hot functions; an Int64_u probe of an env walk is 10 instructions per iteration against 12). Compiling with -disable-poll-insertion removes 4% of instructions on Lean but only about 0.6% of cycles, so the extra instructions hide behind memory stalls and an unboxed rewrite would be worth about 1%. Not done; details in FASTER.md.

Eight threads, Lean: summed per-declaration time grows from 11.4s at one domain to 15.5s at eight; spreading is within 12% of ideal. About 1.2x is repeated work (values +28%, unfoldings +31%): each worker rebuilds what its neighbours' runs built. Crowded (half-size) caches still win at eight (kernel 1.65s against 1.84s); smaller still is noise.

Kept:
- be31b7c: Olean.closure discovers imports from a shared queue (Mutex + Condition) instead of breadth-first levels; open 0.29s to 0.24s on ten domains. Order is still fixed afterwards from the roots.
- 6860bcf, 3f9c9c3: Parallel.init_near. Largest 512 declarations first from a common cursor, then one contiguous share of the order per domain, claimed in runs of 64 shrinking towards one as a share runs out (guided), helping other shares when done. At eight threads kernel time falls 5-8% (Lean 1.74s to about 1.62s, Std 1.29s to 1.21s, Init 0.84s to 0.80s), values -7%. Heavy ranking is one sort of packed integers.

Tried and dropped:
- Memory-mapping .olean files (Unix.map_file): open falls 0.3s at one domain but decode rises 0.55s (page faults cost more than the copy, and decode touches nearly every page).
- The decoder's per-file memo zeroing: 0.08s of 2.1s, left as is.
- Longer fixed runs (grain 256-4096): fewer values but worse balance; 4096 is clearly slower.
- Morrobay at 16 domains is too loaded by other jobs (load 9-18) to resolve 5%; plain shares once looked 18% slower on Lean there, which motivated guided claims, and did not reproduce.

## 2026-12-14 · Evaluations by kind against slean

Std, one domain, evaluations by term kind (ours, then slean with derived rules, then slean without: SLEAN_HOT=4000000000 in the target-stats2 build): const 27.1M / 26.8M / 28.6M, app 32.0M / 31.4M / 33.5M, lam 8.5M / 4.1M / 5.1M, pi 5.5M / 2.8M / 2.8M, sort 5.1M / 3.7M / 3.7M. Without derived rules slean unfolds 2.38M times (ours 2.49M), so they account for the unfold gap, not for the closures. Sampled call stacks: our extra lambdas are arguments evaluated in bodies after beta reduction; our extra Pis come from check_chain evaluating domains to check arguments and evaluating the type at shared prefixes (prefix_type). Disabling the prefix-type cache: instructions and time unchanged (99.6G vs 100.0-100.7G), so it was left in.

## 2026-12-14 · Inference caches keyed by mode

Commit "Keep inference results by mode instead of clearing them at each switch": `start` cleared the inference caches whenever a declaration's safety differed from the previous one's, 6,711 times on Lean.olean. The mode is now in the key (`ikey`: scope shifted left two, or the mode). About 1% fewer instructions. The test "safe mentions unsafe" changed safety marks under a live worker; it now uses a fresh worker for the marked store, keeping its point (memory from an unsafe declaration must not let a safe one through).

## 2026-12-14 · Open closures cached; instantiation cache not needed

Commit "Cache the values of open closures too": slean's eval_open cache answers for every kind; ours skipped lambdas and Pis, which were trimmed and looked up each time. Lean.olean, one domain: kernel 9.08-9.36s to 8.86-8.94s. Tried, reverted: slean's instantiation cache, (closure, argument) to result in front of apply and pi_apply: same instructions and cycles (100.6G, 32.0-32.5G). Morrobay at 575ad07: test=0, 0 errors on 1 and 16 domains. Comparison rerun (b43ab7e): one checking domain Init 4.73s vs 3.35s, Std 7.56s vs 5.53s, Lean 9.77s vs 7.89s; eight: 1.11s vs 1.07s, 1.68s vs 1.86s, 2.43s vs 2.71s.

## 2026-12-14 · Line-level comparison with slean's hot paths

Commit "Read whether an application or frame is open only when it is new": intern_app and frame_at read every argument's value record for its free-variable mark while hashing, though most lookups hit; slean's mk_spine reads the marks only in mk_spine_new. Lean.olean, one domain: kernel 9.14-9.18s to 8.85-9.14s.

Tried, reverted: environment table slots of two words (id and 30 hash bits, like hashbrown's control bytes) so mismatched candidates are skipped without reading their records: kernel 9.34-9.50s vs 8.77-9.10s; the doubled table costs more misses than it saves.

Current top lines on Std, one domain (samples): term node loads in eval/eval_node/infer (~1,140), value and environment table slots (~260), environment lookup chains (~70), caml_ba_fill from session resets (82, about 1%).

## 2026-12-14 · Cross-module term sharing, in parallel: not kept

Store layout first: over Lean.olean's 16.8M terms, 41% of child links point at most three terms away, but 40% point more than 256 away (shared subterms), so reordering cannot make children adjacent to all parents. slean holds 14.0M terms because it shares equal terms across modules.

Built (and reverted) a parallel sharing pass after assembly: levels and level lists canonical in one sequential pass (zero must stay level 0, which the kernel reads as zero), then each module's terms in decode order, children rewritten in place and the term entered in a table of 256 shards. What made it fast: a lookup without the lock (a stale read can only miss, so misses take the lock and look again), the shared bit written only when unset, the hash beside the id in each slot, and tables sized up front and filled in parallel. Without those, popular terms (`Nat`, `Eq`, `Prop`) sent every domain to the same shard and the same cache line. Final cost: 0.42s on 10 domains (1.6s on one).

Lean.olean: comparisons 5.38M to 4.80M, inferences 21.0M to 20.4M. One checking domain: load +0.5s, kernel -0.23s (9.32 to 9.10). Eight: kernel 1.63-1.66s to 1.73-1.83s, probably locality (canonical terms scattered across modules). Net loss on both.

## 2026-12-14 · Where the one-domain time goes, against slean

Time Profiler on Init.olean, one checking domain, both checkers; leaf samples (1 ms) on the checking thread grouped by operation. Export the time-profile table; rows refer back to earlier backtraces by `<tagged-backtrace ref=...>`, which must be resolved or most samples are lost; the binary's load address is in the export's `<binary load-addr=...>`.

| operation | slean | LeanOx |
|---|---|---|
| evaluation (eval, apply, application and value interning, extend) | ~1,010 | ~2,580 |
| inference (infer, argument checks, check_lam) | ~770 | ~890 |
| environments (trim, push, frames) | ~200 | ~430 |

We make fewer evaluation misses than slean (20.1M vs 23.1M on Std), so each evaluation costs about 2.5x. Within `eval`, most self time is on the first load of a term's node from the store (`ldursw` of `node w t 0`) and on the target of the kind test's branch: cache misses into the term store and branch mispredictions. Tried, no gain, reverted: dispatching eval_node with a `match` (a jump table) and a mask test for computed kinds; touching every argument's node during the spine walk so the misses overlap. flambda2's prefetch builtins are not recognised on arm64. A C stub (`__builtin_prefetch`, noalloc, untagged index) prefetching each argument's node during the spine walk: no gain either (Init kernel 4.57-4.83s vs 4.52-4.74s).

## 2026-12-14 · Diffing comparisons against slean

Commit "Trim closures over wide scopes too". Method: per-declaration times from both checkers (LEANOX_SLOWEST; slean's target-slowest build with SLEAN_SLOWEST and --stats), ranked by ratio; for an outlier, both checkers print the heads of every comparison that misses the cache (LEANOX_TRACE=1; slean's target-stats2 build, SLEAN_TRACE=1 with SLEAN_ONLY and SLEAN_HOT, source reverted), and the two lists are aligned. On Std.Iter.toList_intermediateZip_of_finite, ours asked 47,067 distinct comparisons against slean's 12,066, uniformly over every head: closures whose term reaches past the store's 30-variable support mask kept their whole environment, so equal closures were distinct values. wide_support now gives an exact 60-variable mask. That declaration: 11,864 comparison misses, fewer than slean. Library-wide the effect is small (wide scopes are rare).

Checked and not the gap:
- An exact (term, environment) to type table behind the inference cache, as slean's infer_memo: inference misses 5.96M to 5.84M on Std, 3% more instructions on Lean. Reverted.
- Derived rules: with SLEAN_HOT=4000000000, slean's comparison counts on the outlier are unchanged.
- Remaining outliers (size_glue, balanced_singleL, the UTF-8 lemmas) do about slean's work in isolation; their full-run ratios come from cache warmth.

- Inference misses traced by kind and head over all of Init in both checkers (3.73M vs 3.42M): the excess is mostly closed terms (constants 281k vs 162k, closed applications 160k vs 94k). An exact table of closed terms' types: no change in kernel time. Reverted.

Std, one domain, library-wide: comparison misses 2.41M vs slean 2.51M, evaluation misses 20.1M vs 23.1M, inference misses 5.96M vs 5.36M, values made 12.6M vs 10.2M, environments made 15.6M vs 12.2M (nearly all by push). So the work is at most a few tenths of a second apart; the rest of the one-domain gap is per-operation cost.

## 2026-12-14 · Fixed arenas do not help

Commits since the last entry: "Load .olean files on every core; -j sets the checking domains" (slean's -j sets only its checking threads; its loader decodes with rayon on every core; LEANOX_LOAD_JOBS overrides ours) and the rerun chart: one checking domain Init 4.67s vs slean 3.44s, Std 7.84s vs 5.73s, Lean 9.86s vs 7.83s; eight: 1.10s vs 1.09s, 1.74s vs 1.94s, 2.43s vs 2.71s.

The test for the proposed rewrite of the evaluator around fixed-capacity arenas: worker arrays made immutable and preallocated (growth turned into a failure), first over Bigarrays, then with Ints as `int32_u array` so an access is one load from a pointer the compiler can keep. Lean.olean, one checking domain, kernel phase: 9.3-9.5s before, 9.7s immutable, 9.5-9.6s both. No gain: the cost is not the loads that reach the arrays. Reverted.

## 2026-12-14 · Inductive blocks in the evaluation kernel

Commits "Check inductive types and constructors with the evaluation kernel", "Check the recursors of non-nested blocks ...", "Check nested blocks' recursors ...", "Check recursors nested under a binder too". Nbe.check_inductive and Nbe.check_recursors (see ARCHITECTURE.md, Recursors) replace Inductive.check and Recursor.generate on the .olean path: no recursor is generated, each declared one is walked and compared up to definitional equality. Only the four quotient signatures still use type_checker.ml there. `make arena-store` runs the Arena suites through the flat store (LEANOX_STORE=1): 223 exports, 0 failures. A probe that rejects every recursor there fails 72 tests, so the path is exercised.

Lean.olean, one domain: 105.0G to about 101.5G instructions; inductive blocks and quotients 0.46s to 0.12s.

Quiet machine, interleaved, totals (load + kernel): Init 1T 5.47s vs slean 3.39s, 8T 1.07s vs 1.09s; Std 8.96s vs 5.59s, 1.67s vs 1.88s; Lean 13.30s vs 8.53s, 2.39s vs 2.68s. Kernel phase alone on one domain is still about 1.5x slean.

## 2026-12-14 · The gap is uniform per operation

Per declaration against slean on all of Lean, one domain (LEANOX_SLOWEST=300000, now in microseconds; slean needs a temporary SLEAN_SLOWEST in slean-kcheck/src/olean_check.rs, where the count is fixed at 10): the ratio is about 1.5x at every size, from declarations under 10 µs (0.85s vs 0.46s over 131k) to those over 10 ms (0.90s vs 0.54s). There is no time outside declarations (scheduling wall 10.03s, summed 9.96s). Inductive blocks are faster here (our old path 0.42s, slean's reference checker 0.73s), so porting recursors to Nbe is for the architecture, not the gap.

Line-level profile: `xcrun xctrace record --template 'Time Profiler' --launch -- main.exe ...`, export the time-profile table, take each backtrace's first frame, and symbolise with `atos -l` (slide = return address in _main at the stack bottom - 0x10 - nm _main). A quarter of samples are on Ints.get loads spread over eval, infer and the environment code: no single hotspot.

Tried and dropped: value memo words in an array apart from the value records (as slean keeps them; records 16 bytes instead of 32): no change in instructions or cycles. immutable record fields (flambda2 then reuses the field load but still reloads the Bigarray data pointer), evaluation/inference caches at 2^14/2^13 and 2^18/2^17 (no clear change), flambda2 inlining limits.

## 2026-12-14 · Same work as slean, more instructions per operation

Commit "Inline environment lookup and push, value interning and table lookup": Lean.olean on one domain 108.5G to 105.4G instructions.

Operation counts, settled: run cold, one declaration at a time (LEANOX_ONLY / a temporary SLEAN_ONLY filter in slean's nbe/decl.rs `check`), the 1,541 ordinary Init.Prelude declarations take 18,965 inference misses here and 18,937 in slean. The whole-library excess (9.3M vs 7.4M on Lean) is recursor rules, which slean checks in its reference checker (ref_ns 0.73s on Lean, outside its counters), and unsafe declarations. slean's derived rules explain its fewer unfoldings (2.9M without them, ours 3.0M) but not its time (7.12s without them). So the one-thread gap is instructions per operation: 105G vs 76.5G, and a lower IPC.

About 17% of the instructions in eval, infer, intern_app, push and lookup are integer tagging or the load of a Bigarray's data pointer. Tried: Ints as OxCaml `int32_u array` (elements inline, no barrier; `%makearray_dynamic_uninit`, memset through `%identity` to Bytes). It loses: +3% instructions and +700 MB, because the arrays move onto the OCaml heap. Reverted.

The old checker on the .olean path: 0.42s of 11.9s on Lean, one domain (recursors 0.33s, spread over ~3,000, largest Cutsat.EqCnstr.rec 46ms).

## 2026-12-14 · Loader and counters

Commits: "Read an .olean file in one read of its known size", "Find a declaration's constants without a table per declaration" (loading Lean.olean on one domain 26.5G to 23.7G instructions), "Count operations only under LEANOX_STATS, and meet past forms in lazy delta" (counters were 1.7% of instructions; met_past as in slean). Lean.olean on one domain: 112.3G to 108.4G instructions (slean 76.5G).

Morrobay at 23c50c4 (x86, 16 domains): build, test=0; Init 1.63s, Std 2.32s, Lean 3.31s; 0 errors.

Where the remaining one-thread gap is, by module closure against slean's counters: up to Init.Omega we make fewer values than slean. From Init.Data.UInt.Lemmas on (bitvector and omega-generated proofs) we unfold 60% more (845k vs 526k) and make a third more values. The heaviest of those, Array.extract_append._proof_1_1, takes 2.7x slean's time with comparable counts (111k values vs 97k, 31k unfolds vs 27k), so it is cost per operation: the time is spread over intern_app, eval, push and lookup. Per-declaration slean counters: a temporary SLEAN_ONLY=NAME filter in nbe/decl.rs `check` (reverted; target-stats binary has it).

Tried and dropped: mapping the .olean files (decoding got slower: the reads move into decode), a per-domain decoder memo cleared by a list of written words (no gain), 64-byte environment records, -unsafe (1%).

## 2026-12-14 · Faster than slean on eight threads for Std and Lean

Through commit "Compare closures as terms first, and reuse types across deep environments". tools/bench_compare.py (median of three interleaved runs, M1 Max): eight threads Init 1.18s vs slean 1.16s, Std 1.78s vs 1.86s, Lean 2.60s vs 2.69s; one thread 6.05s, 9.45s, 13.05s vs 3.53s, 5.67s, 7.84s; stock leanchecker 42s, 68s, 87s. The chart is bench/compare.png. vjeux's harness for his chart is not public; this one recreates it.

Found on the heaviest declarations, by counting against slean's counters (`SLEAN_NBE_STATS=1 slean-kcheck ... --modules=MODULE`):
- goCache_Inv_of_Inv._mutual: equal closures over different terms (one type at two binder depths). Fixed by `alike`. 0.82s to 0.35s (slean 0.19s).
- fromUTF8Lossy_surrogate_append._proof_1_10: 3x slean's unfoldings, a decide-style proof over Bool/Decidable/UInt32 matchers. Probably slean's derived rules (nbe/derive.rs), which are worth 4% overall to slean; not ported.

Tried and dropped (each measured on instructions): an exact inference memo, a union of equal values to pick shared variables, structural sharing of equal terms at load, environment records padded to 64 bytes.

Next:
1. One thread is still 1.7x slean, and that is cost per operation (see ARCHITECTURE.md).
2. Port Recursor.generate so type_checker.ml leaves the .olean path.
3. Parallelism inside the largest declarations for more than eight cores.
4. The slean front end does not link here (missing Std runtime symbols), so section 2 of the chart has no slean bars.

make test and make arena (223, 0 failures) pass on this tree. Morrobay last ran at fcea7cb.

No jobs active. Alpha unchanged.

## 2026-12-13 · Same declarations as slean, a soundness fix, where the time goes

Through commit "Check unsafe, partial and module-internal declarations". We now check every constant of every module, as slean does: Lean.olean is 212,552 declarations (was 175,539), zero errors. On that set, eight domains on the M1 Max: Init 1.18s against slean's 1.10s, Std 1.99s against 1.91s, Lean 2.86s against 2.71s. One domain: 6.2s, 10.9s, 14.9s against 3.7s, 5.8s, 7.9s. make test and make arena (223, 0 failures) pass.

Soundness fix (commit "Refuse a forward reference even when the term's type is remembered"): the test that a constant is declared earlier ran only on an inference cache miss, and a worker's cache outlives a declaration. Kernel.run's ascending order per domain hid it. Stores built from exports now carry `latest` and Nbe.closed tests against it; test/test.ml has the case, which fails without the fix. The safety rule has the same shape and is handled by clearing the inference caches when the mode changes; test/test.ml covers that too.

Also since the entry below: evaluation remembers every node and keeps closed terms exactly (slean's policy, 1.5% fewer instructions).

The one-domain gap is cost per operation, measured: slean with derived rules off does the same operations within 10 to 15% and retires a third fewer instructions. See ARCHITECTURE.md.

Next:
1. The kernel on eight domains is 2.0s against slean's 1.1s; the loader is 0.8s against 1.6s. Ideas not yet tried for the kernel: unboxed `int32#` locals and `[@zero_alloc]` checks to find hidden boxing, a profile of the generated code for eval, push, intern and lookup (half of all samples).
2. Port Recursor.generate so type_checker.ml and the bridge leave the .olean path (0.36s of 11.7s on Lean, and unsafe inductive types).
3. Parallel checking inside the largest declaration for more than eight cores.
4. The loader's dependency walk revisits terms shared between declarations (10% of loading).

Not re-run on this tree: Morrobay, test/eval_command.py --oracle, test/ir_eval.py, the Arena perf suite, the core exports through Kernel.run.

No jobs active. Alpha unchanged.

## 2026-12-13 · Level with slean on eight domains for Init, Std and Lean

Through commit "Decode into 32-bit buffers off the heap". Eight domains, total wall time against slean-kcheck on the same M1 Max: Init 1.13s and 1.14s, Std 1.87s and 1.89s, Lean 2.67s and 2.97s. One domain: 6.9s, 10.9s, 13.9s against 3.6s, 5.7s, 8.1s. Zero errors, make test and make arena (223, 0 failures) pass.

Since the entry below:
- An open application's type is reused where the environment agrees on what it reads (inference misses 10.6M to 8.1M on Lean).
- Recursor types and computation rules are checked by Nbe.check_recursor. The substitution checker still regenerates recursors (Recursor.validate) and checks inductive types and constructors: 0.36s of 10.7s on Lean.
- ARM memory barriers: OCaml 5 emits `dmb ishld` before each store to a heap word, a mutable field, or a word-sized Bigarray cell, and none before a 32-bit Bigarray store. Worker counters, the argument stack and the loader's buffers moved to Ints.t. About 4% fewer instructions in the kernel, 14% off loading. This does not matter on x86 (Morrobay).
- Measured and dropped: slean's derived rules (2 to 4% in slean itself).

Next:
1. Barrier removal is done where it pays. Moving the level, level-list, substitution and local pools off the heap as well changed nothing measurable, and the kernel part of the earlier move is worth little time on one domain (4% of instructions); the loader's 14% is real.
2. Port Recursor.generate to values or give Nbe a per-worker term overlay, so type_checker.ml and the bridge leave the .olean path. Then `[@@@zero_alloc all]` on nbe.ml.
3. One domain is still 1.7x slean. This is cost per operation: slean with derived rules off does the same number of operations as we do within 10 to 15% and retires a third fewer instructions (ARCHITECTURE.md has the counts). Porting more of its rules will not close it. Evaluation now uses slean's memo policy (every node, closed terms exactly).
4. The loader's dependency walk (`dependencies`, 10% of loading) revisits terms shared between declarations.
5. Parallel checking inside the largest declaration for more than eight cores. Unsafe and partial constants are still skipped.

Not re-run on this tree: Morrobay, test/eval_command.py --oracle, test/ir_eval.py, the Arena perf suite, the core exports through Kernel.run.

No jobs active. Alpha unchanged.

## 2026-12-13 · Parity with slean on Lean.olean at eight domains

Through commit "Keep a value and what is known about it in one eight-word record". Lean.olean on eight domains: 2.90s against slean-kcheck's 2.88s. Std 2.16s against 1.81s, Init 1.29s against 1.11s. One domain: 15.0s, 11.3s and 6.4s against 8.2s, 5.9s and 3.6s. Zero errors everywhere, make test and make arena (223, 0 failures) pass here, build, tests and all three libraries pass on Morrobay. ARCHITECTURE.md has the full table.

Since the last entry: expressions are decoded in place (loader allocation 323M to 115M words), environments are runs of at most eight pushes over complete frames, binder chains are walked when two closures are compared, values and their memo words are one record, workers on more than two domains use smaller tables, LEANOX_ONLY=NAME checks one declaration.

What the measurements say about the rest:
- The kernel on eight domains is 2.0s against slean's 1.14s, and the loader 0.9s against 1.74s. Further gain has to come from the kernel.
- Footprint per worker matters more than instruction count on many domains. Smaller tables retire 4% more instructions and run 8% faster.
- On single heavy declarations we were 4 to 6 times slower than slean with similar operation counts. Deep environments were part of it (fixed). The rest is not yet explained: compare LEANOX_ONLY=NAME LEANOX_STATS=1 with slean's --modules=MODULE and SLEAN_NBE_STATS=1 on Init.Data.String.Lemmas.Pattern.String.ForwardSearcher (isValidSearchFrom_toList, about 100ms here and 25ms there).

Next, by expected gain:
1. Inference in slean has an infer-only mode that skips argument checks, used to instantiate the type of a lambda. We evaluate the lambda's body instead (pi_apply on vpit). Port it.
2. Derived rules for hot matchers and casesOn (slean nbe/derive.rs).
3. Port inductive and quotient checking to Nbe, then `[@@@zero_alloc all]` on nbe.ml. The bridge is the only allocation left in the check path.
4. Parallel checking inside the largest declaration, for machines with more than eight cores (it is 0.7 to 1.0s here and bounds the 16-domain run).
5. Unsafe and partial constants are still skipped. slean checks them.

Not re-run on this tree: test/eval_command.py --oracle, test/ir_eval.py, the Arena perf suite and the three core exports through Kernel.run.

No jobs active. Alpha unchanged.

## 2026-12-13 · Kernel within 1.15x of slean on eight domains, 2x on one

Commits 2f70522, 403b427, 58ebc7e and the check_lam commit after it. Lean.olean: 16.1s on one domain, 3.16s on eight (slean-kcheck 7.9s and 2.75s). Init: 6.9s and 1.34s (slean 3.6s and 1.15s). Zero errors, make test passes, make arena 223 exports and 0 failures. ARCHITECTURE.md, The evaluation kernel, has the table, the list of work-skipping rules, operation counts beside slean's, and what was tried and dropped.

How to compare with slean count for count: LEANOX_STATS=1 on our side. On theirs, `cargo build --release -p slean-kcheck --features slean-kernel/nbe-stats --target-dir target-stats` in _ref/slean (already built), then SLEAN_NBE_STATS=1 target-stats/release/slean-kcheck check --olean --roots=Lean -j 1 --stats "$(lean --print-libdir)". `--roots=Init.Prelude` gives a 2,300-declaration case that is quick to compare.

Findings that should steer the next step:
- Evaluation misses now equal slean's. The 1.8x in instructions on one domain is mostly cost per operation, not extra operations.
- The largest declaration (Std.Tactic.BVDecide.BVExpr.bitblast.goCache_Inv_of_Inv._mutual, about 1s) is the floor on many domains. No checker on the Arena parallelises inside a declaration.
- Inductive blocks and quotients take 1.1s of 12s on one domain through type_checker.ml and Store_bridge, and they are the only heap allocation left in the check path (150M words on Lean).
- A survey of OxCaml features and the checker literature found no better term representation. Unboxed int32 arrays are no faster than Bigarray here, arrays of unboxed records are not packed, SIMD is x86 only. `[@zero_alloc]` and unboxed tuple returns are the useful parts. The Arena's fastest checkers are in Julia and Common Lisp, about 2.6s for Init.

Next, by expected gain:
1. Check the arguments of one application in parallel for the heaviest declarations (fork-join, per-domain workers, results are verdicts only).
2. Port inductive and quotient checking to Nbe, then put `[@@@zero_alloc all]` on nbe.ml.
3. Rules still missing from slean's list: derived rules for hot matchers and casesOn (nbe/derive.rs), infer-only instantiation of a lambda's type (we evaluate the body), a recorded domain value on Pi values, the "met past" check in lazy delta, eagerReduce.
4. The loader on one domain is 3.9s against slean's 1.9s: Compact.locate allocates a record per object (323M words).
5. Unsafe and partial constants are still skipped. slean checks them.

Not re-run on this tree: test/eval_command.py --oracle, test/ir_eval.py, Morrobay, the Arena perf suite and the three core exports through Kernel.run (which still builds the store sequentially with Store.of_env).

No jobs active. Alpha unchanged.

## 2026-12-13 · Direct .olean loader, flat spines, Arena on the evaluation kernel

leanox check FILE.olean now decodes modules straight into the flat store (lib/olean_store.ml) and never builds the Term graph. Inductive blocks and quotients still go to type_checker.ml through lib/store_bridge.ml, which converts a declaration to terms when Env.find first asks for it (new Env.fallback field). Kernel.run_store drives it. Explicit roots, --oracle and LEANOX_KERNEL=subst use the old loader and Kernel.run. Application values are flat spines and a spine is checked in one walk of the head type's Pi chain.

Lean.olean here: 22.0s total on one domain and 5.2s on ten, from 117.7s and 23.2s this morning. slean-kcheck on this Mac: 7.9s and 2.8s. Init: 9.0s and 1.9s against slean's 3.6s and 1.2s. All 175,539 and 59,979 declarations accepted, counts identical to the old path. Morrobay, 16 domains: Lean in 6.2s, zero errors; release runtest passes there and here. make arena: 223 exports, 0 failures. See the table in ARCHITECTURE.md under The evaluation kernel.

Not re-run on this tree: test/eval_command.py --oracle and test/ir_eval.py (they do not touch the changed paths except Env.find's fallback). The Arena perf suite and the three core exports (init, std, cedar ndjson) have not been run with the new kernel. Kernel.run on an Env (ndjson and native paths) still builds the store sequentially with Store.of_env.

Next for parity with slean, by expected gain:
1. Worker interference: summed kernel time is 17.6s on one domain and 31.3s on ten for Lean. Find out how much is the two efficiency cores, how much is stop-the-world minor collections (Store_bridge, Zarith and closures in reduce_rec allocate), and how much is memory bandwidth.
2. Derived rules for hot matchers and casesOn (slean nbe/derive.rs), then relevant-argument masks in conversion, then namespace-order scheduling.
3. Port inductive and quotient checking to Nbe so type_checker.ml is the elaborator's checker only.
4. A decoder that avoids Compact.locate's record per object, and environments as frames so lookup is not a list walk.
5. Unsafe and partial constants are still skipped. slean checks them.

No jobs active. Alpha unchanged.

## 2026-12-13 · Evaluation kernel

lib/nbe.ml is a new kernel that evaluates terms to hash-consed values instead of substituting, after slean's nbe kernel. lib/store.ml flattens the environment into off-heap 32-bit arrays. See ARCHITECTURE.md under The evaluation kernel for the design and the measurement table. Kernel.run sends definitions, theorems, opaque constants and axioms to it. Inductive blocks and quotients still use type_checker.ml. LEANOX_KERNEL=subst restores the old path. LEANOX_SLOWEST=N prints the N slowest declarations.

It accepts all 59,979 declarations of Init and all 175,539 of Lean.olean with zero errors, on one and ten domains locally. An earlier build of it (before the 32-bit arrays) did the same on Morrobay on 1 and 16 domains. Release runtest passes locally with it. Lean.olean on one domain went from 117.7s to 36.4s total here, and on ten domains from 23.2s to 13.4s. Init on one domain: 62.4s to 15.7s.

slean-kcheck built locally (cargo build --release -p slean-kcheck in _ref/slean; the full slean binary fails to link here). It checks Init in 3.0s on one thread and 0.48s on eight, plus 0.6s to load. So we are still about 3.5x slower in the kernel on one domain and far slower to load. The user's goal is parity.

Next, in order of expected gain:
1. Decode .olean straight into the store, in parallel, with no Term.t graph. The old load is 5s for Init on one domain and Store.of_env adds about 2s, sequentially. This needs inductive and quotient checking ported to Nbe first, or a way to give type_checker.ml only the declarations an inductive block needs.
2. Walk the Pi chain of a function type in infer for a whole application spine instead of a closure per argument (slean DEC-6).
3. Derived rules for hot matchers and casesOn (slean nbe/derive.rs), and its relevant-argument masks in conversion.
4. Not yet done from Lean's rules: the same-head argument comparison is not remembered as a failure separately, and eagerReduce is not special-cased.
5. The oracle tests (eval_command.py --oracle, ir_eval.py) and the Morrobay run have not been repeated on the final tree of this commit.

lib/term.ml also changed: scratch terms are interned in an open-addressing array instead of Hashtbl (substitution kernel 57s to 50s on Init), and Term.recycle exists but is unused. No jobs active. Alpha unchanged.

## 2026-12-13 · Scalar layout in the bridge, and the slean speed gap

abaa59a makes the #eval bridge build and read constructor objects in Lean's layout: usize fields, then scalars by decreasing size, enumerations in the smallest word. Types with computed fields (Name, Expr) go through their compiled _override constructors, and proofs in results become fresh locals. Runtest and both oracle tests passed on both Macs. The Morrobay batch probe now accepts 12 of 452 slean fixtures (was 5) and "unsupported or stuck result" fell from 74 to 60. Eight of the twelve were diffed against standard Lean locally and are identical. Not yet diffed: derived_expr_repr, derived_module_setup_json, derived_repr_containers, name_hash_set_filter.

The user's goal now adds: kernel performance on par with slean. A published chart (Apple M4, direct .olean checking, alpha.1) has slean at 5.4s/3.0s for Init on 1/8 threads against our 67s/32.5s, and 12.7s/8.7s for Lean against our 132s/58s. Measured here at a2c7790 on this Mac: Init 62s on one domain, 13s on ten; Lean 118s on one, 23s on ten. A sample of the one-domain Init run puts about half the time in the GC and in Hashtbl growth for the scratch interning table. LEANOX_SLOWEST=N on check prints the N slowest declarations; Init has no dominant ones (top 30 are 15%), so the cost is spread across everything.

In progress, uncommitted: lib/term.ml interns scratch terms in an open-addressing array (Init one domain 57s → 50s kernel) and has Term.recycle to reuse one arena per worker, not yet used. Next: read how slean's kernel gets its speed, reuse arenas and memo tables across declarations, and cut allocation in rewrite and the memo tables. No jobs active. Alpha unchanged.

## 2026-12-13 · Compiled code in native #eval

Native #eval now falls back to compiled library code when kernel reduction sticks. lib/ir_bridge.ml converts closed terms of first-order data to runtime values and back, passes functions as closures that reduce in the kernel, and carries values without a kernel form as handles. Format results print through the compiled Format.pretty, and undisplayable values are retried through repr and toString. See ARCHITECTURE.md under Compiled code in native #eval. Proof checkers never get the hook. The Nat-only Ir_nat prototype, its tool and test are removed.

elab/derived_from_ir.lean, blocked at line 17 since the start of this work, prints the same 30 lines as Lean 4.36.0. The installed-library batch probe on Morrobay with 16 domains gave 447 diagnostics and five accepts in 384s. All five print exactly what standard Lean prints: elab/derived_dec_eq_ord, elab/derived_eliminators, elab/derived_from_ir, env/finish_line_constants and meta/monad_simp_have. Release runtest, test/ir_eval.py and test/eval_command.py --oracle passed on both Macs before the prototype was removed, and runtest and both oracle tests passed locally afterwards.

Instance resolution no longer sees through a type synonym written with def. This fixed Repr Nat resolving to the instance for Lean.SubExpr.Pos. It is an approximation: decode reducibilityCore from imports and use real reducibility instead.

Open in the bridge: constructors with packed scalar fields, handles for results of ordinary definitions, modules whose IR is stored in the .olean, and linking only the modules a call needs instead of the whole import closure (about 1.1s for import Lean). The proper design is still to lower the #eval term to IR and run it whole. Next triage the 447 probe diagnostics by first blocker now that evaluation reaches further. No slean timing comparison yet. No jobs active. Alpha unchanged.

## 2026-12-13 · General IR evaluator matching standard Lean

lib/ir_eval.ml, ir_value.ml and ir_runtime.ml run decoded Lean IR with constructors, scalar fields, closures, join points, references, thunks, floats and byte arrays. test/ir_eval.py passed on both Macs. It compares 48 calls into test/data/ir/Probe.lean with standard Lean byte for byte on one and eight domains. Release runtest, ir_nat_test and the census also passed on both. See ARCHITECTURE.md under Running Lean IR for the design, commands and timings.

A machine resolves each function once and runs tail calls in constant stack. Arrays are persistent with in-place update on linear use. Strings and byte arrays still copy. Externs without an OxCaml definition fall back to Lean code exported under the same C symbol. The census reports 353 externs covered natively or by family, 66 by exported Lean code and 610 open. Family coverage is by name prefix, so an unimplemented operation in a covered family fails when called.

Lean.JsonNumber.lt runs correctly in the evaluator, but native #eval does not use it yet, so derived_from_ir.lean still stops at line 17. Next lower the #eval term to IR, run it in a machine and print through the compiled Repr or ToString instance, as Lean does. Then work down the open extern list: pointer identity, Lean.Expr and Level operations from our own kernel, Task and Promise on domains, IO. Persistent strings are the next data structure. No comparison with slean's interpreter has been measured. No jobs active. Alpha unchanged.

## 2026-12-13 · IR in native #eval and a decoder for the whole library

d724c39 lets native #eval run partial functions with Nat arguments and result from the IR companion of the compiled import that declares them. Only the renderer's checker carries the hook. Kernel and proof checkers never set it, and a theorem using rfl on such a call is still rejected. Ir_nat now requires a matching safe declaration in the defining module. test/eval_command.py --oracle matched standard Lean on a Lake-built module and covers budget exhaustion and a non-Nat signature.

The follow-up commit adds lib/ir.ml, a strict decoder for all of Lean 4.36 IR, and tools/ir_census.exe. All 2,588 installed companions decode with 419,741 function bodies. The only functions called without a body are the 1,029 extern declarations. See ARCHITECTURE.md. Ir_nat is now a client of Ir.

Release runtest passed on both Macs. Lean.olean replayed on Morrobay at d724c39 with 16 domains (175,539 declarations, zero errors, four axioms, 23.9s). derived_from_ir.lean still stops at line 17. It now gets past countDigits.loop and sticks in JsonNumber.normalize, whose for loop has no kernel reduction (Classical.propDecidable).

Next build a general IR evaluator on Ir with objects, closures, join points and boxed scalars, then the externs in census order. Evaluate #eval by compiling the term and running it, as Lean does, instead of reducing in the kernel. Run domains from the start with immutable decoded modules. Compare design and speed with slean's slean-ir and slean-compiler-ir crates.

Morrobay (ssh morrobay, x86_64) now has Lean 4.36.0 and Yojson in the 5.4.0+ox switch. Put /usr/local/bin and ~/.elan/bin on PATH there. Stage trees under ~/.cache/leanox-ZLz3dWw9. No jobs active. Alpha unchanged.

## 2026-12-13 · Executable IR for scalar Nat functions

0b41de5 passed release runtest and test/ir_nat_test.exe with the installed Lean prefix. Both countDigits and countDigits.loop ran directly from Basic.ir at 27 boundary inputs each. Fuel exhaustion checked. See ARCHITECTURE.md for the command. This is a standalone prototype for trusted scalar functions only. Next bind companions to their defining modules and validate erased Nat call conventions before integrating with #eval. Never enable IR during proof checking. derived_from_ir.lean still blocked at line 17. No jobs active. Alpha unchanged.

## 2026-12-13 · Stuck evaluation diagnostics

The unchanged derived_from_ir fixture reached the private partial Lean.JsonNumber.countDigits.loop when comparing numeric request IDs. The new #eval diagnostic lists up to four opaque constants or axioms observed during reduction. Release runtest and eval_command.py --oracle passed. The fixture remains unsupported. Next investigate loading executable Lean IR for partial workers outside kernel reduction. Do not use logical fallback bodies for runtime externs. No jobs remain. Alpha unchanged.

## 2026-12-13 · Derived comparisons

2823d10 passed release runtest and test/eval_command.py --oracle on one and four domains. The unchanged elab/derived_dec_eq_ord.lean accepted on four domains with installed Lean imports (179375 declarations, four axioms). All 17 lines matched standard Lean exactly. See README. No full batch rerun after this change. elab/derived_from_ir.lean now stops on line 17 comparing numeric JsonRpc.RequestID values. Next trace the stuck computation and continue with Repr. No active jobs. Published alpha unchanged.

## 2026-12-13 · Both known Verso false accepts corrected

fd3c4f0 passed release runtest and test/verso.py with --oracle. Inline lean roles participate in dependency scheduling and are checked even after incremental reuse. First error positions match Lean 4.36.0 at 12:36 and 8:36 for the two unchanged doc file map fixtures. Full Verso parsing, multiple errors and general term spans remain open.

Default probe 452 diagnostics. Installed-library batch 451 diagnostics, one acceptance (meta/monad_simp_have.lean). Only the two Verso first lines changed from the preceding batch. Diagnostic counts do not establish correctness. Next focus on actual Repr rendering and expected-type propagation in MetaM. No jobs remain. Published alpha unchanged.

## 2026-12-13 · Batch probe with installed Lean imports

ef7c879 passed release runtest and test/probe_batch.py against the release batch and main executables. The probe revalidated paths and exact bytes and reused imports 141 times across 452 slean files. Before and after caching the first binary view following Init, all statuses and first diagnostics agreed. Median time on reuse was 0.906s and 0.720s in overlapping runs, unsuitable for a speedup claim.

With -I pointing to the Lean 4.36.0 library, 449 diagnostics and three accepts. Standard Lean accepted meta/monad_simp_have.lean independently. Both Verso files remain false accepts. The original no-import baseline is separate. See README for commands. Next tackle unsupported result rendering and expected-type propagation in MetaM. All jobs ended. Alpha unchanged.

## 2026-12-13 · Anonymous examples and trivial

564211b passed release runtest and test/eval_command.py --oracle with the release executable. One and four domains produced the same export as an empty file for ten valid examples. False proofs and public signatures using a private type failed. Standard Lean imported the generated ModExamples module and its module tables contained no temporary example names.

The default probe still reports 450 diagnostics and two Verso reference rejections. The 29 fixtures previously reporting errors at example reached further diagnostics, including five missing Lean imports. Prioritize shared imported environments, tactic syntax and MetaM. No jobs remain. Alpha unchanged.

## 2026-12-13 · Native pure #eval and slean output

e9a49f9 passed dune runtest --profile release and python3 test/eval_command.py _build/default/bin/main.exe --oracle. The entry module emits ordered results after checking. Temporary declarations are checked in their dependency layer and discarded. The data renderer uses whnf and host word size for the evaluation of USize. No kernel change. General Repr, IO, MetaM and nested formatting remain incomplete.

sh tools/check_big_nat.sh matched all stdout bytes on the unchanged compiler/big_nat_literals.lean from the pinned slean checkout on one and four domains. This uses a generated expanded Init environment with 1582 declarations including fixture code and two axioms. Keep it distinct from the default probe.

The unchanged default probe with --oracle still gives 450 diagnostics and two reference rejections. 139 of the original 257 #eval first blockers now report missing Lean. Supplying -I "$(lean --print-prefix)/lib/lean" for meta/whnf_nat_value.lean got past import and show syntax, then reported an expected type is required at line 8. Next prioritize imported environment reuse across probes, metaprogram elaboration, diagnostic matching and further external Arena suites. No jobs active. Alpha unchanged.

## 2026-12-13 · Cedar passes at default fuel

8739c58 cleared all four failures by comparing arithmetic arguments early and exposing matching heads through definition and let reduction. No new primitive or budget change. Standard Lean and the binary checker accepted the balancedResidue regression in test/data/Imported.lean. Before reducing outer lets in the comparison, this regression exhausted fuel.

Release tests and test/olean.sh passed. All 272 prior Arena cases passed plus the pinned Cedar export. Cedar.olean passed with 151772 declarations and 13 axioms. Lean.olean passed with 175539 declarations and four axioms. Both used four domains. README has the Cedar commands. Runs overlapped, so do not use their timings as speedups.

Next work includes #eval and diagnostic comparisons from the slean probe, then larger external suites. All local runs ended. Alpha unchanged.

## 2026-12-13 · Cedar and slean baseline

95a8d4c added tools/probe_slean.py (see README). Both modes saw 450 diagnostics in 452 files. The oracle rejected both native accepts for errors inside Verso docs. Prioritize real #eval support and diagnostic comparisons. The 223 small Arena cases passed with the default budget and with the new explicit --fuel 5000000 option.

Built Cedar at 326d93c24490c90607a3e257318e9c6a049c8116 with Lean 4.36.0 in cedar-lean via lake build +Cedar:olean and lake env leanexport Cedar. The full Arena cedar export failed at default fuel. Both formats at 5M steps per declaration and four domains reported 151772 declarations, 13 axioms and four exhausted budgets, identical to the default binary failures. These are computeBodyValueD_of_extracts, parseDuration?_eq_duration?_of_wf, BitVec.sdiv_pos_lt_INT64_MAX and its _proof_1_10. No Cedar pass. Next isolate these declarations and trace reduction before tuning fuel. A short sample showed stack scanning and term construction. Reproduce with python3 tools/arena.py _ref/arena _build/default/bin/main.exe --suite cedar -j 4 after placing the export in _ref/arena/_build/tests/cedar.ndjson. All runs ended. Alpha unchanged.

## 2026-12-13 · Native proof collection complete

1c5853e passed release tests and make -j 2 native-proofs JOBS=4. All 42 source files elaborated natively and standard Lean accepted every result. There were 33 environments without axioms, three with one, four with two and two with three. The ListLookup environment includes propext, Quot.sound and Classical.choice. Its proof source is unchanged. The native parser accepts Lean resource options as syntax without applying them to LeanOx fuel.

This is the repository proof collection only. Next audit the remaining port against slean and expand external Arena checks, starting with a pinned dependency closure. No jobs remain active. The alpha tag is unchanged.

## 2026-12-13 · Native finite decision proof

32dcb99 passed release tests and make native-ordering native-function-square native-finite JOBS=4. Standard Lean accepted the native FiniteDecision.lean proof with 822 declarations, Quot.sound and propext, and Logic.lean with 1,218 declarations and no axioms. Project tests cover private helper isolation between legacy files at one and four workers. The native frontend handles 41/42 proof files.

ListLookup.lean still needs scoped numeric options. Probing a temporary copy without those options against Init.olean exposed a second gap in inferring the untyped h inside a Fin constructor. Preserve the actual proof source. No jobs remain active. The alpha tag is unchanged.

## 2026-12-13 · Native function squaring

46cc413 passed release tests and make native-function-square JOBS=4. Standard Lean accepted the native proof with 118 declarations and propext. It also accepted the extended Induction.lean examples with 1,217 declarations and zero axioms. The native frontend handles 40/42 proof files. Use the Init.olean roots in the Makefile for named recursor metadata.

The initial failure came from parsing generalizing as a function argument. Explicit induction generalization and one-sided equality placeholders in change are now supported. Next investigate scoped numeric options in ListLookup and private visibility in FiniteDecision. No jobs remain active. The alpha tag is unchanged.

## 2026-12-13 · Native ordering proof

bed14ed passed release tests and make native-ordering JOBS=4. Standard Lean accepted the generated proofs for Ordering.lean (1,298 declarations including propext) and Logic.lean (1,213 declarations without axioms). Decidable case tactics now use falseTrueCases for named and anonymous goals. Duplicate alternatives are rejected. The native frontend handles 39/42 proof files.

The other three reduction files first failed at the named Nat.rec application in FunctionSquare, numeric scoped options in ListLookup and non-module private visibility in FiniteDecision. The six external Arena projects require separate builds. Only small, core and performance exports were present locally. No jobs remain active. The alpha tag is unchanged.

## 2026-12-13 · Performance suite complete

68cf481 passed release tests, make -j 2 prove-reductions JOBS=4, 226 alpha exports, all [46 performance exports](BENCHMARKS.md#finite-decisions) and the 175,539-declaration Lean.olean closure. All 43 earlier performance verdicts were preserved. The three finite magma exports now pass. A modified seven-element countermodel was rejected. No jobs remain active. The alpha tag is unchanged.

Next audit wider Arena coverage and the remaining frontend port against slean. Check available exports and machine resources before starting large external libraries. The four reduction proof files still need native elaboration support. Their standard Lean exports replay successfully.

## 2026-12-13 · Field certificates

2bad666 passed release tests, make -j 2 prove-reductions JOBS=4, 226 alpha exports and the 175,539-declaration Lean.olean closure. [Performance coverage](BENCHMARKS.md#ordering-and-field-certificates) reached 43/46. All 20 field certificates passed. A modified first certificate was rejected. No jobs remain active. The alpha tag is unchanged.

Only magma-list-pair-n7, magma-list-pair-n21 and magma-string-pair-n9 exhaust the default budget. Investigate repeated finite decisions. Keep the actual instance dictionaries in the reduction path, especially for custom DecidablePred and Ord instances. The two list pair sources use zero multiplication, which can remain stuck on a symbolic right operand.

## 2026-12-13 · All performance negatives rejected

f110401 passed release tests, make -j 2 prove-reductions JOBS=4, 226 alpha exports and the 175,539-declaration Lean.olean closure. [Performance coverage](BENCHMARKS.md#boolean-guards-and-list-updates) reached 42/46. All eight expected rejections now give rejections. Four expected accepts exhaust the unchanged step budget. No jobs remain active. The alpha tag is unchanged.

Next investigate grind-field-kernel-cancel and the three magma pair examples. The field case generates 20 certificates. For quicker profiling, the first ends at export line 43128 (cancelInv_0). The preliminary profile points to Mon.mul.go, Bool decisions and Nat comparisons. Test the full export before claiming a verdict.

## 2026-12-13 · Finite and optional indexing

e401208 passed release tests, make -j 2 prove-reductions JOBS=4, 226 alpha exports and the 175,539-declaration Lean.olean closure. [Performance coverage](BENCHMARKS.md#finite-and-optional-indexing) reached 40/46. All earlier verdicts were preserved. Six cases still exhaust the default budget. The published alpha is unchanged. No jobs remain active.

The 80-digit lookup proof now replays. The full magma-string-pair-n9 still needs faster finite enumeration, as do both magma-list-pair cases. The other pending cases are grind-field-kernel-cancel, ite-taken-branch-bad and loop-unfolded-once-bad. Profile the last two under the new checker before choosing the next reduction.

## 2026-12-13 · Squared translations

04008e2 passed release tests, make -j 2 prove-reductions JOBS=4, all 226 alpha exports and the 175,539-declaration Lean.olean closure. [Performance coverage](BENCHMARKS.md#squared-translations) reached 39/46 with two new rejections. Seven cases exhaust the default budget. No jobs remain active.

The magma-list-pair-n7 profile spent 500,000 steps after about 7,805 calls to Fin equality. It enumerates five variables over Fin 7. The n21 source has four variables over Fin 21. Both implement a constant operation through Nat.mul 0 x.val, which needs care because a symbolic right operand can block reduction. Investigate sharing repeated decisions and keep negative tests separate. The alpha tag is unchanged.

## 2026-12-13 · Indexed list lookups

3c4fe2e passed release tests, make prove-list-lookup, the 226 alpha Arena exports and the 175,539-declaration Lean.olean closure. The [performance suite](BENCHMARKS.md#indexed-list-lookups) reached 37/46. Nine cases exhausted the unchanged step budget. No jobs remain active.

Next profile the finite quantifier enumeration in magma-list-pair-n7 and n21. These use a constant operation despite their names. The string case uses List.get and List.concat. Track the five pending negative cases separately. The alpha tag is unchanged.

## 2026-12-13 · Shared arithmetic expressions

ab40c7e passed release tests, make prove-kernel with standard Lean replay, 226 alpha Arena exports and the 175,539-declaration Lean.olean closure. The [performance suite](BENCHMARKS.md#shared-natural-number-offsets) reached 35/46. All 33 previous verdicts were preserved. Eleven cases still exhausted the step budget. No jobs remain active.

Next investigate the magma countermodels and the remaining rejection cases. Keep checking negative verdicts separately from timeouts and budget exhaustion. The alpha tag is unchanged.

## 2026-12-13 · Branch selection during conversion

439f247 passed release tests, the 175,539-declaration Lean.olean closure and all 226 alpha Arena cases. The [extended suite](BENCHMARKS.md#comparing-branches-before-evaluation) improved from 29 to 33 out of 46 without losing any prior verdict. No jobs are active. Thirteen performance cases remain unresolved. Check the literal arithmetic fallback and negative companions next. Watch shared-subterm, args-before-unfold and Char.ofOrdinal_ordinal when changing speculative evaluation. Eager reduction of arbitrary recursor majors regressed library replay during development.

## 2026-12-13 · Delayed substitution

Use 253520f including the follow-up to 739c6a6. Delayed substitution now keeps distinct caches per binder scope and returns to ordinary inference for dependent operands and at the end of a binder chain. The intermediate version passed Std but exhausted the step budget on fueled-chain. The corrected version passed that case repeatedly, all 226 alpha Arena exports, release tests and the 175,539-declaration Lean.olean closure. Tests include sibling scopes, dependent operands and a bound on scratch allocations. See [measurements](BENCHMARKS.md#delayed-substitution-under-binders).

The 46-case Arena performance run at 925242f gave 29 expected verdicts and 17 exhausted budgets. The repeat at 253520f matched the same 29 verdicts and exhausted the same 17 budgets. No jobs remain active. Next investigate speculative congruence on discarded arguments and reduction of conditionals in conversion.

## 2026-12-13 · Nested beta reduction

Commit 925242f batches consecutive lambda applications. See [the measurements](BENCHMARKS.md#nested-beta-reduction) and [ladderBeta](proofs/OpenSubstitution.lean). Both kernels checked the model without axioms. Release tests passed, including rejection of a lambda body that would type-check only after substituting a specific input. The optimized checker passed all 226 alpha Arena exports and the Lean.olean closure with 175,539 declarations and four axioms. The published alpha remains unchanged.

All 46 Arena performance exports are built locally. A separate run of `python3 tools/arena.py _ref/arena CHECKER --suite perf -j 4` started at this checkpoint. Inspect its results before repeating. The app-lam fixture exercises alternating applications and lambdas under a constant head, which the beta optimization does not cover.

## 2026-12-13 · Parallel checker alpha

The [GitHub prerelease](https://github.com/querygraph/leanox/releases/tag/v0.1.0-alpha.1) is public. Both Macs downloaded all six assets anonymously and compared them byte for byte with the staged artifacts. Both architectures passed the isolated installation test on the downloaded packages. A clean public clone at the tag reproduced the named source archive exactly and passed the demo check. Preserve the published tag and assets for reproducibility.

The tagged commit is [416378e](https://github.com/querygraph/leanox/commit/416378eb7663a906c92644ca3324fee990d8b7a0). See the [release notes](release/0.1.0-alpha.1.md) for the archive hashes and [the announcement](blog/leanox.md) for the project goals and an executable rejection example.

Both macOS packages passed isolated installation checks. Run `release/check-install.sh _build/preview` on each architecture with the matching source, checksum and binary files present. The Apple Silicon source archive passed `make build test oracle` and the kernel, scheduler and array proof targets. Both kernels accepted the models. Correspondence with the executable remains open.

The distributed source compatibility run at b7881f6 passed 147 selected modules, 1,446 signatures, 714 structural body comparisons and 23 body comparisons by conversion. Subsequent commit 54fc96b added inference for implicit fields in record literals and passed the targeted regressions. Rerun the full selection after further frontend changes.

Next priorities include broader Kernel Arena coverage, Mathlib replay, and native frontend support for well-founded recursion and arithmetic tactics. Keep release measurements tied to their tested commits.
