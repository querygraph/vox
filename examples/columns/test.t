Break a postcondition and an independent law, then link the corrected file.

  $ . ../test.sh
  $ hide columns.antt
  $ edit columns.mli ' [@@vox.law]' ''
  $ check columns.ml
  Both AnTT kernels checked 1 claim without axioms.
  columns.ml
       1  same_length (private)  no direct claim
       7  aligned  no direct claim
      10  split  contract by Vox
      16  join  no direct claim
  split ensures aligned
  $ check columns.ml --cases 1
  columns.mli:3:3: V402 split needs 2 cases with 1 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ edit columns.ml ', value :: values' ', tail (value :: values)'
  $ edit columns.ml 'let rec same_length' 'let tail = function [] -> [] | _ :: xs -> xs
  > let rec same_length'
  $ check columns.ml
  columns.mli:3:3: V302 AnTT could not prove aligned ((v₀x₀x₀, v₀x₀x₁) ∷ v₀x₁) (split ((v₀x₀x₀, v₀x₀x₁) ∷ v₀x₁)) ≡ true. RewriteNoOccurrence: in `contract_split`: `simp` found no instance of an equation of the list in the goal `aligned ((v₀x₀x₀, v₀x₀x₁) ∷ v₀x₁) (split ((v₀x₀x₀, v₀x₀x₁) ∷ v₀x₁)) ≡ true`. Run vox model columns.ml --goal split for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose columns.ml --run
  columns.ml:11:1: V110 Columns.aligned ((false, false) :: []) (Columns.split ((false, false) :: [])) returned false. The property requires true.
  [1]
  $ restore columns.ml
  $ edit columns.ml 'join keys values)' 'assemble keys values)
  > 
  > let join keys values =
  >   match keys with
  >   | [] -> []
  >   | k :: [] -> assemble [k] values
  >   | k :: l :: rest -> assemble (l :: k :: rest) values'
  $ edit columns.ml 'let rec join' 'let rec assemble'
  $ check columns.ml
  Both AnTT kernels checked 1 claim without axioms.
  columns.ml
       1  same_length (private)  no direct claim
       7  aligned  no direct claim
      10  split  contract by Vox
      16  assemble (private)  no direct claim
      24  join  no direct claim
  split ensures aligned
  $ restore columns.mli
  $ check columns.ml
  columns.mli:3:27: V301 the signature requires law_split in columns.antt
  [1]
  $ restore columns.antt
  $ check columns.ml
  columns.antt:10:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_split`: computed as far as they go, the two types differ only where one has `join (k ∷ (split rows).0) (v ∷ (split rows).1)`
    (expected) and the other has `(k, v) ∷ join {A₀ = A} {A₁ = B} (split rows).0 (split rows).1` (found)
    expected type `join (split ((k, v) ∷ rows)).0 (split ((k, v) ∷ rows)).1 ≡ (k, v) ∷ rows`, but this has type `(k, v) ∷ join (split rows).0 (split rows).1 ≡ (k, v) ∷ rows`
    `split rows` is stuck on `rows`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore columns.ml
  $ vox model columns.ml --goal split --cases 0
  -- abbrev pub Goal_split : Type 1
  -- Goal_split = (A₀ : Type 0) → (A₁ : Type 0) → (p₀ : (List (A₀ × A₁))) → aligned {A₀ = A₀} {A₁ = A₁} p₀ (split {A₀ = A₀} {A₁ = A₁} p₀) ≡ true
  proof_split : Code.Goal_split
  proof_split A₀ A₁ p₀ = ?
  $ edit columns.antt 'law_split rows)
  > ' 'law_split rows)
  > 
  > proof_split : Code.Goal_split
  > proof_split A B [] = refl
  > proof_split A B ((k, v) ∷ rows) = proof_split A B rows
  > '
  $ check columns.ml --cases 0
  Both AnTT kernels checked 2 claims without axioms.
  columns.ml
       1  same_length (private)  no direct claim
       7  aligned  no direct claim
      10  split  author's law law_split in columns.antt:6, exact goal proof_split in columns.antt:12
      16  join  no direct claim
  split ensures aligned
  $ restore columns.antt
  $ check columns.ml
  Both AnTT kernels checked 2 claims without axioms.
  columns.ml
       1  same_length (private)  no direct claim
       7  aligned  no direct claim
      10  split  contract by Vox, author's law law_split in columns.antt:6
      16  join  no direct claim
  split ensures aligned
  $ run main columns.ml
  oak, elm, oak = 4, 2, 7
  $ cp tests/native.ml native.ml
  $ run native columns.ml
  21845 short tables and 1024 ordered rows passed
