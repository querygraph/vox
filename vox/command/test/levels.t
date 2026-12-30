Universe levels, as in the kernel of LeanOx. `positive`, `imax` and `zero` are copied from its lib/level.ml
without a change, and `maximum` without some of its shortcuts. A level that the kernel calls positive is worth
more than zero, and `maximum` is worth the larger of the two, also where it takes a shortcut. `imax` keeps the
worth of `Imax`. worth.t goes on with `subst`.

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
  > let rec zero = function
  >   | Zero -> true
  >   | Succ _ | Param _ -> false
  >   | Max (a,b) -> zero a && zero b
  >   | Imax (_,b) -> zero b
  > let zero_right l a = not (zero a) || worth l a = O [@@vox.check]
  > EOF
  $ vox check level.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 19 claims without axioms.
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
      32  zero  safety by Vox
      37  zero_right  property by Vox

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

`subst` never raises Not_found if each parameter of the level is in the environment. The rule is for an
environment of any values, and the function for one of levels.

  $ cat > subst.ml <<'EOF'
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
  > let rec covers env = function
  >   | Zero -> true
  >   | Param p -> List.mem_assoc p env
  >   | Succ a -> covers env a
  >   | Max (a, b) | Imax (a, b) -> covers env a && covers env b
  > 
  > let rec subst env = function
  >   | Zero -> Zero
  >   | Param p -> List.assoc p env
  >   | Succ a -> Succ (subst env a)
  >   | Max (a,b) -> maximum (subst env a) (subst env b)
  >   | Imax (a,b) -> imax (subst env a) (subst env b)
  > [@@vox.requires covers]
  > EOF
  $ vox check subst.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 12 claims without axioms.
  subst.ml
       3  positive  safety by Vox
       9  maximum  safety by Vox
      12  imax  safety by Vox
      16  covers  safety by Vox
      22  subst  contract by Vox
  subst requires covers [t]

Without the rule, it does.

  $ sed '/vox.requires/d' subst.ml > open.ml
  $ vox check open.ml
  open.ml:24:16: V110 subst with env = [], arg = Param "" fails because it raises Not_found.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose open.ml --run
  [1]

`validate` raises Failure for an unknown parameter, and for nothing else. It returns nothing, so calls of it
are only written one after another.

  $ cat > validate.ml <<'EOF'
  > type t = Zero | Param of string | Succ of t | Max of t * t | Imax of t * t
  > 
  > let rec known params = function
  >   | Zero -> true
  >   | Param p -> List.mem p params
  >   | Succ a -> known params a
  >   | Max (a, b) | Imax (a, b) -> known params a && known params b
  > 
  > let rec validate params = function
  >   | Param p when not (List.mem p params) ->
  >       failwith ("invalid reference to undefined universe level parameter '" ^ p ^ "'")
  >   | Zero | Param _ -> ()
  >   | Succ a -> validate params a
  >   | Max (a,b) | Imax (a,b) -> validate params a; validate params b
  > [@@vox.requires known]
  > EOF
  $ vox check validate.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 5 claims without axioms.
  validate.ml
       3  known  safety by Vox
       9  validate  contract by Vox
  validate requires known

  $ cat > checks.ml <<'EOF'
  > let check (n : int) = if n < 0 then failwith "no"
  > let good a b = a >= 0 && b >= 0
  > let pair a b = check a; check b; a >= 0 && b >= 0 [@@vox.requires good]
  > EOF
  $ vox check checks.ml
  checks.ml:1:37: V110 check with n = -1 fails because it raises Failure.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose checks.ml --run
  [1]

