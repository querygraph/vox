Start with an installed Vox, two ordinary modules and a blank directory.

  $ . ../test.sh
  $ check channel.ml
  Both AnTT kernels checked 2 claims without axioms.
  channel.ml
       3  usable  no direct claim
       5  value  no direct claim
       7  present  no direct claim
       9  agrees  property by Vox
      12  prefer  no direct claim
      14  available  property by Vox
  $ check channel.ml --cases 6
  channel.ml:15:1: V402 available needs 4 cases with 3 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ vox diagnose channel.ml --stdin --run
  channel.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f a = match a with None -> false | Some _ -> true [@@vox.check]
  > EOF
  $ check bad.ml
  bad.ml:1:55: V302 AnTT could not prove f none ≡ true. TypeMismatch: in `check_f`: expected type `f {A₀ = A₀} none ≡ true`, but this has type `f {A₀ = A₀} none ≡ f {A₀ = A₀} none` Run vox model bad.ml --goal f for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose bad.ml --run
  [1]
  $ cat > opaque.ml <<'EOF'
  > let f _ = true [@@vox.check]
  > let pair (_, _) = true [@@vox.check]
  > let spine = function [] -> true | _ :: _ -> true [@@vox.check]
  > EOF
  $ check opaque.ml
  Both AnTT kernels checked 3 claims without axioms.
  opaque.ml
       1  f  property by Vox
       2  pair  property by Vox
       3  spine  property by Vox
  $ hide pack.antt
  $ edit pack.mli ' [@@vox.law]' ''
  $ check pack.ml
  Both AnTT kernels checked 1 claim without axioms.
  pack.ml
       1  compact  no direct claim
       6  ready (private)  no direct claim
      11  full  property by Vox
      13  contents  no direct claim
  $ check pack.ml --cases 2
  pack.mli:2:35: V402 full needs 3 cases with 2 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ vox model pack.ml --goal full --cases 0
  -- abbrev pub Goal_full : Type 1
  -- Goal_full = (A₀ : Type 0) → (p₀ : (List (Option A₀))) → full {A₀ = A₀} p₀ ≡ true
  proof_full : Code.Goal_full
  proof_full A₀ p₀ = ?
  $ cat > pack.antt <<'EOF'
  > proof_full : Code.Goal_full
  > proof_full A₀ p₀ = ?
  > EOF
  $ check pack.ml
  pack.antt:2:24: V302 Unfinished AnTT goal ? in `proof_full`
      A₀ : Type 0
      p₀ : List (Option A₀)
    ⊢ vox.Code.full p₀ ≡ true
      (unfolded:
        Path Bool (elim (vox.Code.compact p₀) as (λ x. Bool) [ [] ↦ true | ◌∷◌ x (w₁ → hw₁) ↦ (elim x as (λ x'. List (Option A₀) → Bool →
          Bool) [ none ↦ λ w₁' hw₁'. false | some w₁' ↦ λ x₀ hw₁'. hw₁' ]) w₁ hw₁ ]) true)
      (`vox.Code.compact p₀` computes no further: `vox.Code.compact` matches on `p₀`)
      (to paste this, add: from std.Bool use Bool, false, true; from std.List use List, [], ◌∷◌; from std.Option use Option, none, some; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > pack.antt <<'EOF'
  > proof_full : Code.Goal_full → Code.Goal_full
  > proof_full h = h
  > EOF
  $ check pack.ml
  V301 Vox check failed. proof_full must have exactly the generated type Code.Goal_full
  [1]
  $ cat > pack.antt <<'EOF'
  > axiom x : Code.Goal_full
  > proof_full : Code.Goal_full
  > proof_full = x
  > EOF
  $ check pack.ml
  pack.antt:1:7: V301 Vox requires a proof of x and rejects axioms
  [1]
  $ restore pack.antt
  $ edit pack.antt 'mod _ {A : Type 0} where
  >   law_compact : (xs : List (Option A)) →
  >     contents (compact xs) ≡ contents xs
  >   law_compact [] = refl
  >   law_compact (none ∷ xs) = law_compact xs
  >   law_compact ((some x) ∷ xs) =
  >     ap (λ ys. x ∷ ys) (law_compact xs)
  > ' ''
  $ edit pack.ml 'x :: rest -> Some x ::' '_ :: rest ->'
  $ edit pack.ml 'compact = function' "compact (xs : 'a option list) : 'a option list = match xs with"
  $ check pack.ml --cases 0
  Both AnTT kernels checked 1 claim without axioms.
  pack.ml
       1  compact  no direct claim
       6  ready (private)  no direct claim
      11  full  exact goal proof_full in pack.antt:6
      13  contents  no direct claim
  $ restore pack.mli
  $ check pack.ml
  pack.mli:1:48: V301 the signature requires law_compact in pack.antt
  [1]
  $ restore pack.antt
  $ check pack.ml
  pack.antt:17:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_compact`: computed as far as they go, the two types differ only where one has `contents (compact xs)`
    (expected) and the other has `x ∷ contents (compact xs)` (found)
    expected type `contents (compact (some x ∷ xs)) ≡ contents (some x ∷ xs)`, but this has type `x ∷ contents (compact xs) ≡ x ∷ contents xs`
    `compact xs` computes no further: `compact` matches on `xs`; `contents xs` computes no further: `contents` matches on `xs`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore pack.ml
  $ vox diagnose pack.ml --stdin --run
  pack.ml:1:1: V202 Cannot check this file while pack.mli fails. pack.mli:1:1: V202 Error: The implementation pack.ml does not match the interface pack.cmi: 
         The value compact is required but not provided
         File "pack.mli", line 1, characters 0-58: Expected declaration
         The value full is required but not provided
         File "pack.mli", line 2, characters 0-47: Expected declaration
         The value contents is required but not provided
         File "pack.mli", line 3, characters 0-40: Expected declaration
  [1]
  $ vox diagnose pack.ml --run
  pack.ml:11:1: V303 Run vox check pack.ml to check proof_full with AnTT.
  $ check pack.ml --cases 0
  Both AnTT kernels checked 2 claims without axioms.
  pack.ml
       1  compact  author's law law_compact in pack.antt:12
       6  ready (private)  no direct claim
      11  full  exact goal proof_full in pack.antt:6
      13  contents  no direct claim
  $ check . --cases 7
  Target channel.ml
  Both AnTT kernels checked 2 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  channel.ml
       3  usable  no direct claim
       5  value  no direct claim
       7  present  no direct claim
       9  agrees  property by Vox
      12  prefer  no direct claim
      14  available  property by Vox
  Target pack.ml
  Both AnTT kernels checked 2 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  pack.ml
       1  compact  author's law law_compact in pack.antt:12
       6  ready (private)  no direct claim
      11  full  exact goal proof_full in pack.antt:6
      13  contents  no direct claim
  $ run main .
  full true, values oak, oak
  $ cp tests/native.ml native.ml
  $ run native .
  all 9841 short lists and two extra cases passed
  $ edit pack.antt 'law_compact xs)
  > ' 'law_compact xs)
  > -- proof edit
  > '
  $ check . --cases 7
  Target channel.ml
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  channel.ml
       3  usable  no direct claim
       5  value  no direct claim
       7  present  no direct claim
       9  agrees  property by Vox
      12  prefer  no direct claim
      14  available  property by Vox
  Target pack.ml
  Both AnTT kernels checked 2 claims without axioms.
  pack.ml
       1  compact  author's law law_compact in pack.antt:12
       6  ready (private)  no direct claim
      11  full  exact goal proof_full in pack.antt:6
      13  contents  no direct claim
