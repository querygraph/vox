List.find, List.assoc and List.nth raise an exception if there is nothing to find. A test in front of them is enough.

  $ cat > shop.ml <<'EOF'
  > let positive x = x > 0
  > let first (l : int list) = if List.exists positive l then List.find positive l else 1
  > let price (l : (string * int) list) name = if List.mem_assoc name l then List.assoc name l else 0
  > let known l name p = price ((name, p) :: l) name = p [@@vox.check]
  > let third (l : int list) = if List.length l > 2 then List.nth l 2 else 0
  > let last (l : int list) = if l <> [] then List.nth l (List.length l - 1) else 0
  > let flags (l : int list) = List.length (List.rev_map (fun x -> x = 0) l) = List.length l [@@vox.check]
  > let itself (o : int option) = Option.equal (fun a b -> a = b) o (Option.join (Some o)) [@@vox.check]
  > EOF
  $ vox check shop.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Char.compare subtracts one code from the other, and compare only says which one is larger.

  $ cat > letters.ml <<'EOF'
  > let order a b = Char.compare a b
  > let same (a : char) = order a a = 0 [@@vox.check]
  > let apart () = order 'a' 'c' = -2 && compare 'a' 'c' = -1 [@@vox.check]
  > let turned (a : char) (b : char) = order a b = - (order b a) [@@vox.check]
  > EOF
  $ vox check letters.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

The test has to be about the same thing.

  $ echo 'let f (l : int list) = if List.exists (fun x -> x > 0) l then List.find (fun x -> x > 1) l else 0' > other.ml
  $ vox check other.ml 2>&1 | head -1
  other.ml:1:63: V110 f with l = [1] fails because it raises Not_found.
  $ echo 'let f (l : int list) n = if 0 <= n && n <= List.length l then List.nth l n else 0' > after.ml
  $ vox check after.ml 2>&1 | head -1
  after.ml:1:63: V110 f with l = [], n = 0 fails because it raises Failure.
