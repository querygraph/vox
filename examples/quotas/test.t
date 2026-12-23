Use checked arithmetic to publish new immutable quota records.

  $ . ../test.sh
  $ edit quota.ml 'not q.paused && ' ''
  $ check quota.ml
  quota.antt:9:32: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_reserve`: as printed, the two types first differ where one has `vox.Code.reserve` (expected), at the start, and the other has `◌≡◌` (found)
    this proves an equation, and none is wanted here
    expected type `vox.Code.reserve lo hi (Make_quota used limit true) (λ q. q ≡ Make_quota used limit true)`
    but this has type `◌≡◌ {?ℓ0} {A = ?0 lo hi used limit} (?1 lo hi used limit) (?1 lo hi used limit)`
    here `?0` is the implicit argument {A} of `refl` (introduced at 10:32), `?1` is the implicit argument {a} of `refl` (introduced at 10:32), `?ℓ0` is the level argument {ℓ} of `refl` (introduced at 10:32)
    computed as far as it goes, the expected one begins `(((x : ℕ) × Path ℤ (suc_ℤ used +ℤ pos x) limit) → (((x : ℕ) × Path ℤ (lo +ℤ pos x) (suc_ℤ used)) × ((x : ℕ) × Path ℤ (suc_ℤ used …`
    (to paste this, add: from std.Int use pos, suc_ℤ, ◌+ℤ◌; from std.Nat use ℕ)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore quota.ml
  $ edit quota.ml '{ q with used = q.used + 1 }' 'q'
  $ vox diagnose quota.ml --run
  quota.ml:12:3: V110 reserve with q = { used = 0; limit = 1; paused = false } fails because the result violates correct({ used = 0; limit = 1; paused = false }, { used = 0; limit = 1; paused = false }). Native test correct returned false. Native call produced { used = 0; limit = 1; paused = false }.
  [1]
  $ cat > wrong.ml <<'EOF'
  > type quota = { used : int; limit : int; paused : bool }
  > let extra q = if q.used <= q.limit then { q with used = q.used + 1 } else q
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:2:57: V110 extra with q = { used = max_int; limit = max_int; paused = false } fails because max_int + 1 wraps to min_int. Native call produced { used = -4611686018427387904; limit = 4611686018427387903; paused = false }.
  [1]
  $ restore quota.ml
  $ check quota.ml
  Both AnTT kernels checked 9 claims and 24 scheduler claims without axioms.
  quota.ml
       3  empty  safety by Vox
       4  open_slot  safety by Vox
       6  correct  safety by Vox
      11  reserve  contract by Vox, author's law law_reserve in quota.antt:6
      14  first  safety by Vox
      15  valid  property by Vox
      19  batch  safety by Vox
      23  audit  property by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  audit checks ~jobs then ~grain and rejects nonpositive values.
  audit requires pool on its owning coordinator inside with_pool with no other active batch.
  reserve ensures correct
  $ run main quota.ml
  0/-1
  0/0
  1/1
  1/3
  $ cp tests/native.ml native.ml
  $ run native quota.ml
  162 quotas, 9 openings and 48 batch settings passed
