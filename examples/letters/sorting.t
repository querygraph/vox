Take two lists apart together, lose an event, mix up the order, and compare with a longer calendar

  $ vox check agenda.ml | head -1
  Both AnTT kernels checked 17 claims without axioms.
  $ try() { sed "s/$1/$2/" agenda.ml > broken.ml; vox check broken.ml | head -1; }
  $ try 'x :: merge later_a b' 'merge later_a b'
  broken.ml:18:3: V110 same_length with a = [{ start = 0; people = 0 }], b = [{ start = 0; people = 0 }] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try 'x.start <= y.start then' 'x.start >= y.start then'
  broken.ml:24:3: V110 merged with a = [{ start = 0; people = 0 }], b = [{ start = 1; people = 0 }] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try 'y :: merge a later_b' 'x :: merge a later_b'
  broken.ml:21:3: V110 same_events with e = { start = 0; people = 0 }, a = [{ start = 1; people = 0 }], b = [{ start = 0; people = 0 }] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try '\[\], \[\] -> true' '[], _ -> true'
  broken.ml:39:22: V110 either_way with a = [{ start = 0; people = 0 }], b = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

Lists that a call builds again, that swap places, or that come after a number, and what isn't smaller

  $ cat > pairs.ml <<'EOF'
  > let rec merge (a : int list) b = match a, b with
  >   | [], l | l, [] -> l
  >   | x :: s, y :: t -> if x <= y then x :: merge s (y :: t) else y :: merge (x :: s) t
  > let alone a = merge a [] = a && merge [] a = a [@@vox.check]
  > let rec turns a b = match a with [] -> b | (x : int) :: rest -> x :: turns b rest
  > let rec take n l = match n, l with
  >   | 0, _ | _, [] -> []
  >   | n, (x : int) :: rest -> if n < 0 then [] else x :: take (n - 1) rest
  > let few n l = n < 0 || List.length (take n l) <= n [@@vox.check]
  > let rec shared (a : int list) b = match a, b with
  >   | x :: s, y :: t -> if x = y then x :: shared s t else if x < y then shared s b else shared a t
  >   | _ -> []
  > let either_way a b = shared a b = shared b a [@@vox.check]
  > EOF
  $ vox check pairs.ml | grep -v Proof
  Both AnTT kernels checked 10 claims without axioms.
  pairs.ml
       1  merge  safety by Vox
       4  alone  property by Vox
       5  turns  safety by Vox
       6  take  safety by Vox
       9  few  property by Vox
      10  shared  safety by Vox
      13  either_way  property by Vox
  $ cat > forever.ml <<'EOF'
  > let rec merge (a : int list) b = match a, b with
  >   | [], l | l, [] -> l
  >   | x :: s, y :: t -> if x <= y then x :: merge s b else merge b a
  > EOF
  $ vox check forever.ml
  forever.ml:1:1: V302 merge needs a proof that it ends. In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two, smaller or larger.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose forever.ml --run
  [1]

An order that is an argument

  $ cat > orders.ml <<'EOF'
  > type color = Red | Green | Blue
  > let rec merge before a b = match a, b with
  >   | [], l | l, [] -> l
  >   | x :: s, y :: t -> if before x y then x :: merge before s b else y :: merge before a t
  > let keeps before (c : color) a b = List.mem c (merge before a b) = (List.mem c a || List.mem c b) [@@vox.check]
  > let rec all2 test a b = match a, b with
  >   | x :: a, y :: b -> test x y && all2 test a b
  >   | _ -> true
  > let turned test (a : color list) (b : color list) = all2 test a b = all2 (fun x y -> test y x) b a [@@vox.check]
  > EOF
  $ vox check orders.ml | head -1
  Both AnTT kernels checked 4 claims without axioms.
  $ echo 'let swap before (a : color list) b = merge before a b = merge before b a [@@vox.check]' >> orders.ml
  $ vox check orders.ml | head -1
  orders.ml:10:38: V110 swap with before = (fun _ _ -> false), a = [Green], b = [Red] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose orders.ml --run

A property with many calls inside calls doesn't keep the search busy forever

  $ cat > long.ml <<'EOF'
  > type item = { price : int; paid : bool }
  > let cheap (x : int) = x < 100
  > let due i = not i.paid && i.price > 5
  > let settle i = { i with paid = true }
  > let clip (x : int) = if x > 100 then 100 else x
  > let rec join a b = match a with [] -> b | x :: rest -> x :: join rest b
  > let rec back = function [] -> [] | x :: rest -> join (back rest) [ x ]
  > let rec keep test = function [] -> [] | x :: rest -> if test x then x :: keep test rest else keep test rest
  > let rec change f = function [] -> [] | x :: rest -> f x :: change f rest
  > let rec every test = function [] -> true | x :: rest -> test x && every test rest
  > let rec worst l = match l with [] -> 0 | i :: rest -> let w = worst rest in if i.price > w then i.price else w
  > let ends l = join l (back l)
  > let p (a : int list) = every cheap (List.append (List.append (keep cheap (a)) (keep cheap (a))) (ends (join (a) (a)))) = every cheap (List.append (List.append (keep cheap (a)) (keep cheap (a))) (ends (List.append (a) (a)))) [@@vox.check]
  > EOF
  $ vox diagnose long.ml --run
  No problem found in long.ml. Run vox check for a proof.

