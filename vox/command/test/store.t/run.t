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