A rule for values of any type also works for one whose own values have to fit, wherever they are.

  $ cat > kinds.ml <<'EOF'
  > type t = Zero | Param of string | Succ of t
  > type ('a, 'b) tree = Leaf of 'b | Node of ('a, 'b) tree * (string * 'a) * ('a, 'b) tree
  > type 'a row = { name : string; value : 'a; others : 'a list }
  > let rec one = function [] -> true | Some (q, _) :: l -> String.length q > 0 && one l | None :: l -> one l
  > let options (l : (string * t) option list) = match l with Some (q, _) :: _ -> q.[0] | _ -> 'a' [@@vox.requires one]
  > let rec two = function Leaf _ -> true | Node (l, (n, _), r) -> String.length n > 0 && two l && two r
  > let trees (l : (t, int) tree) = match l with Node (_, (q, _), _) -> q.[0] | _ -> 'a' [@@vox.requires two]
  > let rec three = function [] -> true | r :: l -> String.length r.name > 0 && three l
  > let rows (l : t row list) = match l with r :: _ -> r.name.[0] | _ -> 'a' [@@vox.requires three]
  > let rec four (a : (string * 'a) iarray) (i : int) = i <= 0 || i > Iarray.length a || (String.length (fst (Iarray.get a (i - 1))) >= 0 && four a (i - 1))
  > let arrays (a : (string * t) iarray) (i : int) = i [@@vox.requires four]
  > EOF
  $ vox check kinds.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 8 claims without axioms.
  kinds.ml
       4  one  safety by Vox
       5  options  contract by Vox
       6  two  safety by Vox
       7  trees  contract by Vox
       8  three  safety by Vox
       9  rows  contract by Vox
      10  four  safety by Vox
      11  arrays  contract by Vox
  options requires one [t]
  trees requires two [t, int]
  rows requires three [t]
  arrays requires four [t]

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

This is all of `maximum`. `base` counts the steps on one path into a level. Each step reaches another
block in memory, so the count can't overflow if it starts with a small number. The interface hides `base`,
so no other file can start it with a large one.

  $ cat > whole.ml <<'EOF'
  > type t = Zero | Param of string | Succ of t | Max of t * t | Imax of t * t
  > 
  > let rec positive = function
  >   | Succ _ -> true
  >   | Max (a,b) -> positive a || positive b
  >   | Imax (_,b) -> positive b
  >   | _ -> false
  > 
  > let rec base n = function Succ a -> base (n+1) a | b -> b,n
  > 
  > let maximum a b =
  >   if a = Zero || a = b then b else if b = Zero then a else
  >   match a,b with
  >   | _,Max (x,y) when x = a || y = a -> b
  >   | Max (x,y),_ when x = b || y = b -> a
  >   | _ ->
  >       let x,i = base 0 a and y,j = base 0 b in
  >       if x = y then (if i > j then a else b) else Max (a,b)
  > 
  > let imax a b =
  >   if b = Zero || a = Zero || a = Succ Zero || a = b then b
  >   else if positive b then maximum a b else Imax (a,b)
  > EOF
  $ cat > whole.mli <<'EOF'
  > type t = Zero | Param of string | Succ of t | Max of t * t | Imax of t * t
  > val positive : t -> bool
  > val maximum : t -> t -> t
  > val imax : t -> t -> t
  > EOF
  $ vox check whole.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 7 claims without axioms.
  whole.ml
       3  positive  safety by Vox
       9  base (private)  safety by Vox
      11  maximum  safety by Vox
      20  imax  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ rm whole.mli
  $ vox check whole.ml
  whole.ml:9:42: V110 base with n = max_int, arg = Succ Zero fails because max_int + 1 wraps to min_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose whole.ml --run
  [1]

The depth of a tree is such a count. The number of its nodes isn't, because a tree can have the same part in
many places. Two steps for one node are too many.

  $ cat > depths.ml <<'EOF'
  > type t = L | N of t * t | S of t
  > let rec depth = function L -> 0 | S a -> 1 + depth a | N (a, b) -> 1 + max (depth a) (depth b)
  > let rec left = function L -> 0 | N (S a, _) | S (N (a, _)) -> 2 + left a | S _ -> 1 | N (a, _) -> 1 + left a
  > let both t =
  >   let rec go n = function L -> n | S a | N (_, a) -> go (n + 1) a in
  >   go 0 t + go 1 t
  > EOF
  $ vox check depths.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 8 claims without axioms.
  depths.ml
       2  depth  safety by Vox
       3  left  safety by Vox
       4  both  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > nodes.ml <<'EOF'
  > type t = L | N of t * t | S of t
  > let rec nodes = function L -> 0 | S a -> 1 + nodes a | N (a, b) -> 1 + nodes a + nodes b
  > EOF
  $ vox check nodes.ml | head -1
  nodes.ml:2:68: V302 nodes needs a proof of a result within min_int and max_int. Say what nodes returns with [@@vox.ensures], because Vox doesn't look inside a function that calls itself. Use vox model nodes.ml --goal nodes for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose nodes.ml --run
  $ cat > through.ml <<'EOF'
  > type t = L | N of t * t | S of t
  > let nodes t =
  >   let rec go n = function L -> n | S a -> go (n + 1) a | N (a, b) -> go (go (n + 1) a) b in
  >   go 0 t
  > EOF
  $ vox check through.ml | head -1
  through.ml:3:77: V302 go in nodes needs a proof of a result within min_int and max_int. It would go wrong with n = max_int, arg = N (L, L) because max_int + 1 wraps to min_int. Vox found no such call, but can't rule it out. Move the function to the top level, and say what it accepts with [@@vox.requires].
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose through.ml --run
  $ cat > twice.ml <<'EOF'
  > type t = L | N of t * t | S of t
  > let rec left = function L -> 0 | N (S a, _) | N (a, _) -> 2 + left a | S _ -> 1
  > EOF
  $ vox check twice.ml | head -1
  twice.ml:2:59: V302 left needs a proof of a result within min_int and max_int. Say what left returns with [@@vox.ensures], because Vox doesn't look inside a function that calls itself. Use vox model twice.ml --goal left for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose twice.ml --run
