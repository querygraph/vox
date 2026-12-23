Ask for structural induction, then demand preservation as a separate law.

  $ . ../test.sh
  $ hide album.antt
  $ hide album.mli
  $ check album.ml
  Both AnTT kernels checked 1 claim without axioms.
  album.ml
       3  fill  no direct claim
       8  complete  no direct claim
      13  filled  property by Vox
      16  render  no direct claim
  $ check album.ml --cases 2
  album.ml:14:1: V402 filled needs 3 cases with 2 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ vox model album.ml --goal filled --cases 0
  -- abbrev pub Goal_filled : Type 1
  -- Goal_filled = (A₀ : Type 0) → (p₀ : A₀) → (p₁ : (page (Option A₀))) → filled {A₀ = A₀} p₀ p₁ ≡ true
  proof_filled : Code.Goal_filled
  proof_filled A₀ p₀ p₁ = ?
  $ vox model album.ml --goal filled --split --cases 2
  album.ml:14:1: V402 filled needs 3 cases with 2 remaining. Raise --cases or write a proof.
  [2]
  $ vox model album.ml --goal filled --split --cases 3
  -- abbrev pub Goal_filled : Type 1
  -- Goal_filled = (A₀ : Type 0) → (p₀ : A₀) → (p₁ : (page (Option A₀))) → filled {A₀ = A₀} p₀ p₁ ≡ true
  from std.Option use none, some
  from std.Path use refl
  from Code use Tile, Spread
  
  -- Unchecked suggestions. Replace each ? with a proof.
  proof_filled : Code.Goal_filled
  proof_filled A₀ v₀x₀ (Tile none) = ?  -- Try refl
  proof_filled A₀ v₀x₀ (Tile (some v₁x₀x₀)) = ?  -- Try refl
  proof_filled A₀ v₀x₀ (Spread v₁x₀ v₁x₁) = ?  -- Try Prim.simp ((proof_filled A₀ v₀x₀ v₁x₀), (proof_filled A₀ v₀x₀ v₁x₁))
  $ cat > album.antt <<'EOF'
  > from std.Option use none, some
  > from std.Path use refl
  > from Code use Tile, Spread
  > 
  > -- Unchecked suggestions. Replace each ? with a proof.
  > proof_filled : Code.Goal_filled
  > proof_filled A₀ v₀x₀ (Tile none) = ?  -- Try refl
  > proof_filled A₀ v₀x₀ (Tile (some v₁x₀x₀)) = ?  -- Try refl
  > proof_filled A₀ v₀x₀ (Spread v₁x₀ v₁x₁) = ?  -- Try Prim.simp ((proof_filled A₀ v₀x₀ v₁x₀), (proof_filled A₀ v₀x₀ v₁x₁))
  > EOF
  $ check album.ml --cases 0
  album.antt:7:42: V302 Unfinished AnTT goal ? in `proof_filled`
      A₀ : Type 0
      v₀x₀ : A₀
    ⊢ vox.Code.filled v₀x₀ (Tile none) ≡ true  (computed: true ≡ true)
  album.antt:8:57: V302 Unfinished AnTT goal ? in `proof_filled`
      A₀ : Type 0
      v₀x₀ : A₀
      v₁x₀x₀ : A₀
    ⊢ vox.Code.filled v₀x₀ (Tile (some v₁x₀x₀)) ≡ true  (computed: true ≡ true)
  album.antt:9:57: V302 Unfinished AnTT goal ? in `proof_filled`
      A₀ : Type 0
      v₀x₀ : A₀
      v₁x₀ : vox.Code.page (Option A₀)
      v₁x₁ : vox.Code.page (Option A₀)
    ⊢ vox.Code.complete (vox.Code.fill v₀x₀ v₁x₀) && vox.Code.complete (vox.Code.fill v₀x₀ v₁x₁) ≡ true
      (computed from: vox.Code.filled v₀x₀ (Spread v₁x₀ v₁x₁) ≡ true)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > album.antt <<'EOF'
  > from std.Option use none, some
  > from std.Path use refl
  > from Code use Tile, Spread
  > 
  > -- Unchecked suggestions. Replace each ? with a proof.
  > proof_filled : Code.Goal_filled
  > proof_filled A₀ v₀x₀ (Tile none) = refl
  > proof_filled A₀ v₀x₀ (Tile (some v₁x₀x₀)) = refl
  > proof_filled A₀ v₀x₀ (Spread v₁x₀ v₁x₁) = Prim.simp ((proof_filled A₀ v₀x₀ v₁x₀), (proof_filled A₀ v₀x₀ v₁x₁))
  > EOF
  $ check album.ml --cases 0
  Both AnTT kernels checked 1 claim without axioms.
  album.ml
       3  fill  no direct claim
       8  complete  no direct claim
      13  filled  exact goal proof_filled in album.antt:6
      16  render  no direct claim
  $ hide album.antt
  $ edit album.ml ', fill fallback ' ', '
  $ check album.ml
  album.ml:14:1: V302 AnTT could not prove filled v₀x₀ (Spread v₁x₀ v₁x₁) ≡ true. NoProofFound: in `check_filled`: give a proof of that as the last argument, `simp L t` (`simp L ?` shows it as a hole's goal), or add what is missing to the list Run vox model album.ml --goal filled for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose album.ml --run
  [1]
  $ vox diagnose album.ml --run
  album.ml:13:1: V110 Album.filled false (Album.Spread ((Album.Tile None), (Album.Tile None))) returned false. The property requires true.
  [1]
  $ restore album.ml
  $ edit album.ml 'l, fill fallback r' 'r, fill fallback l'
  $ check album.ml
  Both AnTT kernels checked 1 claim without axioms.
  album.ml
       3  fill  no direct claim
       8  complete  no direct claim
      13  filled  property by Vox
      16  render  no direct claim
  $ restore album.mli
  $ check album.ml
  album.mli:3:51: V301 the signature requires law_fill in album.antt
  [1]
  $ restore album.antt
  $ check album.ml
  album.antt:11:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_fill`: as printed, the two types first differ where one has `render` (expected), at the start, and the other has `Spread` (found)
    computed as far as they go, the two types first differ where one has `r` (expected) and the other has `l` (found)
    expected type `render d (fill d (Spread l r)) ≡ render d (Spread l r)`, but this has type `Spread (render d (fill d l)) (render d (fill d r)) ≡ Spread (render d l) (render d r)`
    `fill d l` computes no further: `fill` matches on `l`; `fill d r` computes no further: `fill` matches on `r`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore album.ml
  $ check album.ml
  Both AnTT kernels checked 2 claims without axioms.
  album.ml
       3  fill  author's law law_fill in album.antt:6
       8  complete  no direct claim
      13  filled  property by Vox
      16  render  no direct claim
  $ check album.ml --cases 3
  Both AnTT kernels checked 2 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  album.ml
       3  fill  author's law law_fill in album.antt:6
       8  complete  no direct claim
      13  filled  property by Vox
      16  render  no direct claim
  $ run main album.ml
  complete false -> true
  (oak, (sky, pine))
  $ cp tests/native.ml native.ml
  $ run native album.ml
  34491 layouts and a spine of depth 1500 with both defaults passed
