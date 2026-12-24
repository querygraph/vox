Use only the installed command to prove and link a higher-order program.

  $ . ../test.sh
  $ hide pipeline.antt
  $ vox model pipeline.ml --cases 0 --goal keeps_length
  -- abbrev pub Goal_keeps_length : Type 1
  -- Goal_keeps_length = (A₀ : Type 0) → (A₁ : Type 0) → (p₀ : (A₀ → A₁)) → (p₁ : (List A₀)) → keeps_length {A₀ = A₀} {A₁ = A₁} p₀ p₁ ≡ true
  proof_keeps_length : Code.Goal_keeps_length
  proof_keeps_length A₀ A₁ p₀ p₁ = ?
  $ check pipeline.ml
  pipeline.mli:4:59: V301 the signature requires law_once in pipeline.antt
  [1]
  $ restore pipeline.antt
  $ check pipeline.ml --cases 1
  pipeline.mli:2:50: V402 keeps_length needs 2 cases with 1 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ edit pipeline.ml '-> f x :: ' '-> f x :: f x :: '
  $ check pipeline.ml
  pipeline.mli:2:50: V302 AnTT could not prove keeps_length v₀ (v₁x₀ ∷ v₁x₁) ≡ true. RewriteNoOccurrence: in `check_keeps_length`: `simp` found no instance of an equation of the list in the goal `keeps_length v₀ (v₁x₀ ∷ v₁x₁) ≡ true`. `simp` looks at what that computes to: a term that the print shows may have computed away Run vox model pipeline.ml --goal keeps_length for the full goal.
  pipeline.antt:10:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_once`: expected type `once f g (x ∷ xs) ≡ twice f g (x ∷ xs)`, but this has type `g (f x) ∷ once f g xs ≡ g (f x) ∷ twice f g xs`
    computed as far as they go, the two types are `Path (List C) (g (f x) ∷ g (f x) ∷ vox.Code.map {A₁ = C} (λ x₁. g (f x₁)) xs) (g (f x) ∷ g (f x) ∷ g (f x) ∷ g (f x) ∷ vox.Code.map g (vox.Code.map f xs))`
    (expected) and `Path (List C) (g (f x) ∷ vox.Code.map {A₁ = C} (λ x₁. g (f x₁)) xs) (g (f x) ∷ vox.Code.map g (vox.Code.map f xs))` (found)
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose pipeline.ml --run
  pipeline.ml:11:1: V110 Pipeline.keeps_length (fun x -> x) [false] returned false. The property requires true.
  [1]
  $ restore pipeline.ml
  $ edit pipeline.ml 'once f g xs = map (fun x -> g (f x)) xs' 'reorder = function
  >   | [] -> []
  >   | x :: [] -> x :: []
  >   | x :: y :: xs -> y :: x :: xs
  > 
  > let once f g xs = map (fun x -> g (f x)) (reorder xs)'
  $ check pipeline.ml
  pipeline.antt:10:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_once`: expected type `once f g (x ∷ xs) ≡ twice f g (x ∷ xs)`, but this has type `g (f x) ∷ once f g xs ≡ g (f x) ∷ twice f g xs`
    computed as far as they go, the two types differ only where one has `vox.Code.map {A₀ = A} {A₁ = C} (λ x₃. g (f x₃)) (elim xs as (λ x'. List A) [ [] ↦ x ∷ [] | ◌∷◌ x₂ x₃ ↦ x₂ ∷ x ∷ x₃ ])`
    (expected) and the other has `g (f x) ∷ vox.Code.map {A₀ = A} {A₁ = C} (λ x₁. g (f x₁)) (elim xs as (λ x'. List A) [ […[75 bytes]…∷ [] | ◌∷◌ x₂ x₃ ↦ x₂ ∷ x₀ ∷ x₃ ] ])`
    (found)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore pipeline.ml
  $ edit pipeline.ml '-> g (f x)' '-> if true then g (f x) else failwith "stop"'
  $ check pipeline.ml
  pipeline.ml:15:23: V201 next to integer arithmetic, pass a function only to an earlier one of this file without a contract, and prove nothing by hand
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore pipeline.ml
  $ edit pipeline.ml '(fun x -> ' '(fun x -> let _ = ref x in '
  $ check pipeline.ml
  pipeline.ml:15:41: V201 unsupported type Stdlib.ref in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore pipeline.ml
  $ edit pipeline.antt 'law_once f g xs)
  > ' 'law_once f g xs)
  > 
  > proof_keeps_length : Code.Goal_keeps_length
  > proof_keeps_length A B f [] = refl
  > proof_keeps_length A B f (x ∷ xs) = proof_keeps_length A B f xs
  > '
  $ check pipeline.ml --cases 0
  Both AnTT kernels checked 2 claims without axioms.
  pipeline.ml
       1  map  no direct claim
       5  same_length (private)  no direct claim
      11  keeps_length  exact goal proof_keeps_length in pipeline.antt:12
      13  twice  no direct claim
      15  once  author's law law_once in pipeline.antt:6
      17  invert (private)  no direct claim
      19  inverted  no direct claim
      21  defaults  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  keeps_length assumes argument 1 is pure, total, deterministic.
  twice assumes argument 1 is pure, total, deterministic.
  twice assumes argument 2 is pure, total, deterministic.
  once assumes argument 1 is pure, total, deterministic.
  once assumes argument 2 is pure, total, deterministic.
  $ restore pipeline.antt
  $ check pipeline.ml
  Both AnTT kernels checked 2 claims without axioms.
  pipeline.ml
       1  map  no direct claim
       5  same_length (private)  no direct claim
      11  keeps_length  property by Vox
      13  twice  no direct claim
      15  once  author's law law_once in pipeline.antt:6
      17  invert (private)  no direct claim
      19  inverted  no direct claim
      21  defaults  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  keeps_length assumes argument 1 is pure, total, deterministic.
  twice assumes argument 1 is pure, total, deterministic.
  twice assumes argument 2 is pure, total, deterministic.
  once assumes argument 1 is pure, total, deterministic.
  once assumes argument 2 is pure, total, deterministic.
  $ cat > vox.project.json <<'EOF'
  > {"modules":["pipeline.ml"]}
  > EOF
  $ check .
  Target pipeline.ml
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  pipeline.ml
       1  map  no direct claim
       5  same_length (private)  no direct claim
      11  keeps_length  property by Vox
      13  twice  no direct claim
      15  once  author's law law_once in pipeline.antt:6
      17  invert (private)  no direct claim
      19  inverted  no direct claim
      21  defaults  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  keeps_length assumes argument 1 is pure, total, deterministic.
  twice assumes argument 1 is pure, total, deterministic.
  twice assumes argument 2 is pure, total, deterministic.
  once assumes argument 1 is pure, total, deterministic.
  once assumes argument 2 is pure, total, deterministic.
  $ run main .
  off, on, on
  $ cp tests/native.ml native.ml
  $ run native .
  29524 short lists and one list of length 1024 with both defaults passed
