Try a same-typed swap, an incorrect copy and a missing list element.

  $ . ../test.sh
  $ vox model badge.ml --goal closed --cases 0
  -- abbrev pub Goal_closed : Type 1
  -- Goal_closed = (A₀ : Type 0) → (p₀ : (List (badge A₀))) → closed {A₀ = A₀} p₀ ≡ true
  proof_closed : Code.Goal_closed
  proof_closed A₀ p₀ = ?
  $ check badge.ml --cases 36
  Both AnTT kernels checked 7 claims without axioms.
  badge.ml
      10  issue  no direct claim
      12  correct  property by Vox
      16  active (private)  no direct claim
      18  admitted  no direct claim
      20  suspend  author's law law_suspend in badge.antt:9
      22  blocked  property by Vox
      24  unchanged  property by Vox
      28  owner  no direct claim
      30  transfer  author's law law_transfer in badge.antt:13
      32  suspend_all  author's law law_suspend_all in badge.antt:17
      36  owners  no direct claim
      40  denied (private)  no direct claim
      44  closed  exact goal proof_closed in badge.antt:5
  $ check badge.ml --cases 35
  badge.mli:15:34: V402 unchanged needs 12 cases with 11 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ cat > bare.ml <<'EOF'
  > let f x = x
  > EOF
  $ check bare.ml
  V301 Vox check failed. mark a Boolean property with [@@vox.check] or write a law in bare.antt
  [1]
  $ check badge.ml --timeout
  Usage: vox check [--help] [OPTION]… FILE.ml|DIR
  vox: unknown option '--timeout'
  [2]
  $ vox diagnose badge.ml --stdin --run
  badge.ml:1:1: V202 Cannot check this file while badge.mli fails. badge.mli:1:1: V202 Error: The implementation badge.ml does not match the interface badge.cmi: 
         The type role is required but not provided
         File "badge.mli", line 1, characters 0-39: Expected declaration
         The type badge is required but not provided
         File "badge.mli", lines 3-8, characters 0-1: Expected declaration
         The value issue is required but not provided
         File "badge.mli", line 10, characters 0-50: Expected declaration
         The value correct is required but not provided
         File "badge.mli", line 11, characters 0-62: Expected declaration
         The value admitted is required but not provided
         File "badge.mli", line 12, characters 0-31: Expected declaration
         The value suspend is required but not provided
         File "badge.mli", line 13, characters 0-46: Expected declaration
         The value blocked is required but not provided
         File "badge.mli", line 14, characters 0-44: Expected declaration
         The value unchanged is required but not provided
         File "badge.mli", line 15, characters 0-46: Expected declaration
         The value owner is required but not provided
         File "badge.mli", line 16, characters 0-26: Expected declaration
         The value transfer is required but not provided
         File "badge.mli", line 17, characters 0-53: Expected declaration
         The value suspend_all is required but not provided
         File "badge.mli", line 18, characters 0-60: Expected declaration
         The value owners is required but not provided
         File "badge.mli", line 19, characters 0-37: Expected declaration
         The value closed is required but not provided
         File "badge.mli", line 20, characters 0-48: Expected declaration
  [1]
  $ edit badge.ml '= { frozen; current' '= { frozen = current; current = frozen'
  $ check badge.ml
  badge.mli:11:50: V302 AnTT could not prove correct v₀x₀ Visitor false true ≡ true. TypeMismatch: in `check_correct`: computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found) Run vox model badge.ml --goal correct for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose badge.ml --stdin --run
  badge.ml:1:1: V202 Cannot check this file while badge.mli fails. badge.mli:1:1: V202 Error: The implementation badge.ml does not match the interface badge.cmi: 
         The type role is required but not provided
         File "badge.mli", line 1, characters 0-39: Expected declaration
         The type badge is required but not provided
         File "badge.mli", lines 3-8, characters 0-1: Expected declaration
         The value issue is required but not provided
         File "badge.mli", line 10, characters 0-50: Expected declaration
         The value correct is required but not provided
         File "badge.mli", line 11, characters 0-62: Expected declaration
         The value admitted is required but not provided
         File "badge.mli", line 12, characters 0-31: Expected declaration
         The value suspend is required but not provided
         File "badge.mli", line 13, characters 0-46: Expected declaration
         The value blocked is required but not provided
         File "badge.mli", line 14, characters 0-44: Expected declaration
         The value unchanged is required but not provided
         File "badge.mli", line 15, characters 0-46: Expected declaration
         The value owner is required but not provided
         File "badge.mli", line 16, characters 0-26: Expected declaration
         The value transfer is required but not provided
         File "badge.mli", line 17, characters 0-53: Expected declaration
         The value suspend_all is required but not provided
         File "badge.mli", line 18, characters 0-60: Expected declaration
         The value owners is required but not provided
         File "badge.mli", line 19, characters 0-37: Expected declaration
         The value closed is required but not provided
         File "badge.mli", line 20, characters 0-48: Expected declaration
  [1]
  $ restore badge.ml
  $ edit badge.ml 'frozen = true' 'frozen = false'
  $ check badge.ml
  badge.mli:14:32: V302 AnTT could not prove blocked (Make_badge v₀x₀ Member true false) ≡ true. TypeMismatch: in `check_blocked`: as printed, the two types differ only where one has `true` (expected), right after `blocked (Make_badge v₀x₀ Member true false) ≡` Run vox model badge.ml --goal blocked for the full goal.
  badge.antt:7:48: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_closed`: expected type `vox.Code.closed (Make_badge x' x'' x3 x4 ∷ xs) ≡ true`, but this has type `vox.Code.closed xs ≡ true`
    computed as far as they go, the two types differ only where one has `not (x3 && not ((elim x'' as (λ x5. vox.Code.role → Bool) [ vox.Code.Visitor ↦ λ x5. elim x5 a…[498 bytes]…₁) ↦ not (vox.Code.admitted {A₀ = A} x₀) && hx₁ ])`
    (expected) and the other has `elim (suspend_all xs) as (λ x5. Bool) [ [] ↦ true | ◌∷◌ x₀ (x₁ → hx₁) ↦ not (vox.Code.admitted {A₀ = A} x₀) && hx₁ ]` (found)
    `x'`, `x''`, `x3`, `x4` are not in scope here, so what is shown does not paste back as it stands: the text binds them as `_`, at 8:29, 8:31, 8:33 and 8:35; write names there first
    (to paste this, add: from std.Bool use Bool, not, true, ◌&&◌)
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose badge.ml --stdin --run
  badge.ml:1:1: V202 Cannot check this file while badge.mli fails. badge.mli:1:1: V202 Error: The implementation badge.ml does not match the interface badge.cmi: 
         The type role is required but not provided
         File "badge.mli", line 1, characters 0-39: Expected declaration
         The type badge is required but not provided
         File "badge.mli", lines 3-8, characters 0-1: Expected declaration
         The value issue is required but not provided
         File "badge.mli", line 10, characters 0-50: Expected declaration
         The value correct is required but not provided
         File "badge.mli", line 11, characters 0-62: Expected declaration
         The value admitted is required but not provided
         File "badge.mli", line 12, characters 0-31: Expected declaration
         The value suspend is required but not provided
         File "badge.mli", line 13, characters 0-46: Expected declaration
         The value blocked is required but not provided
         File "badge.mli", line 14, characters 0-44: Expected declaration
         The value unchanged is required but not provided
         File "badge.mli", line 15, characters 0-46: Expected declaration
         The value owner is required but not provided
         File "badge.mli", line 16, characters 0-26: Expected declaration
         The value transfer is required but not provided
         File "badge.mli", line 17, characters 0-53: Expected declaration
         The value suspend_all is required but not provided
         File "badge.mli", line 18, characters 0-60: Expected declaration
         The value owners is required but not provided
         File "badge.mli", line 19, characters 0-37: Expected declaration
         The value closed is required but not provided
         File "badge.mli", line 20, characters 0-48: Expected declaration
  [1]
  $ restore badge.ml
  $ edit badge.ml 'b = { b with ' 'b = { b with current = false; '
  $ check badge.ml
  badge.mli:15:34: V302 AnTT could not prove unchanged (Make_badge v₀x₀ Visitor true false) ≡ true. TypeMismatch: in `check_unchanged`: as printed, the two types differ only where one has `true` (expected), right after `unchanged (Make_badge v₀x₀ Visitor true false) ≡` Run vox model badge.ml --goal unchanged for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ restore badge.ml
  $ edit badge.ml ' b :: suspend_all' '_all'
  $ edit badge.ml 'suspend_all = function' "suspend_all (xs : 'a badge list) : 'a badge list = match xs with"
  $ check badge.ml
  badge.antt:21:3: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_suspend_all`: computed as far as they go, the two types differ only where one has `owners (suspend_all xs)`
    (expected) and the other has `x ∷ owners (suspend_all xs)` (found)
    expected type `owners (suspend_all (Make_badge x x'' x3 x4 ∷ xs)) ≡ owners (Make_badge x x'' x3 x4 ∷ xs)`, but this has type `x ∷ owners (suspend_all xs) ≡ x ∷ owners xs`
    `x''`, `x3`, `x4` are not in scope here, so what is shown does not paste back as it stands: the text binds them as `_`, at 21:32, 21:34 and 21:36; write names there first
    `suspend_all xs` computes no further: `suspend_all` matches on `xs`; `owners xs` computes no further: `owners` matches on `xs`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore badge.ml
  $ edit badge.antt 'A [] = refl' 'A [] = ?'
  $ check badge.ml
  badge.antt:6:21: V302 Unfinished AnTT goal ? in `proof_closed`
      A : Type 0
    ⊢ vox.Code.closed {A₀ = A} [] ≡ true  (computed: true ≡ true)
      (to paste this, add: from std.Bool use true)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > refused.ml <<'EOF'
  > type state = {mutable value : bool}
  > let read s = s.value
  > EOF
  $ check refused.ml
  refused.ml:1:15: V201 expected an immutable field without explicit polymorphism
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore badge.antt
  $ check badge.ml
  Both AnTT kernels checked 7 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  badge.ml
      10  issue  no direct claim
      12  correct  property by Vox
      16  active (private)  no direct claim
      18  admitted  no direct claim
      20  suspend  author's law law_suspend in badge.antt:9
      22  blocked  property by Vox
      24  unchanged  property by Vox
      28  owner  no direct claim
      30  transfer  author's law law_transfer in badge.antt:13
      32  suspend_all  author's law law_suspend_all in badge.antt:17
      36  owners  no direct claim
      40  denied (private)  no direct claim
      44  closed  exact goal proof_closed in badge.antt:5
  $ run main badge.ml
  before true false, after false
  Alice, Bob, Alice
  new owner 42
  $ cp tests/native.ml native.ml
  $ run native badge.ml
  12 badges and 22621 lists passed
