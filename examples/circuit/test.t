A proof that uses only what a library promises

  $ . ../test.sh
  $ check polarity.ml
  Both AnTT kernels checked 1 claim without axioms.
  polarity.ml
       1  convert  author's law law_convert in polarity.antt:5
  $ check circuit.ml --using polarity.ml
  Both AnTT kernels checked 3 claims without axioms.
  polarity.ml
       1  convert  author's law law_convert in polarity.antt:5
  circuit.ml
       1  trip  no direct claim
       7  restored  author's law law_restored in circuit.antt:14, instantiated law
  The linked proof uses Provider.law_convert
  $ run main 'circuit.ml --using polarity.ml'
  false becomes true, 8190 round trips passed

Another library that keeps the promise, then one that doesn't

  $ hide polarity.ml
  $ echo 'let convert (b : bool) = b' > polarity.ml
  $ check circuit.ml --using polarity.ml
  Both AnTT kernels checked 3 claims without axioms.
  polarity.ml
       1  convert  author's law law_convert in polarity.antt:5
  circuit.ml
       1  trip  no direct claim
       7  restored  author's law law_restored in circuit.antt:14, instantiated law
  The linked proof uses Provider.law_convert
  $ run main 'circuit.ml --using polarity.ml'
  false becomes false, 8190 round trips passed
  $ echo 'let convert (_ : bool) = false' > polarity.ml
  $ check circuit.ml --using polarity.ml
  polarity.antt:6:20: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_convert`: expected type `convert (convert true) ≡ true`, but this has type `convert (convert true) ≡ convert (convert true)`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore polarity.ml

The library's law must say what the client uses, and the client cannot look inside

  $ edit polarity.antt '(convert b) ≡' 'b ≡ convert'
  $ check circuit.ml --using polarity.ml
  circuit.ml:7:1: V302 could not apply the client proof to the provider. TypeMismatch: in `linked_restored`: as printed, the two types differ only where one has `vox.Link.Provider.Code.convert (vox.Link.Provider.Code.convert b) ≡ b`
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose circuit.ml --using polarity.ml --run
  [1]
  $ restore polarity.antt
  $ edit circuit.antt 'from std.Bool' 'from vox.Link.Provider.Code use convert as leak
  > from std.Bool'
  $ check circuit.ml --using polarity.ml
  circuit.antt:1:6: V302 Scope: module `vox.Link.Provider`: is private to `vox.Link` and the modules below it: to be named from `vox.Proof` it wants `pub mod Provider` in `vox.Link`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore circuit.antt

A client that forgets one conversion

  $ edit circuit.ml '(Polarity.convert level)' 'level'
  $ check circuit.ml --using polarity.ml
  circuit.antt:12:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `back`: expected type `trip convert b (true ∷ rest) ≡ b`, but this has type `convert (trip convert (convert b) rest) ≡ b`
    computed as far as they go, the two types are `Path Bool (convert (trip convert b rest)) b` (expected) and `Path Bool (convert (trip convert (convert b) rest)) b` (found)
    `trip convert (convert b) rest` computes no further: `trip` matches on `rest`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore circuit.ml

A property of a client needs no proof by hand, if the library's promise is enough

  $ echo 'let cycle b = Polarity.convert (Polarity.convert b) = b [@@vox.check]' > single.ml
  $ check single.ml --using polarity.ml
  Both AnTT kernels checked 2 claims without axioms.
  polarity.ml
       1  convert  author's law law_convert in polarity.antt:5
  single.ml
       1  cycle  property by Vox
  The linked proof uses Provider.law_convert
  $ check single.ml --using polarity.ml --cases 1
  single.ml:1:57: V402 cycle needs 2 cases with 1 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ echo 'let cycle b = Polarity.convert b = b [@@vox.check]' > single.ml
  $ check single.ml --using polarity.ml
  single.ml:1:38: V302 could not apply the client proof to the provider. TypeMismatch: in `check_cycle`: as printed, the two types differ only where one has `true` (expected), right after `Client.cycle vox.Link.Provider.Code.convert false ≡`
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose single.ml --using polarity.ml --run
  [1]

Two operations of a larger library, all by Vox. A library needs an interface

  $ cp automatic/* .
  $ check wave.ml --using bits.ml
  Both AnTT kernels checked 1 claim without axioms.
  bits.ml
       1  invert  no direct claim
       2  mask  no direct claim
       3  untouched  no direct claim
  wave.ml
       2  has  no direct claim
       3  correct  property by Vox
  $ hide polarity.mli
  $ check circuit.ml --using polarity.ml
  V301 Vox check failed. polarity.ml needs an explicit .mli before another module can use it
  [1]
  $ restore polarity.mli

The same rule in a Makefile

  $ make -s run
  false becomes true, 8190 round trips passed
