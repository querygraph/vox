A caller must establish the public conditions, even in a worker.

  $ . ../test.sh
  $ check rate.ml
  Both AnTT kernels checked 6 claims without axioms.
  rate.ml
       1  room  safety by Vox
       2  advanced  safety by Vox
       4  step  contract by Vox
       8  saturate  safety by Vox
      10  forward  property by Vox
      12  undo  contract by Vox
  step requires room ensures advanced
  undo requires room
  $ check index.ml
  Both AnTT kernels checked 3 claims without axioms.
  index.ml
       1  valid  safety by Vox
       2  read  exact goal proof_read in index.antt:1
       3  find  safety by Vox
  read requires valid
  $ check counts.ml
  Both AnTT kernels checked 5 claims and 12 scheduler claims without axioms.
  counts.ml
       1  valid  safety by Vox
       2  selected  safety by Vox
       3  read  contract by Vox
       5  batch  safety by Vox
       9  correct  property by Vox
  read requires valid ensures selected
  $ vox model index.ml --goal read --cases 0
  -- abbrev pub Goal_read : Type 1
  -- Goal_read =
  --   (A₀ : Type 0) →
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer A₀)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   (p₁ : ℤ) →
  --   Machine.Le lo₀ p₁ →
  --   Machine.Le p₁ hi₀ →
  --   Contract.given (valid {A₀ = A₀} lo₀ hi₀ p₀ p₁) (read {A₀ = A₀} lo₀ hi₀ p₀ p₁ (λ _. Unit {0}))
  proof_read : Code.Goal_read
  proof_read A₀ lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ = ?
  $ vox diagnose index.ml --run
  index.ml:2:1: V303 Run vox check index.ml to check proof_read with AnTT.
  $ hide index.antt
  $ cat > index.antt <<'EOF'
  > proof_read : Code.Goal_read
  > proof_read A₀ lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ = ?
  > EOF
  $ check index.ml
  index.antt:2:94: V302 Unfinished AnTT goal ? in `proof_read`
      A₀ : Type 0
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : vox.Code.Machine.Buffer A₀
      h₈ : vox.Code.Machine.Le (pos 0) p₀.0
      h₉ : vox.Code.Machine.Le p₀.0 cap₀
      p₁ : ℤ
      h₁₁ : vox.Code.Machine.Le lo₀ p₁
      h₁₂ : vox.Code.Machine.Le p₁ hi₀
    ⊢   ( vox.Code.Machine.Le (pos 0) p₁ →
              ( vox.Code.Machine.Le (suc_ℤ p₁) p₀.0 →
                    (   (   (x : ℕ)
                          × pos 0 +ℤ pos x ≡ p₁ )
                      × ( (x : ℕ)
                      × suc_ℤ p₁ +ℤ pos x ≡ p₀.0 ))
                  × ( vox.Code.Machine.Index p₀.0 p₁ →
                        Unit {0} ))
            × ( vox.Code.Machine.Le p₀.0 p₁ →
                  Unit {0} ))
      × ( vox.Code.Machine.Le (suc_ℤ p₁) (pos 0) →
            Unit {0} )
      (computed from: vox.Code.Contract.given (vox.Code.valid lo₀ hi₀ p₀ p₁) (vox.Code.read lo₀ hi₀ p₀ p₁ (λ x. Unit {0})))
      (to paste this, add: from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ edit counts.mli 'requires valid' 'requires selected'
  $ check counts.ml
  counts.mli:4:3: V301 read requires selected. Expected the same arguments and a Boolean answer. selected has type int iarray -> int -> int -> bool. This use needs int iarray -> int -> bool.
  [1]
  $ restore index.antt
  $ edit index.ml 'Iarray.get xs i' 'Iarray.get xs i [@@vox.requires valid]'
  $ edit index.mli ' [@@vox.requires valid]' ''
  $ check index.ml
  index.ml:2:33: V301 declare the same [@@vox.requires valid] in index.mli
  [1]
  $ cat > refused.ml <<'EOF'
  > let f x = x [@@vox.requires Foo.g]
  > EOF
  $ check refused.ml
  refused.ml:1:13: V201 expected [@@vox.requires name] with a local function name
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > refused.ml <<'EOF'
  > let f x = x [@@vox.requires missing]
  > EOF
  $ check refused.ml
  refused.ml:1:13: V301 f requires missing. Define the predicate earlier in the implementation.
  [1]
  $ cat > refused.ml <<'EOF'
  > let valid (xs : int iarray) i = 0 <= i && i < Iarray.length xs
  > let selected xs i x = valid xs i && Iarray.get xs i = x
  > let read (xs : int iarray) (i : int) = Iarray.get xs i
  > 
  > let batch xs =
  >   Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
  >     (fun i -> read xs i)
  > 
  > [@@vox.requires valid]
  > EOF
  $ check refused.ml
  refused.ml:9:1: V301 batch requires valid. Expected the same arguments and a Boolean answer. valid has type int iarray -> int -> bool. This use needs int iarray -> bool.
  [1]
  $ change rate.ml 'if room x then step x else' 'step' > unguarded.ml
  $ vox diagnose unguarded.ml --run
  unguarded.ml:8:18: V110 saturate with x = max_int fails because the call to step requires room(max_int). Native test room returned false. Native call produced -4611686018427387904.
  [1]
  $ change rate.ml 'int) = x + 1' 'int) = x' > stationary.ml
  $ vox diagnose stationary.ml --run
  stationary.ml:4:22: V110 step with x = 0 fails because the result violates advanced(0, 0). Native test advanced returned false. Native call produced 0.
  [1]
  $ cat > discard.ml <<'EOF'
  > let positive x = x > 0
  > let keep (x : int) = x [@@vox.requires positive]
  > let f x = let _ = keep x in true
  > EOF
  $ vox diagnose discard.ml --run
  discard.ml:3:19: V110 f with x = 0 fails because the call to keep requires positive(0). Native test positive returned false. Native call produced true.
  [1]
  $ cat > empty.ml <<'EOF'
  > let valid xs i = 0 <= i && i < Iarray.length xs
  > let read xs i = Iarray.get xs i [@@vox.requires valid]
  > let get (xs : bool iarray) = read xs 0
  > EOF
  $ vox diagnose empty.ml --run
  empty.ml:3:30: V110 get with xs = [: :] fails because the call to read requires valid([: :], 0). Native test valid returned false. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > absent.ml <<'EOF'
  > let present (v : int option) = match v with None -> false | Some _ -> true
  > let read (v : int option) = match v with None -> 0 | Some x -> x
  > [@@vox.requires present]
  > let test x = read x
  > EOF
  $ vox diagnose absent.ml --run
  absent.ml:4:14: V110 test with x = None fails because the call to read requires present(None). Native test present returned false. Native call produced 0.
  [1]
  $ cat > excluded.ml <<'EOF'
  > let never (_ : int) = false
  > let step x = x + 1 [@@vox.requires never]
  > let get x = step x
  > EOF
  $ vox diagnose excluded.ml --run
  excluded.ml:3:13: V110 get with x = 0 fails because the call to step requires never(0). Native test never returned false. Native call produced 1.
  [1]
  $ change rate.ml '
  > [@@vox.check]
  > ' '
  > [@@vox.check]
  > let batch xs =
  >   Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
  >     (fun i -> step (Iarray.get xs i))
  > ' > worker.ml
  $ vox diagnose worker.ml --run
  worker.ml:17:15: V110 batch with xs = [: max_int :], callback position 0 fails because the call to step requires room(max_int). Native test room returned false. Native call produced -4611686018427387904.
  [1]
  $ restore counts.mli
  $ edit counts.ml ') = Iarray.get xs i' ') = Iarray.get xs 0'
  $ vox diagnose counts.ml --run
  counts.ml:3:40: V110 read with xs = [: 0; -1 :], i = 1 fails because the result violates selected([: 0; -1 :], 1, 0). Native test selected returned false. Native call produced 0.
  [1]
  $ cat > discard.mli <<'EOF'
  > val f : int -> bool
  > EOF
  $ vox diagnose discard.ml --run
  discard.ml:3:19: V110 f with x = 0 fails because the call to keep requires positive(0). Native call produced true.
  [1]
  $ restore counts.ml
  $ restore index.ml
  $ restore index.mli
  $ run main counts.ml rate.ml index.ml
  32
  $ cp tests/native.ml native.ml
  $ run native counts.ml rate.ml index.ml
  65536 small integers, 7 endpoints, 9 batches and strings passed
  $ check .
  Target rate.ml
  Reused local evidence for 6 claims checked by both AnTT kernels without axioms.
  rate.ml
       1  room  safety by Vox
       2  advanced  safety by Vox
       4  step  contract by Vox
       8  saturate  safety by Vox
      10  forward  property by Vox
      12  undo  contract by Vox
  step requires room ensures advanced
  undo requires room
  Target index.ml
  Reused local evidence for 3 claims checked by both AnTT kernels without axioms.
  index.ml
       1  valid  safety by Vox
       2  read  exact goal proof_read in index.antt:1
       3  find  safety by Vox
  read requires valid
  Target counts.ml
  Reused local evidence for 5 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  counts.ml
       1  valid  safety by Vox
       2  selected  safety by Vox
       3  read  contract by Vox
       5  batch  safety by Vox
       9  correct  property by Vox
  read requires valid ensures selected
