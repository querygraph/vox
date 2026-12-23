The decision, its rule and a law about it

  $ . ../test.sh
  $ check decision.ml
  Both AnTT kernels checked 2 claims without axioms.
  decision.ml
       1  wanted  no direct claim
       3  keep  author's law law_keep in decision.antt:4
      10  agrees  property by Vox
  $ run main decision.ml
  Cleo

A wrong decision, then a wrong law

  $ edit decision.ml 'true, true -> false' 'true, true -> true'
  $ vox diagnose decision.ml --run
  decision.ml:10:1: V110 Decision.agrees true true returned false. The property requires true.
  [1]
  $ restore decision.ml
  $ edit decision.antt 'expired ≡ false' 'expired ≡ true'
  $ check decision.ml
  decision.antt:5:18: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_keep`: expected type `vox.Code.keep false false ≡ true`, but this has type `vox.Code.keep false false ≡ vox.Code.keep false false`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
