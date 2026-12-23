Dune gives a test links to its files, and Vox only reads regular ones.

  $ for f in *.*; do cp -L $f copy && mv -f copy $f && chmod +w $f; done

Two modules use a library, and one is on its own.

  $ vox check . --summary
  Target functions with a direct claim
      1 / 1    wave.ml using bits.ml (built)
      1 / 1    push.ml using bits.ml (built)
      1 / 1    limit.ml (built)
  3 of 3 target functions have a direct claim.
  Generated claims 3, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.

The objects of a build link with a program of the author's.

  $ folder=$(vox build .)
  $ echo 'let () = Printf.printf "%b %d\n" (Wave.ok true) (Limit.ok 6)' > main.ml
  $ xargs -0 sh -c 'ocamlopt.opt "$@" main.ml -o main.exe' sh < $folder/link.args0 && ./main.exe
  true 7

The record is audited without the compiler or AnTT, and names what a new build kept.

  $ vox verify --project . | sed 's/ .*projects.*/ PROJECT/'
  Consistent PROJECT
  $ echo '(* new *)' >> push.ml
  $ vox verify --project .
  push.ml:1:1: V304 Rebuild with vox build . after changes to push.ml.
  [1]
  $ vox build . --json | grep -o '"built".*'
  "built":["push.ml"],"recompiled":["push.ml"],"reused":["wave.ml","limit.ml"]}
  $ vox verify --project . > /dev/null; echo $?
  0

Every file counts, in the folder with the objects and in the checks behind it. Nothing may be
added, and a link is not a file.

  $ folder=$(vox build .); proof=$(dirname $(dirname $folder))/$(grep -o '"wave.ml":{"key":"[0-9a-f]*' $folder/project.json | grep -o '[0-9a-f]*$')
  $ chmod -R +w _build
  $ for file in $folder/* $proof/*; do
  >   test -f $file || continue
  >   cp $file saved; echo x >> $file
  >   vox verify --project . > /dev/null 2>&1; verify=$?; vox build . > /dev/null 2>&1; build=$?
  >   echo "$(basename $file) $verify $build"; cat saved > $file
  > done | sort | uniq
  Client.antt 1 1
  Lib.antt 1 1
  Link.antt 1 1
  bits.cmi 1 1
  bits.cmt 1 1
  bits.cmti 1 1
  bits.cmx 1 1
  bits.o 1 1
  inputs.json 1 1
  limit.cmi 1 1
  limit.cmx 1 1
  limit.o 1 1
  link.args0 1 1
  log 1 1
  native.json 1 1
  project.json 1 1
  push.cmi 1 1
  push.cmx 1 1
  push.o 1 1
  result.json 1 1
  wave.cmi 1 1
  wave.cmt 1 1
  wave.cmx 1 1
  wave.o 1 1
  $ vox verify --project . | sed 's/ .*projects.*/ PROJECT/'
  Consistent PROJECT
  $ echo > $folder/other.cmx; vox verify --project . 2>&1 | sed 's/ in .*//'; rm $folder/other.cmx
  V301 Vox verify failed. different project contents
  $ mv $folder/wave.o real.o; ln -s $PWD/real.o $folder/wave.o; vox verify --project . 2>&1 | sed 's/ in .*//'
  V301 Vox verify failed. expected only regular files
  $ rm $folder/wave.o; mv real.o $folder/wave.o; vox verify --project . | sed 's/ .*projects.*/ PROJECT/'
  Consistent PROJECT

One file of a project knows its libraries. An option can name them for a file outside of one.

  $ vox check wave.ml --only ok | grep checked
  Both AnTT kernels checked 1 claim without axioms.
  $ mkdir alone; cp wave.ml bits.ml bits.mli alone
  $ vox check alone/wave.ml 2>&1 | head -1
  wave.ml:1:12: V202 Error: Unbound module Bits
  $ vox check alone/wave.ml --using alone/bits.ml | head -1
  Reused local evidence for 1 claim checked by both AnTT kernels without axioms.
  $ vox check wave.ml --using limit.ml
  V301 Vox check failed. different libraries for wave.ml in vox.project.json
  [1]

Mistakes in the project file.

  $ try() { mkdir -p bad; echo "$1" > bad/vox.project.json; vox check bad; }
  $ try '{"modules": []}'
  V301 Vox check failed. expected a nonempty modules list in vox.project.json
  [1]
  $ try '{"modules": ["a.ml", "a.ml"]}'
  V301 Vox check failed. duplicate target a.ml
  [1]
  $ try '{"modules": ["a.ml", "A.ml"]}'
  V301 Vox check failed. ambiguous case of unit A.ml
  [1]
  $ try '{"modules": ["../a.ml"]}'
  V301 Vox check failed. expected a local .ml filename in vox.project.json
  [1]
  $ try '{"modules": [{"file": "a.ml", "using": "b.ml"}, {"file": "b.ml", "using": "a.ml"}]}'
  V301 Vox check failed. cycle in vox.project.json, a.ml uses b.ml, b.ml uses a.ml
  [1]
  $ try '{"modules": ["a.ml"], "modules": ["b.ml"]}'
  V301 Vox check failed. duplicate key in vox.project.json
  [1]
  $ try '{"modules": [{"file": "a.ml", "using": ["b.ml", "b.ml"]}]}'
  V301 Vox check failed. list each library of a.ml once in vox.project.json
  [1]
