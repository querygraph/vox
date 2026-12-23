Use a single-plan proof to check a batch, including a manual replacement.

  $ . ../test.sh
  $ edit duals.ml 'compatible (Iarray.get plans i' 'compatible (Iarray.get plans 0'
  $ edit duals.ml 'get plans i' 'get plans 0'
  $ check duals.ml
  duals.ml:26:20: V201 apply the data function to the current cell of the input
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore duals.ml
  $ edit duals.mli 'bool [@@vox.check]' 'bool'
  $ check duals.ml
  duals.ml:30:15: V201 mark a total Boolean data property with [@@vox.check] before lifting it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore duals.mli
  $ edit duals.ml 'label -> Receive label' '_ -> Receive None'
  $ check duals.ml
  duals.antt:6:23: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_peer`: expected type `peer (peer (Send x)) ≡ Send x`, but this has type `peer (peer (Send x)) ≡ peer (peer (Send x))`
    computed as far as they go, the two types are `Path (plan A) (Send none) (Send x)` (expected) and `Path (plan A) (Send none) (Send none)` (found)
    (to paste this, add: from std.Option use none)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore duals.ml
  $ edit duals.antt 'Offer (law_peer l) (law_peer r)
  > ' 'Offer (law_peer l) (law_peer r)
  > 
  > proof_compatible : Code.Goal_compatible
  > proof_compatible A (Send x) = refl
  > proof_compatible A (Receive x) = refl
  > proof_compatible A (Choose l r) =
  >   Prim.simp ((proof_compatible A l), (proof_compatible A r))
  > proof_compatible A (Offer l r) =
  >   Prim.simp ((proof_compatible A l), (proof_compatible A r))
  > '
  $ edit duals.antt 'law_peer (Send x) = refl' 'law_peer (Send x) = ?'
  $ check duals.ml
  duals.antt:6:23: V302 Unfinished AnTT goal ? in `law_peer`
      A : Type 0
      x : Option A
    ⊢ peer (peer (Send x)) ≡ Send x  (computed: Send x ≡ Send x)
      (to paste this, add: from std.Option use Option)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore duals.antt
  $ edit duals.antt 'Offer (law_peer l) (law_peer r)
  > ' 'Offer (law_peer l) (law_peer r)
  > 
  > proof_compatible : Code.Goal_compatible
  > proof_compatible A (Send x) = refl
  > proof_compatible A (Receive x) = refl
  > proof_compatible A (Choose l r) =
  >   Prim.simp ((proof_compatible A l), (proof_compatible A r))
  > proof_compatible A (Offer l r) =
  >   Prim.simp ((proof_compatible A l), (proof_compatible A r))
  > '
  $ check duals.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  duals.ml
       7  peer  author's law law_peer in duals.antt:5
      13  fits  no direct claim
      22  compatible  exact goal proof_compatible in duals.antt:11
      24  partners  safety by Vox
      28  validate  batch property from proof_compatible
  partners requires pool on its owning coordinator inside with_pool with no other active batch.
  validate requires pool on its owning coordinator inside with_pool with no other active batch.
  $ restore duals.antt
  $ check duals.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  duals.ml
       7  peer  author's law law_peer in duals.antt:5
      13  fits  no direct claim
      22  compatible  property by Vox
      24  partners  safety by Vox
      28  validate  property by Vox
  partners requires pool on its owning coordinator inside with_pool with no other active batch.
  validate requires pool on its owning coordinator inside with_pool with no other active batch.
  $ run main duals.ml
  offer (receive url, send page)
  send ?
  $ cp tests/native.ml native.ml
  $ run native duals.ml
  53646 small plans and 119618 checked positions passed
