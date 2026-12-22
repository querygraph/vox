# Recording Vox in VS Code

How we made the silent TypeSec movies for Vox 0.7.0, why they have
no syntax colors and how to film them again with colors. The steps
come from the scripts that made them. Nobody has filmed the colored
version yet.

## What we have

Two movies of 5 minutes 36.5 seconds, 1920 × 1080 at 30 frames per
second, 10,095 frames in seven chapters with 65 captions. Both are
silent, ready for narration.

| Where | What |
|---|---|
| `~/icloud/books/Vox-TypeSec-0.7.0` | The finished kit. Start with `START HERE.txt` |
| `_build/verified_oxcaml/dev-v8/guide-screen-070` | Scripts, takes, edits and logs |
| `workspace-root` in that folder | The path of the private VS Code profile and home |
| `_build/verified_oxcaml/dev-v8/highlight71` | Two frames from the test with colors |

**These sources are fragile.** `_build` is not in Git, and the
private home is a 15 GB folder under `/private/tmp`. Copy the
scripts and `edit/lesson.json` somewhere safe before cleaning up.

## Findings

**The movies have no colors because the profile was too clean.** It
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
mkdir guide-screen-071 && cd guide-screen-071
cp -R ../guide-screen-070/{scripts,film.cjs,connect.cjs,board.cjs,setup.sh} .
mkdir -p edit deliver
cp ../guide-screen-070/edit/{*.cjs,compose.sh,lesson.json} edit/
```

You also need

- Playwright from `~/src/firstpair/node_modules`. We used 1.61.1.
- ffmpeg with libass and libx264. We used 9.0.2, from the
  `imageio_ffmpeg` package in `guide-screen-070/.videoenv`. The
  scripts call it as `ffmpeg`, so put it on your `PATH` by that name.
- Docker, and an opam root with the 5.4.0+ox switch. `setup.sh`
  finds the root through `$lab/emptyIntel7a.prefix`, where `lab` is
  the `dev-v8` folder. Set `lab` first or edit that line.

Update the version in `edit/cards.cjs`, `edit/timeline.cjs` and the
text files. `edit/check-read.cjs` expects exactly 336.5 seconds, so
change that too if the length changes.

### 2. Make a clean home

Create a new folder with a short path under `/private/tmp`. Inside
it create `profile/User`, `extensions`, `working`, `tmp`, `Downloads`
and an empty folder named `First Vox`. Write its path to
`workspace-root`.

Copy `profile/User/settings.json` from the old home. It sets the dark
theme and an 18 point font and turns off updates, hints and hover.
Copy `.zshrc` for the short prompt.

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

`setup.sh` changes `HOME`, so use a separate shell.

```sh
media=$PWD; . ./setup.sh; cd "$dir/working"
exec "/Applications/Visual Studio Code.app/Contents/MacOS/Electron" \
  --user-data-dir="$dir/profile" --extensions-dir="$dir/extensions" \
  --disable-telemetry --skip-welcome --skip-release-notes --new-window \
  --disable-gpu --remote-debugging-address=127.0.0.1 \
  --remote-debugging-port=0 --disable-renderer-backgrounding \
  --disable-background-timer-throttling \
  --disable-backgrounding-occluded-windows \
  "$dir/First Vox" >"$media/session.log" 2>&1
```

Keep the address at 127.0.0.1. Whoever reaches the port controls that
VS Code. Quit it when filming ends. The three `disable` options about
the background keep frames coming when another window is in front.

### 5. Clear the message

Open any `.ml` file, wait for the `ocaml-lsp-server` message, press
F1 and run **Notifications: Clear All Notifications**. Close the file.
Do not restart VS Code between takes. If you have to, clear it again.

### 6. Film the takes in order

From the folder with `film.cjs`, run `node scripts/NAME.cjs NAME`.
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
  `v104.cjs`. Look at the first and last PNG of each take.

OCaml Platform does not color AnTT. The Rattle checkout has a grammar
for it in `antt/editors/antt.tmLanguage.json`, but no extension
installs it yet.

### 7. Edit

Each take prints its markers with their times. Adjust the start and
end times in `edit/lesson.json` until they match. A caption has at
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
- Take the twelve Guide screenshots again from the new takes.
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
