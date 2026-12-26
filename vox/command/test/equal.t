Two equal lists can take each other's place, also after an answer for one of them is known.

  $ cat > equal.ml <<'EOF'
  > type color = Red | Green
  > type path = Stop | Step of color * bool * int * path
  > let rec add c p = match p with Stop -> Step (c, true, 1, Stop) | Step (d, b, n, rest) -> Step (d, b, n, add c rest)
  > let rec size p = match p with Stop -> 0 | Step (_, _, _, rest) -> let n = size rest in if n < max_int then n + 1 else n
  > let same a b = if a = b then size (add Red (add Green a)) = size (add Red (add Green b)) else true [@@vox.check]
  > let turned (a : path) b = not (a = b && size a > 3) || b = a [@@vox.check]
  > let chain (a : path) b c = not (a = b && b = c) || a = c [@@vox.check]
  > EOF
  $ vox check equal.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

A sort gives the same list for the same elements in another order.

  $ cat > order.ml <<'EOF'
  > let turned (l : int list) = List.sort compare (List.rev l) = List.sort compare l [@@vox.check]
  > let swapped (a : int list) b = List.sort compare (a @ b) = List.sort compare (b @ a) [@@vox.check]
  > EOF
  $ vox check order.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

It changes nothing in a list that is in order.

  $ cat > twice.ml <<'EOF'
  > let rec sorted (l : int list) = match l with a :: (b :: _ as rest) -> a <= b && sorted rest | _ -> true
  > let in_order (l : int list) = sorted (List.sort compare l) [@@vox.check]
  > let stays l = not (sorted l) || List.sort compare l = l [@@vox.check]
  > let twice (l : int list) = List.sort compare (List.sort compare l) = List.sort compare l [@@vox.check]
  > EOF
  $ vox check twice.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

The parts of a list make the whole list again.

  $ cat > chunks.ml <<'EOF'
  > let rec take n (l : int list) = match l with [] -> [] | x :: rest -> if n < 1 then [] else x :: take (n - 1) rest
  > let rec drop n (l : int list) = match l with [] -> [] | _ :: rest -> if n < 1 then l else drop (n - 1) rest
  > let both n l = take n l @ drop n l = l [@@vox.check]
  > let rec chunks n l = match l with
  >   | [] -> []
  >   | x :: rest -> if n < 1 then [] else (x :: take (n - 1) rest) :: chunks n (drop (n - 1) rest)
  > let whole n l = n < 1 || List.concat (chunks n l) = l [@@vox.check]
  > EOF
  $ vox check chunks.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Lists of lists and of records can be compared next to integer arithmetic.

  $ cat > parts.ml <<'EOF'
  > type item = { id : int; big : bool }
  > let rec most (l : item list) = match l with [] -> 0 | x :: rest -> if x.big then max x.id (most rest) else most rest
  > let items (a : item list) b = not (a = b) || most a = most b [@@vox.check]
  > let next (a : int list list) b n = if a = b && n < max_int then n + 1 else n
  > EOF
  $ vox check parts.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Lists of the same length don't have to be equal.

  $ cat > wrong.ml <<'EOF'
  > let same (a : int list) b = not (List.length a = List.length b) || a = b [@@vox.check]
  > EOF
  $ vox check wrong.ml 2>&1 | head -1 | cut -c1-31
  wrong.ml:1:29: V110 same with a
