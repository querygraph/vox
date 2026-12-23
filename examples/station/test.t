Build a complete project in an empty directory with an installed command.

  $ . ../test.sh
  $ check lamp.ml --using wire.ml
  Both AnTT kernels checked 2 claims without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  lamp.ml
       1  drive  no direct claim
       3  visible  property by Vox
  The linked proof uses Provider.law_level
  $ check .
  Target fan.ml
  Both AnTT kernels checked 2 claims without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  fan.ml
       3  drive  no direct claim
       8  cooling  property by Vox
  The linked proof uses Provider.law_level
  Target lamp.ml
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  lamp.ml
       1  drive  no direct claim
       3  visible  property by Vox
  The linked proof uses Provider.law_level
  Target sensor.ml
  Both AnTT kernels checked 3 claims and 12 scheduler claims without axioms.
  sensor.ml
       1  at_least  safety by Vox
       3  hot  safety by Vox
       7  ordered  property by Vox
  $ check . --using wire.ml
  V301 Vox check failed. list each library in vox.project.json for a project
  [1]
  $ check . --timeout
  Usage: vox check [--help] [OPTION]… FILE.ml|DIR
  vox: unknown option '--timeout'
  [2]
  $ run main .
  hot true, fan true, lamp true
  $ cp tests/native.ml native.ml
  $ run native .
  controls and 30 batches passed
  $ edit lamp.ml '@@vox.check]
  > ' '@@vox.check]
  > (* edit *)
  > '
  $ check .
  Target fan.ml
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  fan.ml
       3  drive  no direct claim
       8  cooling  property by Vox
  The linked proof uses Provider.law_level
  Target lamp.ml
  Both AnTT kernels checked 2 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  lamp.ml
       1  drive  no direct claim
       3  visible  property by Vox
  The linked proof uses Provider.law_level
  Target sensor.ml
  Reused local evidence for 3 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  sensor.ml
       1  at_least  safety by Vox
       3  hot  safety by Vox
       7  ordered  property by Vox
  $ restore lamp.ml
  $ edit wire.mli '@@vox.law]
  > ' '@@vox.law]
  > (* edit *)
  > '
  $ check .
  Target fan.ml
  Both AnTT kernels checked 2 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  fan.ml
       3  drive  no direct claim
       8  cooling  property by Vox
  The linked proof uses Provider.law_level
  Target lamp.ml
  Both AnTT kernels checked 2 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  lamp.ml
       1  drive  no direct claim
       3  visible  property by Vox
  The linked proof uses Provider.law_level
  Target sensor.ml
  Reused local evidence for 3 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  sensor.ml
       1  at_least  safety by Vox
       3  hot  safety by Vox
       7  ordered  property by Vox
  $ restore wire.mli
  $ edit wire.antt 'false = refl
  > ' 'false = refl
  > -- edit
  > '
  $ check .
  Target fan.ml
  Both AnTT kernels checked 2 claims without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  fan.ml
       3  drive  no direct claim
       8  cooling  property by Vox
  The linked proof uses Provider.law_level
  Target lamp.ml
  Both AnTT kernels checked 2 claims without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  lamp.ml
       1  drive  no direct claim
       3  visible  property by Vox
  The linked proof uses Provider.law_level
  Target sensor.ml
  Reused local evidence for 3 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  sensor.ml
       1  at_least  safety by Vox
       3  hot  safety by Vox
       7  ordered  property by Vox
  $ restore wire.antt
  $ hide wire.ml
  $ cat > wire.ml <<'EOF'
  > let level (bit : bool) = bit
  > EOF
  $ check .
  Target fan.ml
  Both AnTT kernels checked 2 claims without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  fan.ml
       3  drive  no direct claim
       8  cooling  property by Vox
  The linked proof uses Provider.law_level
  Target lamp.ml
  Both AnTT kernels checked 2 claims without axioms.
  wire.ml
       1  level  author's law law_level in wire.antt:5
  lamp.ml
       1  drive  no direct claim
       3  visible  property by Vox
  The linked proof uses Provider.law_level
  Target sensor.ml
  Reused local evidence for 3 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  sensor.ml
       1  at_least  safety by Vox
       3  hot  safety by Vox
       7  ordered  property by Vox
  $ run main .
  hot true, fan true, lamp true
  $ run native .
  controls and 30 batches passed
  $ cat > wire.ml <<'EOF'
  > let level x = x && false
  > EOF
  $ check .
  wire.antt:6:18: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_level`: expected type `level (level true) ≡ true`, but this has type `level (level true) ≡ level (level true)`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
  fan.ml:13:1: V302 could not apply the client proof to the provider. TypeMismatch: in `check_cooling`: as printed, the two types differ only where one has `true` (expected), right after `Client.cooling vox.Link.Provider.Code.level Client.Auto true ≡`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
