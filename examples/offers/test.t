Cross-check first items and positions on the installed compiler.

  $ . ../test.sh
  $ check quotes.ml
  Both AnTT kernels checked 5 claims without axioms.
  quotes.ml
       1  funded  safety by Vox
       3  affordable  safety by Vox
       7  price  contract by Vox
      12  position  contract by Vox
      17  withdrawn  safety by Vox
  price requires funded first affordable
  position requires funded first affordable
  $ run main quotes.ml
  position 2
  price 30
  under 10 none
  found a withdrawal
  $ cp tests/native.ml native.ml
  $ run native quotes.ml
  27447 answers checked
  $ edit quotes.mli 'price : int -> int iarray -> int option
  >   [@@vox.requires funded]
  >   [@@vox.first affordable]' 'price : int -> int iarray -> int option
  >   [@@vox.requires funded]
  >   '
  $ check quotes.ml
  quotes.ml:10:1: V301 declare the same [@@vox.first affordable] in quotes.mli
  [1]
  $ cat > wrong.ml <<'EOF'
  > let need_pair (xs : int iarray) =
  >   Iarray.length xs >= 2 && Iarray.get xs 0 = 2 && Iarray.get xs 1 = 3
  > let above (xs : int iarray) i =
  >   0 <= i && i < Iarray.length xs && Iarray.get xs i > 2
  > let first (xs : int iarray) =
  >   Iarray.find_opt (fun x -> x >= 2) xs
  > [@@vox.requires need_pair]
  > [@@vox.first above]
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:6:3: V110 first with xs = [: 2; 3 :], search position 0 fails because it returned Some (2) but the first match of above gives Some (3). Native search returned Some (2). Scanning with above gave Some (3).
  [1]
  $ cat > wrong.ml <<'EOF'
  > let pair (xs : int iarray) =
  >   Iarray.length xs >= 2 && Iarray.get xs 0 = Iarray.get xs 1
  > let second (_ : int iarray) i = i = 1
  > let first (xs : int iarray) =
  >   Iarray.find_opt (fun _ -> true) xs
  > [@@vox.requires pair]
  > [@@vox.first second]
  > EOF
  $ check wrong.ml
  wrong.ml:5:3: V302 first needs a proof of the first match of second. This check tries every live position. No failing search was reproduced from the start of the input. Use vox model wrong.ml --goal first for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose wrong.ml --run
  [1]
  $ cat > wrong.ml <<'EOF'
  > let missing (xs : int option iarray) i =
  >   i >= 0 && i < Iarray.length xs &&
  >   (match Iarray.get xs i with Some _ -> false | None -> true)
  > 
  > let first_missing (xs : int option iarray) =
  >   Iarray.find_opt (fun x -> match x with None -> false | Some _ -> false) xs
  > [@@vox.first missing]
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:6:3: V110 first_missing with xs = [: None :], search position 0 fails because it returned None but the first match of missing gives Some (None). Native search returned None. Scanning with missing gave Some (None).
  [1]
  $ cat > wrong.ml <<'EOF'
  > let available (xs : bool option iarray) =
  >   Iarray.length xs >= 1 && (match Iarray.get xs 0 with Some b -> b | None -> false)
  > let never (_ : bool option iarray) (_ : int) = false
  > let first (xs : bool option iarray) =
  >   Iarray.find_opt (fun _ -> true) xs
  > [@@vox.requires available]
  > [@@vox.first never]
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:5:3: V110 first with xs = [: Some (true); None :], search position 0 fails because it returned Some (Some (true)) but the first match of never gives None. Native search returned Some (Some (true)). Scanning with never gave None.
  [1]
  $ cat > flags.ml <<'EOF'
  > let live (_ : int iarray) (_ : int) = true
  > let first (xs : int iarray) = Iarray.find_opt (fun _ -> true) xs
  > [@@vox.first live]
  > EOF
  $ vox model flags.ml --goal first
  -- abbrev pub Goal_first : Type 0
  -- Goal_first =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer ℤ)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Machine.Fits lo₀ hi₀ (p₀.1 j w)) →
  --   Found.Verified (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀)
  -- 
  -- pub finish_first : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer ℤ)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Machine.Fits lo₀ hi₀ (p₀.1 j w)) →
  --   Found.Checks (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀) →
  --   Found.Verified (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀)
  -- finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Found.verify (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀) h₈
  proof_first : Code.Goal_first
  proof_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > flags.antt <<'EOF'
  > proof_first : Code.Goal_first
  > proof_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check flags.ml
  flags.antt:3:95: V302 Unfinished AnTT goal ? in `proof_first`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : vox.Code.Machine.Buffer ℤ
      h₈ : vox.Code.Machine.Le (pos 0) p₀.0
      h₉ : vox.Code.Machine.Le p₀.0 cap₀
      h₁₀ : (j : ℤ) → (w : vox.Code.Machine.Index p₀.0 j) → vox.Code.Machine.Fits lo₀ hi₀ (p₀.1 j w)
      i : ℤ
      live : vox.Code.Machine.Index (vox.Code.Found.indices (vox.Code.first lo₀ hi₀ p₀)).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢   (   (   (x : ℕ)
              × pos 0 +ℤ pos x ≡ i )
          × ( (x : ℕ)
          × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
      × ( vox.Code.Machine.Index p₀.0 i →
            true ≡ true )
      (computed from: ((vox.Code.Found.indices (vox.Code.first lo₀ hi₀ p₀)).1 i).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value true) i))
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > flags.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_first : Code.Goal_first
  > proof_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (live, λ _. refl))
  > EOF
  $ check flags.ml
  Both AnTT kernels checked 2 claims without axioms.
  flags.ml
       1  live  safety by Vox
       2  first  exact goal proof_first in flags.antt:3
  first first live
  $ edit flags.ml ' _ -> true' ' _ -> false'
  $ check flags.ml
  flags.antt:5:108: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_first`: computed as far as they go, the two types are `Path Bool true false` (expected) and `Path Bool true true` (found)
    expected type `(vox.Code.Checked.value false).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value true) i)`, but this has type `true ≡ true`
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore flags.ml
  $ edit flags.ml 'int) = true' 'int) = false'
  $ check flags.ml
  flags.antt:5:108: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_first`: computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    expected type `(vox.Code.Checked.value true).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value false) i)`, but this has type `false ≡ false`
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
