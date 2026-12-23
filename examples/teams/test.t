Import the existing Badge implementation and both kinds of AnTT proof.

  $ . ../test.sh
  $ cat > badge.antt <<'EOF'
  > from std.List use List, [], ◌∷◌
  > from std.Path use ◌≡◌, refl, ap
  > from Code use badge, Make_badge, owner, suspend, transfer, suspend_all, owners
  > 
  > proof_closed : Code.Goal_closed
  > proof_closed A [] = refl
  > proof_closed A ((Make_badge _ _ _ _) ∷ xs) = proof_closed A xs
  > 
  > law_suspend : {A : Type 0} → (b : badge A) →
  >   owner (suspend b) ≡ owner b
  > law_suspend (Make_badge _ _ _ _) = refl
  > 
  > law_transfer : {A B : Type 0} → (b : badge A) (y : B) →
  >   owner (transfer b y) ≡ y
  > law_transfer (Make_badge _ _ _ _) _ = refl
  > 
  > law_suspend_all : {A : Type 0} → (xs : List (badge A)) →
  >   owners (suspend_all xs) ≡ owners xs
  > law_suspend_all [] = refl
  > law_suspend_all ((Make_badge x _ _ _) ∷ xs) =
  >   ap (λ ys. x ∷ ys) (law_suspend_all xs)
  > EOF
  $ cat > badge.ml <<'EOF'
  > type role = Visitor | Member | Operator
  > 
  > type 'a badge = {
  >   owner : 'a;
  >   role : role;
  >   current : bool;
  >   frozen : bool;
  > }
  > 
  > let issue owner role current frozen = { frozen; current; owner; role }
  > 
  > let correct owner role current frozen =
  >   let b = issue owner role current frozen in
  >   b.role = role && b.current = current && b.frozen = frozen
  > 
  > let active { frozen; current; _ } = not frozen && current
  > 
  > let admitted b = active b && not (b.role = Visitor)
  > 
  > let suspend b = { b with frozen = true }
  > 
  > let blocked b = not (admitted (suspend b))
  > 
  > let unchanged b =
  >   let after = suspend b in
  >   after.current = b.current && after.role = b.role
  > 
  > let owner b = b.owner
  > 
  > let transfer b owner = { b with owner }
  > 
  > let rec suspend_all = function
  >   | [] -> []
  >   | b :: rest -> suspend b :: suspend_all rest
  > 
  > let rec owners = function
  >   | [] -> []
  >   | b :: rest -> owner b :: owners rest
  > 
  > let rec denied = function
  >   | [] -> true
  >   | b :: rest -> not (admitted b) && denied rest
  > 
  > let closed badges = denied (suspend_all badges)
  > EOF
  $ cat > badge.mli <<'EOF'
  > type role = Visitor | Member | Operator
  > 
  > type 'a badge = {
  >   owner : 'a;
  >   role : role;
  >   current : bool;
  >   frozen : bool;
  > }
  > 
  > val issue : 'a -> role -> bool -> bool -> 'a badge
  > val correct : 'a -> role -> bool -> bool -> bool [@@vox.check]
  > val admitted : 'a badge -> bool
  > val suspend : 'a badge -> 'a badge [@@vox.law]
  > val blocked : 'a badge -> bool [@@vox.check]
  > val unchanged : 'a badge -> bool [@@vox.check]
  > val owner : 'a badge -> 'a
  > val transfer : 'a badge -> 'b -> 'b badge [@@vox.law]
  > val suspend_all : 'a badge list -> 'a badge list [@@vox.law]
  > val owners : 'a badge list -> 'a list
  > val closed : 'a badge list -> bool [@@vox.check]
  > EOF
  $ edit roster.ml 'Badge.blocked' 'Badge.admitted'
  $ check roster.ml --using badge.ml
  roster.ml:11:15: V201 mark a total Boolean data property with [@@vox.check] before lifting it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore roster.ml
  $ edit roster.ml 'closed (Iarray.get groups i' 'closed (Iarray.get groups 0'
  $ edit roster.ml 'get groups i' 'get groups 0'
  $ check roster.ml --using badge.ml
  roster.ml:3:33: V201 apply the data function to the current cell of the input
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore roster.ml
  $ edit badge.antt 'proof_closed A xs' '?'
  $ check roster.ml --using badge.ml
  badge.antt:7:48: V302 Unfinished AnTT goal ? in `proof_closed`
      A : Type 0
      x' : A  (not in scope)
      x'' : vox.Provider.Code.role  (not in scope)
      x3 : Bool  (not in scope)
      x4 : Bool  (not in scope)
      xs : List (badge A)
    ⊢ (elim (suspend_all xs) as (λ x5. Bool) [ [] ↦ true | ◌∷◌ x₀ (x₁ → hx₁) ↦ not (vox.Provider.Code.admitted x₀) && hx₁ ]) ≡ true
      (computed from: vox.Provider.Code.closed (Make_badge x' x'' x3 x4 ∷ xs) ≡ true)
      (to paste this, add: from std.Bool use Bool, not, true, ◌&&◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore badge.antt
  $ edit badge.mli 'val blocked' 'val revoked'
  $ check roster.ml --using badge.ml
  badge.mli:14:1: V202 Error: The implementation badge.ml does not match the interface badge.cmi: 
         The value revoked is required but not provided
         File "badge.mli", line 14, characters 0-44: Expected declaration
  [1]
  $ restore badge.mli
  $ check badge.ml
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
  $ check roster.ml --using badge.ml
  Both AnTT kernels checked 10 claims and 24 scheduler claims without axioms.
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
  roster.ml
       1  freeze  safety by Vox
       5  review  property by Vox
       9  singles  property by Vox
  freeze requires pool on its owning coordinator inside with_pool with no other active batch.
  review requires pool on its owning coordinator inside with_pool with no other active batch.
  $ run main 'roster.ml --using badge.ml'
  [Ari, Sol] false
  [] false
  [Sol] false
  $ cp tests/native.ml native.ml
  $ run native 'roster.ml --using badge.ml'
  2265 teams and 36195 badges passed
