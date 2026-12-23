Functions that go through a list or a tree, next to integer arithmetic.

  $ . ../test.sh
  $ check setlist.ml
  Both AnTT kernels checked 5 claims without axioms.
  setlist.ml
       5  fits  safety by Vox
      10  in_time  safety by Vox
      12  choose  contract by Vox
      20  show  safety by Vox
      22  ends_in_time  property by Vox
  choose ensures in_time
  $ run main setlist.ml
  Opening
  Slow dance
  Encore
  $ cp tests/native.ml native.ml
  $ run native setlist.ml
  46655 shows planned

A song that doesn't count, one that is too long by a second, a negative length, and
a total that can be too large

  $ edit setlist.ml 'choose (room - song.seconds) rest' 'choose room rest'
  $ vox diagnose setlist.ml --run
  setlist.ml:13:3: V110 choose with room = 1, songs = [{ title = ""; seconds = 1 }; { title = ""; seconds = 1 }] fails because the result violates in_time(1, [{ title = ""; seconds = 1 }; { title = ""; seconds = 1 }], [{ title = ""; seconds = 1 }; { title = ""; seconds = 1 }]). Native test in_time returned false. Native call produced [{ title = ""; seconds = 1 }; { title = ""; seconds = 1 }].
  [1]
  $ restore setlist.ml
  $ edit setlist.ml 'if 0 <= song.seconds && song.seconds <= room then' 'if 0 <= song.seconds && song.seconds - 1 <= room then'
  $ vox diagnose setlist.ml --run
  setlist.ml:13:3: V110 choose with room = 0, songs = [{ title = ""; seconds = 1 }] fails because the result violates in_time(0, [{ title = ""; seconds = 1 }], [{ title = ""; seconds = 1 }]). Native test in_time returned false. Native call produced [{ title = ""; seconds = 1 }].
  [1]
  $ restore setlist.ml
  $ edit setlist.ml 'if 0 <= song.seconds && song.seconds <= room then' 'if song.seconds <= room then'
  $ vox diagnose setlist.ml --run
  setlist.ml:16:49: V110 choose with room = 0, songs = [{ title = ""; seconds = min_int }] fails because 0 - min_int wraps to min_int. Native call produced [{ title = ""; seconds = -4611686018427387904 }].
  [1]
  $ restore setlist.ml
  $ echo 'let rec total = function [] -> 0 | x :: rest -> x + total rest' > total.ml
  $ vox diagnose total.ml --run
  total.ml:1:49: V110 total with arg = [max_int; 1] fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]

Sort a list

  $ cat > sorting.ml <<'EOF'
  > let rec sorted l = match l with x :: (y :: _ as rest) -> x <= (y : int) && sorted rest | _ -> true
  > let first_from x y l = match l with [] -> false | z :: _ -> z = (x : int) || z = (y : int)
  > let right (x : int) l r = not (sorted l) || (sorted r && (match r with [] -> false | z :: _ -> z = x || (match l with [] -> false | y :: _ -> z = y)))
  > let rec insert (x : int) l = match l with [] -> [ x ] | y :: rest -> if x <= y then x :: l else y :: insert x rest
  > [@@vox.ensures right]
  > let good (_ : int list) r = sorted r
  > let rec sort l = match l with [] -> [] | x :: rest -> insert x (sort rest) [@@vox.ensures good]
  > let three () = sort [ 3; 1; 2 ]
  > EOF
  $ check sorting.ml
  Both AnTT kernels checked 6 claims without axioms.
  sorting.ml
       1  sorted  safety by Vox
       2  first_from  no direct claim
       3  right  safety by Vox
       4  insert  contract by Vox
       6  good  safety by Vox
       7  sort  contract by Vox
       8  three  safety by Vox
  insert ensures right
  sort ensures good

Filter, search and add up

  $ cat > orders.ml <<'EOF'
  > type order = { id : int; amount : int }
  > let rec all_positive l = match l with [] -> true | o :: rest -> o.amount > 0 && all_positive rest
  > let rec mem (id : int) l = match l with [] -> false | o :: rest -> o.id = id || mem id rest
  > let result (_ : order list) r = all_positive r
  > let rec valid l = match l with [] -> [] | o :: rest -> if o.amount > 0 then o :: valid rest else valid rest
  > [@@vox.ensures result]
  > let gone id (_ : order list) r = not (mem id r)
  > let rec cancel (id : int) l = match l with [] -> [] | o :: rest -> if o.id = id then cancel id rest else o :: cancel id rest
  > [@@vox.ensures gone]
  > let found id l r = match r with Some o -> o.id = id | None -> not (mem id l)
  > let rec find (id : int) l = match l with [] -> None | o :: rest -> if o.id = id then Some o else find id rest
  > [@@vox.ensures found]
  > let capped (_ : order list) n = 0 <= n && n <= 1000000
  > let rec total l = match l with [] -> 0 | o :: rest -> let n = total rest in if o.amount < 0 || o.amount > 1000000 - n then n else n + o.amount
  > [@@vox.ensures capped]
  > EOF
  $ check orders.ml
  Both AnTT kernels checked 10 claims without axioms.
  orders.ml
       2  all_positive  safety by Vox
       3  mem  safety by Vox
       4  result  safety by Vox
       5  valid  contract by Vox
       7  gone  safety by Vox
       8  cancel  contract by Vox
      10  found  safety by Vox
      11  find  contract by Vox
      13  capped  safety by Vox
      14  total  contract by Vox
  valid ensures result
  cancel ensures gone
  find ensures found
  total ensures capped

