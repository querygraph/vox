Universe levels, as in the kernel of LeanOx. The three functions are copied from its lib/level.ml
without a change. A level that the kernel calls positive is worth more than zero, and `maximum` is
worth the larger of the two, also where it takes a shortcut. `imax` keeps the worth of `Imax`.

  $ cat > level.ml <<'EOF'
  > type t = Zero | Param of string | Succ of t | Max of t * t | Imax of t * t
  > 
  > let rec positive = function
  >   | Succ _ -> true
  >   | Max (a,b) -> positive a || positive b
  >   | Imax (_,b) -> positive b
  >   | _ -> false
  > 
  > let maximum a b =
  >   if a = Zero || a = b then b else if b = Zero then a else Max (a,b)
  > 
  > let imax a b =
  >   if b = Zero || a = Zero || a = Succ Zero || a = b then b
  >   else if positive b then maximum a b else Imax (a,b)
  > 
  > type nat = O | S of nat
  > let some = function O -> false | S _ -> true
  > let rec value (name : string) = function [] -> O | (n, v) :: rest -> if n = name then v else value name rest
  > let rec larger a b = match a, b with O, n -> n | n, O -> n | S a, S b -> S (larger a b)
  > let rec worth l = function
  >   | Zero -> O
  >   | Param p -> value p l
  >   | Succ a -> S (worth l a)
  >   | Max (a, b) -> larger (worth l a) (worth l b)
  >   | Imax (a, b) -> (match worth l b with O -> O | S _ as n -> larger (worth l a) n)
  > let same a = larger a a = a [@@vox.check]
  > let right a = larger a O = a [@@vox.check]
  > let either a b = some (larger a b) = (some a || some b) [@@vox.check]
  > let above l a = not (positive a) || some (worth l a) [@@vox.check]
  > let maximum_right l a b = worth l (maximum a b) = larger (worth l a) (worth l b) [@@vox.check]
  > let imax_right l a b = worth l (imax a b) = worth l (Imax (a, b)) [@@vox.check]
  > EOF
  $ vox check level.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 17 claims without axioms.
  level.ml
       3  positive  safety by Vox
       9  maximum  safety by Vox
      12  imax  safety by Vox
      17  some  safety by Vox
      18  value  safety by Vox
      19  larger  safety by Vox
      20  worth  safety by Vox
      26  same  property by Vox
      27  right  property by Vox
      28  either  property by Vox
      29  above  property by Vox
      30  maximum_right  property by Vox
      31  imax_right  property by Vox

Equal values have equal answers, also if their type has many constructors.

  $ cat > shapes.ml <<'EOF'
  > type t = Dot | Line of int | Grow of t | Both of t * t | Either of t * t
  > let rec size by = function
  >   | Dot -> 1
  >   | Line n -> n
  >   | Grow a -> size by a
  >   | Both (a, b) -> max (size by a) (size by b)
  >   | Either (a, b) -> if by then size by a else size by b
  > let one by (a : t) b = not (a = b) || size by a = size by b [@@vox.check]
  > let two by (a : t) b = not (a = b) || max (size by a) (size by b) = size by a [@@vox.check]
  > EOF
  $ vox check shapes.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 4 claims without axioms.
  shapes.ml
       2  size  safety by Vox
       8  one  property by Vox
       9  two  property by Vox

If two values with the same constructor are equal, so are their parts.

  $ cat > parts.ml <<'EOF'
  > type nat = O | S of nat
  > type tree = Leaf | Node of tree * int * tree
  > let one a b = not (S a = S b) || a = b [@@vox.check]
  > let rec size = function Leaf -> O | Node (l, _, _) -> S (S (size l))
  > let two a (n : int) b c (m : int) d = not (Node (a, n, b) = Node (c, m, d)) || size a = size c [@@vox.check]
  > let three a (n : int) b = not (Leaf = Node (a, n, b)) [@@vox.check]
  > let rec larger a b = match a, b with O, n -> n | n, O -> n | S a, S b -> S (larger a b)
  > let four a b c = not (c = S a && c = S b) || larger a c = larger b c [@@vox.check]
  > EOF
  $ vox check parts.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 8 claims without axioms.
  parts.ml
       3  one  property by Vox
       4  size  safety by Vox
       5  two  property by Vox
       6  three  property by Vox
       7  larger  safety by Vox
       8  four  property by Vox

Two strings that compare equal are the same string, and so are values that contain them.

  $ cat > names.ml <<'EOF'
  > let rec count (s : string) i = if i <= 0 || i > String.length s then 0 else if s.[i - 1] = 'a' then 1 else count s (i - 1)
  > let one (a : string) (b : string) i = not (a = b) || count a i = count b i [@@vox.check]
  > let rec known (name : string) = function [] -> false | n :: rest -> n = name || known name rest
  > let two (a : string) b l = not (a = b) || known a l = known b l [@@vox.check]
  > type t = Name of string | Pair of t * t | Not of t
  > let rec depth = function Name _ -> 0 | Pair (a, b) -> max (depth a) (depth b) | Not a -> depth a
  > let three (a : t) b = not (a = b) || depth a = depth b [@@vox.check]
  > EOF
  $ vox check names.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 9 claims without axioms.
  names.ml
       1  count  safety by Vox
       2  one  property by Vox
       3  known  safety by Vox
       4  two  property by Vox
       6  depth  safety by Vox
       7  three  property by Vox

The same length isn't enough.

  $ cat > lengths.ml <<'EOF'
  > let rec count (s : string) i = if i <= 0 || i > String.length s then 0 else if s.[i - 1] = 'a' then 1 else count s (i - 1)
  > let one (a : string) (b : string) i = not (String.length a = String.length b) || count a i = count b i [@@vox.check]
  > EOF
  $ vox check lengths.ml
  lengths.ml:2:39: V110 one with a = "a", b = "\000", i = 1 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose lengths.ml --run
  [1]
