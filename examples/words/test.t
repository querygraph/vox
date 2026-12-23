Two workers fill one array

  $ . ../test.sh
  $ check words.ml
  Both AnTT kernels checked 4 claims and 30 scheduler claims without axioms.
  words.ml
       1  begins  safety by Vox
       6  mark  contract by Vox
      20  direct  contract by Vox
      25  per_item  contract by Vox
  mark requires pool on its owning coordinator inside with_pool with no other active batch.
  per_item requires pool on its owning coordinator inside with_pool with no other active batch.
  mark ensures_each begins
  direct ensures_each begins
  per_item ensures_each begins
  $ run main words.ml
  0
  4
  10
  $ cp tests/native.ml native.ml
  $ run native words.ml
  2119 boundaries passed

Each function can be checked by itself

  $ check words.ml --only direct
  Both AnTT kernels checked 2 claims without axioms.
  words.ml
       1  begins  safety by Vox
      20  direct  contract by Vox
  Native dependencies of the whole file: aurox.cmx, aurox__Parallel.cmx, aurox__Scheduler.cmx
  Words selects direct. Checked source includes begins, direct.
    Export begins at interface line 1 is included.
    Export mark at interface line 3 is outside the proof.
    Export direct at interface line 6 is included.
    Export per_item at interface line 9 is outside the proof.
    mark at line 6 is outside the proof.
    per_item at line 25 is outside the proof.
  direct ensures_each begins
  $ check words.ml --only per_item
  Both AnTT kernels checked 2 claims and 24 scheduler claims without axioms.
  words.ml
       1  begins  safety by Vox
      25  per_item  contract by Vox
  Native dependencies of the whole file: aurox.cmx, aurox__Parallel.cmx, aurox__Scheduler.cmx
  Words selects per_item. Checked source includes begins, per_item.
    Export begins at interface line 1 is included.
    Export mark at interface line 3 is outside the proof.
    Export direct at interface line 6 is outside the proof.
    Export per_item at interface line 9 is included.
    mark at line 6 is outside the proof.
    direct at line 20 is outside the proof.
  per_item requires pool on its owning coordinator inside with_pool with no other active batch.
  per_item ensures_each begins

A range that leaves a gap, one that overlaps, a fixed place, no write, and a read of the output

  $ cp words.ml changed.ml
  $ edit changed.ml 'to hi - 1' 'to hi - 2'
  $ vox diagnose changed.ml
  changed.ml:11:23: V201 stop at the upper bound minus one. The upper bound belongs to the next range or is past the end
  [1]
  $ restore changed.ml
  $ edit changed.ml 'to hi - 1' 'to hi'
  $ vox diagnose changed.ml
  changed.ml:11:23: V201 stop at the upper bound minus one. The upper bound belongs to the next range or is past the end
  [1]
  $ restore changed.ml
  $ edit changed.ml 'out.(i) <- false' 'out.(0) <- false'
  $ vox diagnose changed.ml
  changed.ml:12:43: V201 use the loop index as the destination
  [1]
  $ restore changed.ml
  $ edit changed.ml 'out.(i) <- false' '()'
  $ vox diagnose changed.ml
  changed.ml:12:38: V201 write the current slot on every branch of the loop
  [1]
  $ restore changed.ml
  $ edit changed.ml 'out.(i) <- true' 'out.(i) <- out.(0)'
  $ vox diagnose changed.ml
  changed.ml:13:41: V201 unsupported callee Stdlib.Array.get in a pure module
  [1]

With one position in each range, a second word that isn't there and a read past the end

  $ restore changed.ml
  $ edit changed.ml 'let mark pool blank' 'let mark blank'
  $ edit changed.ml 'map ~pool ~jobs:8 ~grain:256' 'map ~jobs:8 ~grain:1'
  $ edit changed.ml 'else out.(i) <- Iarray.get blank (i - 1)' 'else out.(i) <- true'
  $ vox diagnose changed.ml --run
  changed.ml:7:3: V110 mark with blank = [: false; false :], output slot 1 in range [1, 2) fails because the result violates begins([: false; false :], 1, true). Native test begins returned false. Native call produced true.
  [1]
  $ vox diagnose changed.ml --run --max-elements 7
  changed.ml:7:3: V110 mark with blank = [: false; false :], output slot 1 in range [1, 2) fails because the result violates begins([: false; false :], 1, true). Native replay needs 8 elements. Raise --max-elements to run it.
  [1]
  $ edit changed.ml 'else out.(i) <- true
  >         done' 'else out.(i) <- Iarray.get blank (i + 1)
  >         done'
  $ vox diagnose changed.ml --run
  changed.ml:14:27: V110 mark with blank = [: false; false :], output slot 1 in range [1, 2) fails because index 2 is outside an array of length 2. The first failing range contains slot 1. No copy is returned. Native call produced Invalid_argument "index out of bounds".
  [1]

A fresh batch without a pool, with a proof by hand

  $ cat > flags.ml <<'EOF'
  > let all (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   let _ = Aurox.Scheduler.map ~jobs:4 ~grain:3 (Iarray.length xs)
  >     (fun lo hi -> for i = lo to hi - 1 do out.(i) <- true done) in
  >   Iarray.of_array out
  > [@@vox.check]
  > EOF
  $ vox model flags.ml --goal all > flags.antt
  $ check flags.ml
  flags.antt:33:93: V302 Unfinished AnTT goal ? in `proof_all`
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
      live : vox.Code.Machine.Index (vox.Code.all lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢ ((vox.Code.all lo₀ hi₀ p₀).1 i).0 (vox.Code.Direct.each (λ b. b ≡ true) i)  (computed: true ≡ true)
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ { echo 'from std.Path use refl'; echo; sed 's/?/refl/' flags.antt; } > whole && mv whole flags.antt
  $ check flags.ml
  Both AnTT kernels checked 1 claim and 30 scheduler claims without axioms.
  flags.ml
       1  all  exact goal proof_all in flags.antt:33
  $ cat > one.ml <<'EOF'
  > let () =
  >   List.iter (fun n ->
  >     let mask = Flags.all (Iarray.init n Fun.id) in
  >     if Iarray.length mask <> n || not (Iarray.for_all Fun.id mask) then failwith "missing")
  >     [0; 1; 2; 3; 4; 7; 31; 1001];
  >   print_endline "fresh"
  > EOF
  $ run one flags.ml
  fresh
  $ edit flags.ml '<- true' '<- false'
  $ check flags.ml
  flags.antt:35:93: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_all`: expected type `((vox.Code.all lo₀ hi₀ p₀).1 i).0 (vox.Code.Direct.each {A = Bool} (λ b. b ≡ true) i)`, but this has type `false ≡ false`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]

A program can call what its project leaves outside the proof

  $ sed '1i\
  > [@@@vox.only direct]
  > s/\[@@vox.ensures_each begins\]//' words.ml > subset.ml
  $ echo '{"modules": ["subset.ml"]}' > vox.project.json
  $ check .
  Target subset.ml
  Both AnTT kernels checked 1 claim without axioms.
  subset.ml
      21  direct  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  Native dependencies of the whole file: aurox.cmx, aurox__Parallel.cmx, aurox__Scheduler.cmx
  Subset selects direct. Checked source includes direct.
    begins at line 2 is outside the proof.
    mark at line 7 is outside the proof.
    per_item at line 26 is outside the proof.
  $ sed s/Words/Subset/ main.ml > outside.ml
  $ run outside .
  0
  4
  10