A search tree that stays within its limits, and a list that is built from a number

  $ cat > tree.ml <<'EOF'
  > type tree = Leaf | Node of tree * int * tree
  > let rec within low high t = match t with
  >   | Leaf -> true
  >   | Node (l, x, r) -> low <= (x : int) && x <= (high : int) && within low x l && within x high r
  > let rec size t = match t with Leaf -> 0 | Node (l, _, r) -> let a = size l in let b = size r in if a >= 0 && b >= 0 && a < 1000 && b < 1000 then a + b + 1 else 1000
  > let natural (_ : tree) n = 0 <= n
  > let rec depth t = match t with Leaf -> 0 | Node (l, _, r) -> let a = depth l in let b = depth r in let m = if a > b then a else b in if m < 100 then m + 1 else m
  > [@@vox.ensures natural]
  > let keeps x low high t r = not (within low high t && low <= (x : int) && x <= (high : int)) || within low high r
  > let rec insert x (low : int) (high : int) t = match t with
  >   | Leaf -> Node (Leaf, x, Leaf)
  >   | Node (l, y, r) -> if x < y then Node (insert x low y l, y, r) else if x > y then Node (l, y, insert x y high r) else t
  > [@@vox.ensures keeps]
  > EOF
  $ check tree.ml
  Both AnTT kernels checked 6 claims without axioms.
  tree.ml
       2  within  safety by Vox
       5  size  safety by Vox
       6  natural  safety by Vox
       7  depth  contract by Vox
       9  keeps  safety by Vox
      10  insert  contract by Vox
  depth ensures natural
  insert ensures keeps
  $ cat > sequences.ml <<'EOF'
  > let small n = 0 <= n && n <= 1000
  > let kept (_ : int) (_ : int list) r = 0 <= r && r <= 1000
  > let ok (a : int) (_ : int list) = small a
  > let rec sum2 acc l = match l with [] -> acc | x :: rest -> if x < 0 || x > 1000 - acc then acc else sum2 (acc + x) rest
  > [@@vox.requires ok] [@@vox.ensures kept]
  > let total l = sum2 0 l
  > let ok2 l = small (total l) [@@vox.check]
  > let rec rev acc l = match l with [] -> acc | x :: rest -> rev (x :: acc) rest
  > let rec upto n = if n <= 0 then [] else n :: upto (n - 1)
  > let rec zip a b = match a, b with x :: a, y :: b -> (x, y) :: zip a b | _ -> []
  > let rec take n l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > EOF
  $ check sequences.ml
  Both AnTT kernels checked 9 claims without axioms.
  sequences.ml
       1  small  safety by Vox
       2  kept  safety by Vox
       3  ok  safety by Vox
       4  sum2  contract by Vox
       6  total  safety by Vox
       7  ok2  property by Vox
       8  rev  no direct claim
       9  upto  safety by Vox
      10  zip  safety by Vox
      11  take  safety by Vox
  sum2 requires ok ensures kept

A property that needs no rule

  $ cat > ordered.ml <<'EOF'
  > let rec sorted l = match l with x :: (y :: _ as rest) -> x <= (y : int) && sorted rest | _ -> true
  > let p1 (x : int) l = (not (sorted l)) || (match l with y :: _ -> x > y || sorted (x :: l) | [] -> true) [@@vox.check]
  > let p2 (x : int) l = (not (sorted (x :: l))) || sorted l [@@vox.check]
  > EOF
  $ check ordered.ml
  Both AnTT kernels checked 3 claims without axioms.
  ordered.ml
       1  sorted  safety by Vox
       2  p1  property by Vox
       3  p2  property by Vox

What Vox can't do yet, or refuses

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse 'let rec size l = match l with [] -> 0 | (_ : int) :: rest -> let n = size rest in if n < 100 then n + 1 else 100'
  Both AnTT kernels checked 1 claim without axioms.
  refused.ml
       1  size  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ refuse 'let rec turn (l : int list) n = if n > 100 then l else match l with [] -> [ n ] | _ -> turn l n'
  refused.ml:1:1: V302 turn needs a proof that it ends. In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two, smaller or larger.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
