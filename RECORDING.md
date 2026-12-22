# Recording Vox in VS Code

How we made the silent TypeSec movies in VS Code, first for Vox 0.7.0
and then again, with syntax colors, for Vox 0.7.1.

## What we have

Each version has two movies of 5 minutes 36.5 seconds, 1920 × 1080 at
30 frames per second, 10,095 frames in seven chapters with 65 captions.
All are silent, ready for narration.

| Where | What |
|---|---|
| `~/icloud/books/Vox-TypeSec-0.7.1` | The kit with colors, filmed 2026-12-22 |
| `~/icloud/books/Vox-TypeSec-0.7.0` | The first kit, without colors |
| `tools/recording` | The scripts and timeline for 0.7.1 |
| `_build/verified_oxcaml/dev-v8/guide-screen-071` | Takes, retakes, edits and logs |
| `workspace-root` in that folder | The path of the private VS Code profile and home |

The takes are not in Git, and the private home is under `/private/tmp`,
where a cleanup can remove it. The scripts are enough to film again.

## Findings

**The 0.7.0 movies have no colors because the profile was too clean.** It
held only the Vox extension. VS Code does not color OCaml without an
extension, and the Vox VSIX does not include a grammar. Installing
Vox again changes nothing.

**OCaml Platform adds the colors.** We installed
`ocamllabs.ocaml-platform` next to the public Vox 0.7.1 in a fresh
profile. Keywords, constructors, types, comments and the
`[@@vox.ensures ...]` line were colored. The buttons above each
function stayed. VS Code 1.93 on Intel received version 2.3.0 and
Capitola has 2.4.0.

**It shows a message about `ocaml-lsp-server`.** The language server
is not in our compiler switch. Colors work without it. Clear the
message once before filming. It stayed away in our test when we
opened a second file, returned to the first and edited it. Restart
VS Code and you should expect it again.

**It changes the window a little.** There is a camel in the activity
bar, camel icons on the files, a button that switches between `.ml`
and `.mli`, and the opam switch in the status bar. Old and new takes
of the same scene will not match.

**OxCaml has no highlighting of its own that we could find.** We
searched the web and GitHub on 2026-12-22. With the OCaml grammar,
`local_`, `stack_`, `exclave_`, `global_`, kinds and modes such as
`@ portable` stay plain. Types such as `float#` and `int64#` and the
array brackets `[: :]` looked fine. The TypeSec lesson uses none of
the uncolored words. A small grammar in the Vox extension could add
them to the OCaml one.

**Colors cannot be added afterwards.** Takes are PNG screenshots.
Film every scene that shows code again.

## How the pipeline works

1. A private VS Code runs with its own home, profile and extensions.
   It opens a debugging port on this machine only.
2. Playwright drives it through that port. `film.cjs` types, clicks
   and saves each changed screen as a PNG with its time. It writes
   the pointer's path to `frames.jsonl` but does not draw it.
3. `edit/lesson.json` lists the captions and the piece of a take
   under each one, for example `repair:8.52-14.32`.
4. `edit/timeline.cjs` turns that into a frame list, captions,
   chapters and the drawn pointer.
5. `edit/compose.sh` runs ffmpeg once for both movies.

The screen fills 1920 × 960. The 120 pixels below hold the chapter
title, or the caption in the captioned movie.

## Film it again with colors

Work in a copy. Leave the 0.7.0 kit and its folder as they are.

### 1. Prepare the folder

```sh
cd ~/src/vox/_build/verified_oxcaml/dev-v8
cp -R PATH-TO-VOX/tools/recording guide-screen-NEW && cd guide-screen-NEW
mkdir -p deliver cuts
```

You also need

- Playwright from `~/src/firstpair/node_modules`. We used 1.61.1.
- ffmpeg with libass and libx264. We used 9.0.2, from the
  `imageio_ffmpeg` package in `guide-screen-070/.videoenv`. The
  scripts call it as `ffmpeg`, so put it on your `PATH` by that name.
- Docker, and an opam root with the 5.4.0+ox switch. `setup.sh`
  finds the root through `$lab/emptyIntel7a.prefix`, where `lab` is
  the `dev-v8` folder. Set `lab` first or edit that line.

Update the version in `edit/cards.cjs`, which draws the title card,
`edit/{timeline,readalong,pdf}.cjs`, `scripts/{site,shell,vsix}.cjs`
and the kit's `START HERE.txt` and `Screenshots.html`. `edit/check-read.cjs` expects exactly 336.5 seconds, so
change that too if the length changes.

### 2. Make a clean home

Create a new folder with a short path under `/private/tmp`. Inside
it create `profile/User`, `extensions`, `working`, `tmp`, `Downloads`
and an empty folder named `First Vox`. Write its path to
`workspace-root`.

Copy `settings.json` to `profile/User`. It sets the dark
theme and an 18 point font and turns off updates, hints and hover.
Copy `zshrc` to `.zshrc` for the short prompt.

Clone an opam root with the 5.4.0+ox switch to `.opam` with `cp -cR`.
The terminal prints its path, so it must not contain an account name.

### 3. Add OCaml Platform

