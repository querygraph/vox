A list is in order if each number fits the first one of the rest

  $ cat > upward.ml <<'EOF'
  > let rec upto (low : int) high = if low > high then [] else low :: (if low = max_int then [] else upto (low + 1) high)
  > let rec sorted (l : int list) = match l with a :: (b :: _ as rest) -> a <= b && sorted rest | _ -> true
  > let in_order low high = sorted (upto low high) [@@vox.check]
  > let rec odd (n : int) = if n <= 0 then [] else if n mod 2 = 1 then (n - 1) :: odd (n - 1) else odd (n - 1)
  > let rec falling (l : int list) = match l with a :: (b :: _ as rest) -> a > b && falling rest | _ -> true
  > let downward n = falling (odd n) [@@vox.check]
  > EOF
  $ vox check upward.ml | head -1
  Both AnTT kernels checked 10 claims without axioms.
  $ sed 's/:: (if low/:: low - 1 :: (if low/' upward.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:1:67: V110 upto with low = min_int, high = 0 fails because min_int - 1 wraps to max_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/a > b/a > b \&\& b > 0/' upward.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:6:18: V110 downward with n = 3 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

Split a list by position. The parts make the whole, and the first part stays in order

  $ cat > parts.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let whole n (l : int list) = take n l @ drop n l = l [@@vox.check]
  > let rec sorted (l : int list) = match l with a :: (b :: _ as rest) -> a <= b && sorted rest | _ -> true
  > let front n l = not (sorted l) || sorted (take n l) [@@vox.check]
  > EOF
  $ vox check parts.ml | head -1
  Both AnTT kernels checked 12 claims without axioms.
  $ sed 's/_ -> \[\]/_ -> l/' parts.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:3:30: V110 whole with n = 0, l = [0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/x :: take (n - 1) rest/take (n - 1) rest @ [ x ]/' parts.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:3:30: V110 whole with n = 2, l = [1; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

Sort by position. The parts are shorter, so this ends

  $ cat > halves.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let rec merge (a : int list) b =
  >   match a, b with
  >   | [], l | l, [] -> l
  >   | x :: r, y :: s -> if x <= y then x :: merge r b else y :: merge a s
  > let rec sort l =
  >   match l with
  >   | [] | [ _ ] -> l
  >   | _ -> let half = List.length l / 2 in merge (sort (take half l)) (sort (drop half l))
  > let rec sorted (l : int list) = match l with a :: (b :: _ as rest) -> a <= b && sorted rest | _ -> true
  > let merged a b = not (sorted a && sorted b) || sorted (merge a b) [@@vox.check]
  > let in_order l = sorted (sort l) [@@vox.check]
  > EOF
  $ vox check halves.ml | head -1
  Both AnTT kernels checked 13 claims without axioms.
  $ cat >> halves.ml <<'EOF'
  > let sum a b = List.length (merge a b) = List.length a + List.length b [@@vox.check]
  > let parts n (l : int list) = List.length (take n l) + List.length (drop n l) = List.length l [@@vox.check]
  > let same_length l = List.length (sort l) = List.length l [@@vox.check]
  > EOF
  $ vox check halves.ml | head -1
  Both AnTT kernels checked 16 claims without axioms.
  $ sed 's/ | \[ _ \] -> l/ -> l/' halves.ml > endless.ml; vox check endless.ml | head -1
  endless.ml:7:1: V110 sort with l = [0] never ends, because it calls itself with the same arguments again.
  The model found a counterexample.
  $ cat > chunks.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let rec chunks (n : int) l = if n < 1 then [] else match l with [] -> [] | _ -> take n l :: chunks n (drop n l)
  > EOF
  $ vox check chunks.ml | head -1
  Both AnTT kernels checked 5 claims without axioms.

A rule about the elements of a list, for a function that calls itself

  $ cat > size.ml <<'EOF'
  > let some (l : int list) size = match l with [] -> size = 0 | _ -> size >= 1
  > let rec size (l : int list) = match l with [] -> 0 | _ :: rest -> 1 + size rest [@@vox.ensures some]
  > let joined a b = size (a @ b) = size a + size b [@@vox.check]
  > EOF
  $ vox check size.ml | head -1
  Both AnTT kernels checked 4 claims without axioms.

A list that is built from other values is not the list that was matched, even if its parts have no names

  $ cat > unnamed.ml <<'EOF'
  > let rec put (n : int) (l : int list) =
  >   match l with [] -> [] | _ :: _ -> if n = 12345 then (n + 1) :: put 0 [] else l
  > let rec wrap (n : int) l = if n < 1 then [] else match l with [] -> [] | _ -> [ l ] :: wrap (n - 1) l
  > EOF
  $ vox check unnamed.ml | head -1
  Both AnTT kernels checked 2 claims without axioms.

What is true of all numbers stays true, without a word about `@` or `List.filter`

  $ cat > keeps.ml <<'EOF'
  > let most (p : int) l = List.for_all (fun x -> x <= p) l
  > let rec sort (l : int list) = match l with [] -> [] | (p : int) :: rest -> sort (List.filter (fun x -> x <= p) rest) @ p :: sort (List.filter (fun x -> x > p) rest)
  > let keeps (p : int) l = not (most p l) || most p (sort l) [@@vox.check]
  > EOF
  $ vox check keeps.ml | head -1
  Both AnTT kernels checked 13 claims without axioms.
  $ sed 's/x > p/x >= p + 1/; s/most p (sort l)/most 5 (sort l)/' keeps.ml > broken.ml
  $ vox check broken.ml | head -1
  broken.ml:2:158: V110 sort with l = [max_int; 0] fails because max_int + 1 wraps to min_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property of a sort that has a rule of its own, which helps or not

  $ cat > own.ml <<'EOF'
  > let rec split (l : int list) = match l with [] -> [], [] | x :: rest -> let a, b = split rest in x :: b, a
  > let rec merge (a : int list) (b : int list) = match a, b with [], l | l, [] -> l | x :: r, y :: s -> if x <= y then x :: merge r b else y :: merge a s
  > let rec sorted (l : int list) = match l with x :: (y :: _ as rest) -> x <= y && sorted rest | _ -> true
  > let merges a b = not (sorted a && sorted b) || sorted (merge a b) [@@vox.check]
  > let right (_ : int list) r = sorted r
  > let rec sort l = match l with [] | [ _ ] -> l | _ -> let a, b = split l in merge (sort a) (sort b)
  > [@@vox.ensures right]
  > let len1 a b = List.length (merge a b) = List.length a + List.length b [@@vox.check]
  > let len2 (l : int list) = let a, b = split l in List.length a + List.length b = List.length l [@@vox.check]
  > let keeps l = List.length (sort l) = List.length l [@@vox.check]
  > EOF
  $ vox check own.ml | head -1
  Both AnTT kernels checked 12 claims without axioms.
  $ sed 's/(sort l) = List.length l/(sort l) <= 2/' own.ml > broken.ml
  $ vox check broken.ml | head -1
  broken.ml:10:15: V110 keeps with l = [0; 0; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
