A build is used again only if nothing about it has changed

  $ echo 'let same (b : bool) = b = b [@@vox.check]' > a.ml
  $ first=$(vox build a.ml)
  $ touch a.ml
  $ test "$(vox build a.ml)" = "$first"

The native code is what the compiler makes without Vox

  $ mkdir direct && cp a.ml direct/ && (cd direct && ocamlopt.opt -O3 -bin-annot -c a.ml)
  $ cmp direct/a.o "$first/a.o" && cmp direct/a.cmx "$first/a.cmx"

A changed object, proof or list of inputs is refused

  $ for file in "$first/a.cmx" "$first/Code.antt" "$first/inputs.json"; do
  >   cp "$file" kept
  >   echo x >> "$file"
  >   vox build a.ml 2>&1 | grep -o V301
  >   cat kept > "$file"
  > done
  V301
  V301
  V301
  $ test "$(vox build a.ml)" = "$first"

A script in place of the compiler gets nothing, not even the build that is already there

  $ mkdir bin
  $ printf '#!/bin/sh\nexec "%s" "$@"\n' "$(command -v ocamlopt.opt)" > bin/ocamlopt.opt && chmod +x bin/ocamlopt.opt
  $ PATH=$PWD/bin:$PATH vox build a.ml
  V301 Vox build failed. changed compiler invocation or source
  [1]

Two builds at once agree on one result

  $ echo 'let other (b : bool) = b = b [@@vox.check]' > b.ml
  $ vox build b.ml > one & vox build b.ml > two; wait
  $ cmp one two && vox verify --module b.ml "$(cat one)" > /dev/null

A proof that is kept in a folder says whether Vox made it now

  $ vox prove a.ml --out first | head -1
  Reused local evidence for 1 claim checked by AnTT kernels new and proved without axioms.
  $ vox prove a.ml --out second --json | grep -o '"reused":[a-z]*'
  "reused":true
  $ rm -r _build/vox
  $ vox prove a.ml --out third --json | grep -o '"reused":[a-z]*'
  "reused":false
  $ rm -r _build/vox
  $ vox prove a.ml --out fourth | head -1
  AnTT kernels new and proved checked 1 claim without axioms.

The folder must be new

  $ vox prove a.ml --out fourth
  V301 Vox prove failed. choose a new folder instead of fourth
  [1]
  $ vox prove a.ml --out kept
  V301 Vox prove failed. choose a new folder instead of kept
  [1]

A library without claims says so too

  $ mkdir pair && echo 'let flip (b : bool) = not b' > pair/c.ml && echo 'val flip : bool -> bool' > pair/c.mli
  $ echo 'let twice b = C.flip (C.flip b) = b [@@vox.check]' > pair/d.ml
  $ echo '{"modules": ["c.ml", {"file": "d.ml", "using": "c.ml"}]}' > pair/vox.project.json
  $ vox check pair | grep '^c.ml has\|^Both\|^Reused'
  c.ml has no claims of its own. Both AnTT kernels checked its definitions.
  Both AnTT kernels checked 1 claim without axioms.
  $ vox check pair | grep '^c.ml has\|^Both\|^Reused'
  c.ml has no claims of its own. Reused local evidence that both AnTT kernels checked its definitions.
  Reused local evidence for 1 claim checked by both AnTT kernels without axioms.
