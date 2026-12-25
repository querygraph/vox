Functions that need each other

  $ . ../test.sh
  $ check till.ml
  Both AnTT kernels checked 11 claims without axioms.
  till.ml
       6  started  safety by Vox
       7  fair  safety by Vox
       9  full  contract by Vox
      17  half  contract by Vox
      25  cost  safety by Vox
  full requires started ensures fair
  half requires started ensures fair
  $ run main till.ml
  570
  250

Break the rules. A call inside the group has to obey them too.

  $ try() { edit till.ml "$1" "$2"; vox diagnose till.ml --run; restore till.ml; }
  $ try 'full 0 items' 'half (-1) items'
  till.ml:25:18: V110 cost with items = [] fails because the call to half requires started(-1, []). Native test started returned false. Native call produced -1.
  $ try '(min most (total + max 0 (min most p) / 2))' '(total + max 0 (min most p) / 2)'
  till.ml:9:1: V110 full with total = 0, items = [Price 10000; Half; Price 2] fails because the result violates fair(0, [Price 10000; Half; Price 2], 10001). Native test fair returned false. Native call produced 10001.

A loop that never ends

  $ try 'max 0 (min most p) / 2)) rest' 'max 0 (min most p) / 2)) items'
  till.ml:9:1: V302 full_or_half in full needs a proof that it ends. In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two, smaller or larger.

One of these doesn't call itself. The rule is about the argument of `g`, and `f 5` breaks it.

  $ cat > one.ml <<'EOF'
  > let pos (n : int) = n > 0
  > let rec f n = if n <= 0 then 0 else g (n - 5)
  > and g n = if n > 100 then 1 else f (n - 1)
  > [@@vox.requires pos]
  > EOF
  $ vox diagnose one.ml --run
  one.ml:2:37: V110 f with n = 5 fails because the call to g requires pos(0). Native test pos returned false. Native call produced 0.
  [1]

The same with the rule in the signature

  $ mkdir signed
  $ cat > signed/one.ml <<'EOF'
  > let pos (n : int) = n > 0
  > let rec f n = if n <= 0 then 0 else g (n - 5)
  > and g n = if n > 100 then 1 else f (n - 1)
  > EOF
  $ cat > signed/one.mli <<'EOF'
  > val pos : int -> bool
  > val g : int -> int
  > [@@vox.requires pos]
  > val f : int -> int
  > EOF
  $ (cd signed && vox diagnose one.ml --run)
  one.ml:2:37: V110 f with n = 5 fails because the call to g requires pos(0). Native test pos returned false. Native call produced 0.
  [1]

A circle of three, inner functions, and definitions that don't need each other

  $ cat > circle.ml <<'EOF'
  > let calm (_ : int) (_ : int) r = 0 <= r && r <= 100
  > let rec red n total = if n <= 0 then min 100 (max 0 total) else green (n - 1) (total / 2)
  > [@@vox.ensures calm]
  > and green n total = if n <= 0 then 50 else amber (n - 1) total
  > [@@vox.ensures calm]
  > and amber n total = if n <= 0 then 7 else red (n - 1) total
  > let cycle n = let rec tick i = if i <= 0 then 0 else tock (i - 1) and tock i = if i <= 0 then 1 else tick (i - 1) in tick n
  > let a x = x / 2 and b x = x / 3
  > EOF
  $ check circle.ml
  Both AnTT kernels checked 8 claims without axioms.
  circle.ml
       1  calm  safety by Vox
       2  red  contract by Vox
       4  green  contract by Vox
       6  amber  safety by Vox
       7  cycle  safety by Vox
       8  a  safety by Vox
       8  b  safety by Vox
  red ensures calm
  green ensures calm

Trees, and types that are not known

  $ cat > tree.ml <<'EOF'
  > type tree = Leaf | Node of tree * int * tree
  > let rec evens t = match t with Leaf -> 0 | Node (l, x, r) -> if x > 5 then evens l else max x (max (odds l) (odds r))
  > and odds t = match t with Leaf -> 0 | Node (l, x, r) -> if x > 5 then odds r else max (evens l) (evens r)
  > let rec pick (x : 'a) l = match l with [] -> x | y :: r -> skip y r
  > and skip x l = match l with [] -> x | _ :: r -> pick x r
  > EOF
  $ check tree.ml
  Both AnTT kernels checked 6 claims without axioms.
  tree.ml
       2  evens  safety by Vox
       3  odds  safety by Vox
       4  pick  safety by Vox
       5  skip  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

In a module, with a promise that another function uses

  $ cat > inside.ml <<'EOF'
  > module M = struct
  >   let small (_ : int) r = 0 <= r && r <= 9
  >   let rec f n = if n <= 0 then 0 else if n > 50 then f (n - 2) else g (n - 1)
  >   [@@vox.ensures small]
  >   and g n = if n <= 0 then 9 else if n > 20 then g (n - 3) else f (n - 1)
  >   [@@vox.ensures small]
  > end
  > let h n = 10 / (1 + M.f n + M.g n)
  > EOF
  $ check inside.ml
  Both AnTT kernels checked 10 claims without axioms.
  inside.ml
       2  M.small  safety by Vox
       3  M.f  contract by Vox
       5  M.g  contract by Vox
       8  h  safety by Vox
  M.f ensures M.small
  M.g ensures M.small

What Vox refuses

  $ cat > types.ml <<'EOF'
  > let rec f (n : int) = if n <= 0 then 0 else if n > 9 then f (n - 1) else g [n]
  > and g l = match l with [] -> 0 | x :: r -> if x > 3 then g r else f (x - 1)
  > EOF
  $ check types.ml
  types.ml:2:1: V201 f and g need each other, and both call themselves. Vox can check them if their arguments and answers have the same types
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > named.ml <<'EOF'
  > let rec f = function [] -> 0 | x :: r -> if x > 0 then f r else g r
  > and g = function [] -> 1 | x :: r -> if x > 0 then g r else f r
  > EOF
  $ check named.ml
  named.ml:1:1: V201 name the argument of f and use match, as in let rec f x = match x with
  Vox cannot check this construct yet. No proof was issued.
  [1]
