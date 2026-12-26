A property helps wherever something needs a proof. Here is a precondition.

  $ cat > least.ml <<'EOF'
  > let rec sorted (l : int list) = match l with
  >   | [] | [ _ ] -> true
  >   | a :: (b :: _ as rest) -> a <= b && sorted rest
  > let first (l : int list) = match l with [] -> None | x :: _ -> Some x [@@vox.requires sorted]
  > let in_order (l : int list) = sorted (List.sort compare l) [@@vox.check]
  > let least l = first (List.sort compare l)
  > EOF
  $ vox check least.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

An assertion, and a function that raises an exception for lists of different lengths.

  $ cat > signs.ml <<'EOF'
  > let positive (a : int list) = List.map (fun x -> x > 0) a
  > let as_long a = List.compare_lengths a (positive a) = 0 [@@vox.check]
  > let signs a = List.combine a (positive a)
  > let first a = List.map fst (signs a) = a [@@vox.check]
  > let sure a = assert (List.compare_lengths a (positive a) = 0); 1
  > EOF
  $ vox check signs.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

  $ cat > two.ml <<'EOF'
  > let right (a : int list) b = List.equal Int.equal a b = (a = b) [@@vox.check]
  > let larger (a : int list) b =
  >   if List.compare_lengths a b = 0 then List.map2 (fun x y -> if x > y then x else y) a b else []
  > let short a b = List.length (larger a b) <= List.length a [@@vox.check]
  > EOF
  $ vox check two.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

  $ echo 'let both (a : int list) (b : char list) = List.combine a b' > both.ml
  $ vox check both.ml 2>&1 | head -1
  both.ml:1:43: V110 both with a = [0], b = [] fails because it raises Invalid_argument.

What goes wrong after such a test is reported at its own place.

  $ cat > after.ml <<'EOF'
  > let positive (l : int list) = List.filter (fun x -> x > 0) l
  > let above l = List.for_all (fun x -> x > 0) (positive l) [@@vox.check]
  > let one l = if List.for_all (fun x -> x > 0) (positive l) then 1 else invalid_arg "one"
  > let more l x = one l + x
  > EOF
  $ vox check after.ml 2>&1 | head -1
  after.ml:4:16: V110 more with l = [], x = max_int fails because 1 + max_int wraps to min_int.
