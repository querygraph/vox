Require every reached direct call to satisfy its contract.

  $ . ../test.sh
  $ hide inbox.antt
  $ edit inbox.mli ' [@@vox.law]' ''
  $ check inbox.ml
  Both AnTT kernels checked 4 claims without axioms.
  inbox.ml
       1  ready  no direct claim
       3  supplied  no direct claim
       7  first  contract by Vox
      11  peek  call conditions by Vox
      14  safe  property by Vox
      17  map  no direct claim
      21  heads  no direct claim
      23  suffixes  call conditions by Vox
      27  wrap  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  peek calls first at 12:20 under ready.
  safe calls first at 15:33 under ready.
  suffixes calls first at 25:16 under ready.
  first requires ready ensures supplied
  $ check inbox.ml --cases 7
  inbox.ml:25:16: V402 suffixes needs 2 cases with 1 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ restore inbox.mli
  $ edit inbox.ml ' = Some x
  > ' ' = Some x
  > let touch xs = let _ = first xs in true
  > '
  $ edit inbox.mli "'a -> 'a option
  > " "'a -> 'a option
  > val touch : 'a list -> bool
  > "
  $ edit inbox.mli ' [@@vox.law]' ''
  $ check inbox.ml
  inbox.ml:28:24: V302 AnTT could not prove admit₀touch [] ≡ true. TypeMismatch: in `calls_touch`: expected type `admit₀touch {A₀ = A₀} [] ≡ true`, but this has type `admit₀touch {A₀ = A₀} [] ≡ admit₀touch {A₀ = A₀} []` Check calls where first requires ready. Run vox model inbox.ml --goal touch for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose inbox.ml --run
  [1]
  $ vox diagnose inbox.ml --run
  inbox.ml:28:24: V110 (let _ = Inbox.touch [] in Inbox.ready []) returned false. first requires ready.
  [1]
  $ restore inbox.ml
  $ restore inbox.mli
  $ edit inbox.ml 'not (ready xs) || supplied xs (first' 'supplied xs (first xs) || not (ready'
  $ edit inbox.mli ' [@@vox.law]' ''
  $ check inbox.ml
  inbox.mli:6:28: V302 AnTT could not prove ◌&&◌ (admit₀safe []) (safe []) ≡ true. TypeMismatch: in `check_safe`: as printed, the two types differ only where one has `true` (expected), right after `admit₀safe {A₀ = A₀} [] && safe {A₀ = A₀} [] ≡` Check calls where first requires ready. Run vox model inbox.ml --goal safe for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ restore inbox.ml
  $ edit inbox.ml '= map peek' '= map first'
  $ check inbox.ml
  inbox.ml:21:24: V201 wrap this restricted function in a checked, total helper before passing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore inbox.ml
  $ edit inbox.ml '= map peek' '= map (fun ys -> first ys)'
  $ check inbox.ml
  inbox.ml:21:24: V201 put restricted calls in a named helper with a checked domain
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore inbox.ml
  $ edit inbox.ml 'first (x :: xs)' 'let _ = first (x :: xs) in drop x'
  $ edit inbox.ml 'let ready ' "let drop (_ : 'a) : 'a option = None
  > let ready "
  $ check inbox.ml
  Both AnTT kernels checked 4 claims without axioms.
  inbox.ml
       1  drop (private)  no direct claim
       2  ready  no direct claim
       4  supplied  no direct claim
       8  first  contract by Vox
      12  peek  call conditions by Vox
      15  safe  property by Vox
      18  map  no direct claim
      22  heads  no direct claim
      24  suffixes  call conditions by Vox
      28  wrap  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  peek calls first at 13:20 under ready.
  safe calls first at 16:33 under ready.
  suffixes calls first at 26:24 under ready.
  first requires ready ensures supplied
  $ restore inbox.mli
  $ check inbox.ml
  inbox.mli:9:42: V301 the signature requires law_suffixes in inbox.antt
  [1]
  $ restore inbox.antt
  $ check inbox.ml
  inbox.antt:10:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_suffixes`: computed as far as they go, the two types differ only where one has `none` (expected) and the other has `some x` (found)
    expected type `suffixes (x ∷ xs) ≡ map (wrap {A₀ = A}) (x ∷ xs)`, but this has type `some x ∷ suffixes xs ≡ some x ∷ map (wrap {A₀ = A}) xs`
    `map (wrap {A₀ = A}) xs` computes no further: `map` matches on `xs`
    (to paste this, add: from std.Option use none)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore inbox.ml
  $ vox model inbox.ml --goal peek --cases 0
  -- abbrev pub Goal_peek : Type 1
  -- Goal_peek = (A₀ : Type 0) → (p₀ : (List A₀)) → admit₀peek {A₀ = A₀} p₀ ≡ true
  proof_peek : Code.Goal_peek
  proof_peek A₀ p₀ = ?
  $ edit inbox.antt 'law_suffixes xs)
  > ' 'law_suffixes xs)
  > 
  > proof_peek : Code.Goal_peek
  > proof_peek A [] = refl
  > proof_peek A (x ∷ xs) = refl
  > '
  $ check inbox.ml --cases 6
  Both AnTT kernels checked 5 claims without axioms.
  inbox.ml
       1  ready  no direct claim
       3  supplied  no direct claim
       7  first  contract by Vox
      11  peek  exact goal proof_peek in inbox.antt:12
      14  safe  property by Vox
      17  map  no direct claim
      21  heads  no direct claim
      23  suffixes  call conditions by Vox, author's law law_suffixes in inbox.antt:7
      27  wrap  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  peek calls first at 12:20 under ready.
  safe calls first at 15:33 under ready.
  suffixes calls first at 25:16 under ready.
  first requires ready ensures supplied
  $ cat > queue.antt <<'EOF'
  > from std.List use [], ◌∷◌
  > from std.Path use refl
  > 
  > proof_last : Code.Goal_last
  > proof_last A [] = refl
  > proof_last A (x ∷ []) = refl
  > proof_last A (x ∷ y ∷ rest) = refl
  > EOF
  $ cat > queue.ml <<'EOF'
  > let ready = function [] -> false | _ :: _ -> true
  > let first = function [] -> None | x :: _ -> Some x [@@vox.requires ready]
  > let empty xs = let _ = first xs in None [@@vox.requires ready]
  > let rec last = function
  >   | [] -> None
  >   | x :: xs -> (match xs with [] -> Some x | _ :: _ -> last xs)
  > [@@vox.requires ready]
  > EOF
  $ check queue.ml
  Both AnTT kernels checked 2 claims without axioms.
  queue.ml
       1  ready  no direct claim
       2  first  no direct claim
       3  empty  call conditions by Vox
       4  last  exact goal proof_last in queue.antt:4
  empty calls first at 3:24 under ready.
  last calls last at 6:56 under ready.
  first requires ready
  empty requires ready
  last requires ready
  $ restore inbox.antt
  $ check inbox.ml
  Both AnTT kernels checked 5 claims without axioms.
  inbox.ml
       1  ready  no direct claim
       3  supplied  no direct claim
       7  first  contract by Vox
      11  peek  call conditions by Vox
      14  safe  property by Vox
      17  map  no direct claim
      21  heads  no direct claim
      23  suffixes  call conditions by Vox, author's law law_suffixes in inbox.antt:7
      27  wrap  no direct claim
  map assumes argument 1 is pure, total, deterministic.
  peek calls first at 12:20 under ready.
  safe calls first at 15:33 under ready.
  suffixes calls first at 25:16 under ready.
  first requires ready ensures supplied
  $ run main inbox.ml
  -, oak, elm
  oak, pine, oak
  $ cp tests/native.ml native.ml
  $ run native inbox.ml
  29524 short queues and one queue of length 1024 passed