Take turns, lose a car, forget a lane, and write a digit that isn't one

  $ vox check lanes.ml | head -1
  Both AnTT kernels checked 13 claims without axioms.
  $ try() { sed "s/$1/$2/" lanes.ml > broken.ml; vox check broken.ml | head -1; }
  $ try 'car :: zipper right rest' 'zipper right rest'
  broken.ml:10:3: V110 every_car with left = [false], right = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try '\[\] -> right' '[] -> []'
  broken.ml:10:3: V110 every_car with left = [false; false], right = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try 'n < 10 then' 'n < 11 then'
  broken.ml:27:3: V110 one_digit_each with n = 10 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A merge sort that stops after some levels, with the help of properties about its parts

  $ cat > sort.ml <<'EOF'
  > let rec split = function
  >   | x :: y :: rest -> let a, b = split rest in (x : int) :: a, y :: b
  >   | l -> l, []
  > let rec merge (a : int list) b = match a, b with
  >   | [], l | l, [] -> l
  >   | x :: s, y :: t -> if x <= y then x :: merge s b else y :: merge a t
  > let rec sorted = function (x : int) :: (y :: _ as r) -> x <= y && sorted r | _ -> true
  > let sum (l : int list) = let a, b = split l in List.length a + List.length b = List.length l [@@vox.check]
  > let size (a : int list) b = List.length (merge a b) = List.length a + List.length b [@@vox.check]
  > let up a b = not (sorted a && sorted b) || sorted (merge a b) [@@vox.check]
  > let halves k l = let a, b = split l in List.mem k l = (List.mem k a || List.mem k b) [@@vox.check]
  > let keeps k a b = List.mem k (merge a b) = (List.mem k a || List.mem k b) [@@vox.check]
  > let rec sort n l = match l with
  >   | [] | [ _ ] -> l
  >   | _ when n <= 0 -> l
  >   | _ -> let a, b = split l in merge (sort (n - 1) a) (sort (n - 1) b)
  > let same_length n l = List.length (sort n l) = List.length l [@@vox.check]
  > let same_items k n l = List.mem k (sort n l) = List.mem k l [@@vox.check]
  > EOF
  $ vox check sort.ml | head -1
  Both AnTT kernels checked 14 claims without axioms.
  $ sed -i.old 's/merge (sort (n - 1) a)/merge (sort (n - 1) b)/' sort.ml
  $ vox check sort.ml | head -1
  sort.ml:17:23: V110 same_length with n = 1, l = [0; 0; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose sort.ml --run

Sort by merging, forget a pile, lose a letter, and never end

  $ vox check route.ml | head -1
  Both AnTT kernels checked 12 claims without axioms.
  $ try() { sed "s/$1/$2/" route.ml > broken.ml; vox check broken.ml | head -1; }
  $ try '(sort left) (sort right)' '(sort left) right'
  broken.ml:26:34: V110 sort_puts_in_order with letters = [{ house = 0; urgent = false }; { house = 0; urgent = false }; { house = 0; urgent = false }; { house = -1; urgent = false }] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try 'x :: merge more b' 'merge more b'
  broken.ml:34:3: V110 merge_keeps_all with a = [{ house = 0; urgent = false }], b = [{ house = 0; urgent = false }] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try '| \[\] | \[ _ \] ->' '| [] ->'
  broken.ml:14:1: V110 sort with letters = [{ house = 0; urgent = false }] never ends, because it calls itself with the same arguments again.
  The model found a counterexample.

A quicksort

  $ cat > quick.ml <<'EOF'
  > let rec sort l = match l with
  >   | [] -> []
  >   | (p : int) :: rest -> sort (List.filter (fun x -> x < p) rest) @ (p :: sort (List.filter (fun x -> x >= p) rest))
  > let small k p l = List.mem k (List.filter (fun x -> (x : int) < p) l) = (k < p && List.mem k l) [@@vox.check]
  > let large k p l = List.mem k (List.filter (fun x -> (x : int) >= p) l) = (k >= p && List.mem k l) [@@vox.check]
  > let joined k (a : int list) b = List.mem k (a @ b) = (List.mem k a || List.mem k b) [@@vox.check]
  > let same_items k l = List.mem k (sort l) = List.mem k l [@@vox.check]
  > EOF
  $ vox check quick.ml | head -1
  Both AnTT kernels checked 11 claims without axioms.

Laws about any list help a property about lists of integers

  $ cat > general.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let joined (a : 'a list) b = List.length (a @ b) = List.length a + List.length b [@@vox.check]
  > let parts n (l : 'a list) = List.length (take n l) + List.length (drop n l) = List.length l [@@vox.check]
  > let rec split l = match l with [] | [ _ ] -> l | _ -> let half = List.length l / 2 in split (take half l) @ split (drop half l)
  > let same (l : int list) = List.length (split l) = List.length l [@@vox.check]
  > EOF
  $ vox check general.ml | head -1
  Both AnTT kernels checked 27 claims without axioms.

A law about lists of integers says nothing about any list, and the message is about the property

  $ cat > mixed.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let rec merge (a : int list) b = match a, b with [], l | l, [] -> l | x :: r, y :: s -> if x <= y then x :: merge r b else y :: merge a s
  > let merged a b = List.length (merge a b) = List.length a + List.length b [@@vox.check]
  > let parts n (l : int list) = List.length (take n l) + List.length (drop n l) = List.length l [@@vox.check]
  > let given n l a b = List.length a <> List.length (take n l) || List.length b <> List.length (drop n l) || List.length (merge a b) = List.length l [@@vox.check]
  > EOF
  $ vox check mixed.ml 2>&1 | head -1 | cut -d. -f1-2
  mixed.ml:6:21: V302 given needs a proof of a true result on this path
  $ sed 's/parts n (l : int list)/parts n l/' mixed.ml > general.ml; vox check general.ml | head -1
  Both AnTT kernels checked 10 claims without axioms.

Those that help one function are a part of its check

  $ vox check general.ml --only given | grep given
       6  given  property by Vox
  General selects given. Checked source includes take, drop, merge, merged, parts, given.