```sh
dir=$(cat workspace-root)
code="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
"$code" --user-data-dir "$dir/profile" --extensions-dir "$dir/extensions" \
  --install-extension ocamllabs.ocaml-platform
```

Leave Vox out. The movie shows its installation. Tell viewers in the
installation chapter that the colors come from OCaml Platform, or
their screen will not look like ours.

### 4. Start VS Code

Run `./start.sh`. It sets the private home, starts VS Code with no
folder open and writes its process id to `code.pid`. `edit/cards.cjs`
and every take need it running.

Keep the address at 127.0.0.1. Whoever reaches the port controls that
VS Code. Quit it when filming ends. The three `disable` options about
the background keep frames coming when another window is in front.

### 5. Know the steps off camera

`off.cjs` presses keys and runs commands without filming, then saves
`look.png`. Look at it before each group of takes.

| Before | Do this |
|---|---|
| `shell` | New terminal at full height. Set `OPAMROOT="$HOME/.opam"` and put its switch first on `PATH`. Clear notifications and the screen |
| `demo` | Open a scratch `.ml` file in First Vox, wait for the `ocaml-lsp-server` message, clear all notifications, close and delete the file |
| `repair` | Run `before-repair.cjs`, then `problems-table.cjs`. Otherwise Vox's message covers the V302 row |
| `env` | New terminal at full height in `vox-start`. Clear the screen |

Opening a folder restarts the extensions, so clearing the language
server message earlier does not help. The first version did these steps
by hand and left no record. We found the `repair` one only in review.

### 6. Film the takes in order

From the folder with `film.cjs`, run `bash takes.sh NAME ...`.
A take continues from the screen the last one left. We filmed them in
this order.

| Takes | On screen | Code |
|---|---|---|
| `site` `shell` | Download page, Mac commands in the terminal | |
| `install` `vsix` `open` `folder` | Install the VSIX, trust a folder | |
| `check` | The volume program and its proof | yes |
| `demo` `vault` | Run TypeSec, read the panel | |
| `diff` `v104` `review` | The two rejected edits side by side | yes |
| `source` `policy` `mutant` `problems` `repair` | Break and repair `privacy.ml` | yes |
| `generated` | The generated AnTT | AnTT |
| `volume` | The volume program again | yes |
| `setup` `env` | The setup message, tool versions | |

`timeline.cjs` does not use `diff`, `problems` or `volume`. They
served the screenshots or brought the editor to the right state, so
keep them in the sequence. The window with OCaml Platform differs
even without code, so film all the takes for a consistent movie.

Two things to know

- `film.cjs` refuses to overwrite a take. Move `cuts/NAME` away
  before you repeat it, and bring the editor back to its starting
  state.
- Some clicks use fixed positions, for example in `repair.cjs` and
  `mutant.cjs`. They fit VS Code 1.93 at the size each take sets. Look at the first and last PNG of each take.

OCaml Platform does not color AnTT. The Rattle checkout has a grammar
for it in `antt/editors/antt.tmLanguage.json`, but no extension
installs it yet.

### 7. Edit

Each take prints its markers with their times. Adjust the start and
end times in `edit/lesson.json` until they match. When a new take has
the same markers, clicks and keys in the same order, scale the old times
between them. That worked for every clip but the installer's output. A caption has at
most two lines of 46 characters. `timeline.cjs` stops on a longer
line and warns about more than 18.3 characters per second.

```sh
node edit/cards.cjs        # title and end cards
node edit/timeline.cjs     # frame list, captions, chapters, script
node edit/readalong.cjs    # teleprompter page
node edit/pdf.cjs          # script with a page per chapter
nice -n 8 bash edit/compose.sh > edit/render.log 2>&1
```

### 8. Check and deliver

- Decode both movies to the end. Compare the frame count with
  `edit/frames`. The 0.7.0 `compose.sh` decodes only the first frame,
  so run `ffmpeg -i MOVIE -map 0:v -f null -` as well.
- Look at a frame from every chapter. Check for the message, a wrong
  version and any private path or name.
- Run `node edit/check-read.cjs`. It plays the teleprompter offline.
- Crop the twelve Guide screenshots. Eleven come from the takes.
  `counterexample.cjs` makes the other one.
- Look at a frame under every caption. That is how we saw a message
  covering the row that a caption described.
- Put the kit in a new folder beside the 0.7.0 one. Compare the
  copies in iCloud with the originals.

Post nothing without being asked. The 0.7.0 movies were not posted.

## Try the highlighting without filming

Use a throwaway profile, never your own.

```sh
t=$(mktemp -d /private/tmp/vox-colors.XXXX)
for x in ./vox-0.7.1.vsix ocamllabs.ocaml-platform; do
  "$code" --user-data-dir "$t/u" --extensions-dir "$t/x" --install-extension "$x"
done
"$code" --user-data-dir "$t/u" --extensions-dir "$t/x" some.ml
```

## Filming on Apple Silicon

We filmed on the Intel Mac. Capitola has VS Code, Docker, ffmpeg and
the 5.4.0+ox switch, and the public 0.7.1 VSIX passed our editor
tests there on 2026-12-22, started over SSH. We have not filmed on
it. Its own VS Code and Codex are usually running, so use a private
profile and stop only what you started.
