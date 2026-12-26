A quicksort that puts its list in order, and one that doesn't, never ends, or loses a number

  $ vox check doors.ml | head -1
  Both AnTT kernels checked 30 claims without axioms.
  $ try() { sed "s/$1/$2/" doors.ml > broken.ml; vox check broken.ml | head -1; }
  $ try 'sort (up_to door rest) @ door :: sort (after door rest)' 'sort (after door rest) @ door :: sort (up_to door rest)'
  broken.ml:36:27: V110 sort_in_order with doors = [1; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try 'sort (up_to door rest) @' 'sort (up_to door doors) @'
  broken.ml:5:1: V110 sort with doors = [0] never ends, because it calls itself with the same arguments again.
  The model found a counterexample.
  $ try 'd <= door) doors$' 'd < door) doors'
  broken.ml:12:3: V110 up_to_has with door = 0, d = 0, doors = [0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try '@ door :: sort (after door rest)' '@ [ door ]'
  broken.ml:15:28: V110 nothing_lost with d = 0, doors = [-1; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property about a function whose lists or numbers get smaller together, and a false one

  $ cat > turns.ml <<'EOF'
  > let rec turns (a : int list) b = match a with [] -> b | x :: rest -> x :: turns b rest
  > let keeps (k : int) a b = List.mem k (turns a b) = (List.mem k a || List.mem k b) [@@vox.check]
  > let rec upto low high = if low > high then [] else (low : int) :: (if low = max_int then [] else upto (low + 1) high)
  > let inside (k : int) low high = not (List.mem k (upto low high)) || (low <= k && k <= high) [@@vox.check]
  > EOF
  $ vox check turns.ml | head -1
  Both AnTT kernels checked 5 claims without axioms.
  $ sed 's/k a || List/k a \&\& List/' turns.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:2:27: V110 keeps with k = 0, a = [0], b = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/k <= high/k < high/' turns.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:4:33: V110 inside with k = 0, low = 0, high = 0 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

The same for a function on any list, and for one with a precondition

  $ cat > any.ml <<'EOF'
  > let rec turns a b = match a with [] -> b | x :: rest -> x :: turns b rest
  > let same_length a b = List.length (turns a b) = List.length a + List.length b [@@vox.check]
  > let small (n : int) (_ : int list) = 0 <= n && n <= 1000
  > let rec down n l = if n = 0 then l else down (n - 1) (n :: l) [@@vox.requires small]
  > let longer n l = not (small n l) || List.length (down n l) >= List.length l [@@vox.check]
  > EOF
  $ vox check any.ml | head -1
  Both AnTT kernels checked 9 claims without axioms.
  $ sed 's/not (small n l) || //' any.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:5:30: V110 longer with n = -1, l = [] fails because the call to down requires small(-1, []).
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/>= List/> List/' any.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:5:18: V110 longer with n = 0, l = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property about two functions that need each other, and about a call with a constant

  $ cat > group.ml <<'EOF'
  > type token = Quote | Word of int
  > let rec outside (l : token list) = match l with [] -> [] | Word n :: rest -> n :: outside rest | Quote :: rest -> quoted rest
  > and quoted (l : token list) = match l with [] -> [] | Word _ :: rest -> quoted rest | Quote :: rest -> outside rest
  > let shorter l = List.length (outside l) <= List.length l && List.length (quoted l) <= List.length l [@@vox.check]
  > let rec flip (n : int) (up : bool) = if n <= 0 then up else flip (n - 1) (not up)
  > let differ n = flip n true <> flip n false [@@vox.check]
  > EOF
  $ vox check group.ml | head -1
  Both AnTT kernels checked 10 claims without axioms.
  $ sed 's/(quoted l) <=/(quoted l) </' group.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:4:17: V110 shorter with l = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/true <> flip/true = flip/' group.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:6:16: V110 differ with n = 0 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property about one function of a group, or about one value of a flag, needs the same for the others

  $ cat > alone.ml <<'EOF'
  > let rec one (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then x :: two rest else one rest
  > and two (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then two rest else three rest
  > and three (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then three rest else x :: one rest
  > let member k l = not (List.mem k (one l)) || List.mem k l [@@vox.check]
  > let rec every (l : int list) (now : bool) = match l with [] -> [] | x :: rest -> if now then x :: every rest false else every rest true
  > let shorter l = List.length (every l true) <= List.length l [@@vox.check]
  > EOF
  $ vox check alone.ml | head -1
  Both AnTT kernels checked 12 claims without axioms.
  $ sed 's/else x :: one rest/else 7 :: one rest/' alone.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:4:18: V110 member with k = 7, l = [max_int; 0; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/true) <=/true) </' alone.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:6:17: V110 shorter with l = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

An inner function can leave the type of its answer open

  $ cat > untyped.ml <<'EOF'
  > let f (l : int list) =
  >   let rec go (which : int) (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then go which rest else go (1 - which) rest in
  >   go 0 l
  > let law l = List.for_all (fun x -> x > 2) (f l) [@@vox.check]
  > EOF
  $ vox check untyped.ml | head -1
  Both AnTT kernels checked 9 claims without axioms.
