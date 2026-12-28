Universe levels, as in the kernel of LeanOx. The three functions are copied from its lib/level.ml
without a change. A level that the kernel calls positive is worth more than zero.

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
  > let either a b = some (larger a b) = (some a || some b) [@@vox.check]
  > let above l a = not (positive a) || some (worth l a) [@@vox.check]
  > EOF
  $ vox check level.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 12 claims without axioms.
  level.ml
       3  positive  safety by Vox
       9  maximum  safety by Vox
      12  imax  safety by Vox
      17  some  safety by Vox
      18  value  safety by Vox
      19  larger  safety by Vox
      20  worth  safety by Vox
      26  either  property by Vox
      27  above  property by Vox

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
