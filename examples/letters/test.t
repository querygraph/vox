Counts of a list

  $ . ../test.sh
  $ check box.ml
  Both AnTT kernels checked 14 claims without axioms.
  box.ml
       3  size  safety by Vox
       8  unread  safety by Vox
      13  read_all  safety by Vox
      18  at_most_all  property by Vox
      19  nothing_lost  property by Vox
      20  nothing_left  property by Vox
      22  zero_means_none  property by Vox

A letter that gets lost

  $ edit box.ml '{ letter with unread = false } :: read_all rest' 'if letter.pages > 9 then read_all rest else { letter with unread = false } :: read_all rest'
  $ vox diagnose box.ml --run
  box.ml:19:24: V110 nothing_lost with box = [{ unread = false; pages = max_int }] fails because the checked property returns false. Native call produced false.
  [1]
  $ restore box.ml

These can overflow: a tree can use one part twice, and the others count more than the elements

  $ cat > tree.ml <<'EOF'
  > type tree = Leaf | Node of tree * bool * tree
  > let rec size t = match t with Leaf -> 0 | Node (l, _, r) -> size l + 1 + size r
  > EOF
  $ cat > twice.ml <<'EOF'
  > let rec twice l = match l with [] -> 0 | _ :: rest -> 2 + twice rest
  > EOF
  $ cat > both.ml <<'EOF'
  > let rec both l = match l with [] -> 1 | _ :: rest -> both rest + both rest
  > EOF
  $ cat > start.ml <<'EOF'
  > let rec start n l = match l with [] -> n | _ :: rest -> start (n + 1) rest
  > EOF
  $ for file in tree twice both start; do vox check $file.ml 2>&1 | head -n 1 | cut -c 1-90; done
  tree.ml:2:61: V302 size needs a proof of a result within min_int and max_int. Say what siz
  twice.ml:1:55: V302 twice needs a proof of a result within min_int and max_int. Say what t
  both.ml:1:54: V302 both needs a proof of a result within min_int and max_int. Say what bot
  start.ml:1:63: V110 start with n = max_int, l = [false] fails because max_int + 1 wraps to

With a limit, a tree is fine

  $ cat > tree.ml <<'EOF'
  > type tree = Leaf | Node of tree * bool * tree
  > let limit = 1_000_000
  > let within (_ : tree) n = 0 <= n && n <= limit
  > let rec size t =
  >   match t with
  >   | Leaf -> 0
  >   | Node (left, _, right) ->
  >     let a = size left and b = size right in
  >     if a + b < limit then a + b + 1 else limit
  > [@@vox.ensures within]
  > EOF
  $ check tree.ml
  Both AnTT kernels checked 2 claims without axioms.
  tree.ml
       3  within  safety by Vox
       4  size  contract by Vox
  size ensures within

Two elements at a time, a sum that is written the other way, and List.length twice in a file

  $ cat > more.ml <<'EOF'
  > let rec pairs l = match l with x :: (y :: rest) -> let n = pairs rest in if x = (y : int) then n + 1 else n | _ -> 0
  > let rec count (x : int) = function [] -> 0 | y :: rest -> if x = y then count x rest + 1 else count x rest
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let same (l : int list) = size l = List.length l [@@vox.check]
  > let half (l : int list) = List.length l / 2
  > let long (l : int list) = List.length l > 100
  > EOF
  $ check more.ml
  Both AnTT kernels checked 9 claims without axioms.
  more.ml
       1  pairs  safety by Vox
       2  count  safety by Vox
       3  size  safety by Vox
       4  same  property by Vox
       5  half  safety by Vox
       6  long  safety by Vox

A call for the rest of the list, after another look at it

  $ cat > every.ml <<'EOF'
  > let rec every_other l =
  >   match l with
  >   | [] -> 0
  >   | x :: rest -> (match rest with [] -> every_other rest | _ :: more -> if x > 3 then 1 + every_other more else 0)
  > EOF
  $ check every.ml
  Both AnTT kernels checked 1 claim without axioms.
  every.ml
       1  every_other  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

A count that a function carries along. In the second file, another one could start with any number

  $ cat > carry.ml <<'EOF'
  > let size box = let rec go count box = match box with [] -> count | _ :: rest -> go (count + 1) rest in go 0 box
  > let unread box = List.fold_left (fun count letter -> if letter then count + 1 else count) 0 box
  > let votes box =
  >   let rec go yes no box = match box with [] -> yes, no | x :: rest -> if x then go (yes + 1) no rest else go yes (no + 1) rest in
  >   go 0 0 box
  > EOF
  $ check carry.ml
  Both AnTT kernels checked 6 claims without axioms.
  carry.ml
       1  size  safety by Vox
       2  unread  safety by Vox
       3  votes  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > open.ml <<'EOF'
  > let rec go count box = match box with [] -> count | _ :: rest -> go (count + 1) rest
  > let size box = go 0 box
  > EOF
  $ vox check open.ml 2>&1 | head -n 1
  open.ml:1:69: V110 go with count = max_int, box = [false] fails because max_int + 1 wraps to min_int.
  $ cat > open.mli <<'EOF'
  > val size : 'a list -> int
  > EOF
  $ check open.ml
  Both AnTT kernels checked 2 claims without axioms.
  open.ml
       1  go (private)  safety by Vox
       2  size  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > late.ml <<'EOF'
  > let size box = let rec go count box = match box with [] -> count | _ :: rest -> go (count + 1) rest in go (max_int - 1) box
  > EOF
  $ vox check late.ml 2>&1 | head -n 1
  late.ml:1:84: V110 size with box = [false; false] fails because max_int + 1 wraps to min_int.
  $ cat > open.mli <<'EOF'
  > val go : int -> 'a list -> int
  > val size : 'a list -> int
  > EOF
  $ vox check open.ml 2>&1 | head -n 1
  open.ml:1:69: V110 go with count = max_int, box = [false] fails because max_int + 1 wraps to min_int.
  $ cat > part.ml <<'EOF'
  > module Count : sig val size : bool list -> int end = struct
  >   let rec go count box = match box with [] -> count | (_ : bool) :: rest -> go (count + 1) rest
  >   let size box = go 0 box
  > end
  > EOF
  $ check part.ml
  Both AnTT kernels checked 2 claims without axioms.
  part.ml
       2  Count.go  safety by Vox
       3  Count.size  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

A function that the selection leaves out can also start with a large number

  $ cat > some.ml <<'EOF'
  > let rec go count (box : bool list) = match box with [] -> count | _ :: rest -> go (count + 1) rest
  > let size box = go 0 box
  > let late box = go (max_int - 1) box
  > EOF
  $ cat > some.mli <<'EOF'
  > val size : bool list -> int
  > val late : bool list -> int
  > EOF
  $ vox check some.ml --only size 2>&1 | head -n 1
  some.ml:1:83: V110 go with count = max_int, box = [false] fails because max_int + 1 wraps to min_int.

A count doesn't depend on the order, whatever puts the lists together

  $ cat > order.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let rec count (k : int) l = match l with [] -> 0 | x :: rest -> if x = k then 1 + count k rest else count k rest
  > let rec join a b = match a with [] -> b | (x : int) :: rest -> x :: join rest b
  > let turned (l : int list) = size (List.rev l) = size l [@@vox.check]
  > let library (l : int list) = List.length (List.rev l) = List.length l [@@vox.check]
  > let swapped k a b = count k (a @ b) = count k (b @ a) [@@vox.check]
  > let onto a b = size (List.rev_append a b) = size (join a b) [@@vox.check]
  > let longer (a : int list) b = List.length a <= List.length (a @ b) [@@vox.check]
  > EOF
  $ check order.ml
  Both AnTT kernels checked 24 claims without axioms.
  order.ml
       1  size  safety by Vox
       2  count  safety by Vox
       3  join  safety by Vox
       4  turned  property by Vox
       5  library  property by Vox
       6  swapped  property by Vox
       7  onto  property by Vox
       8  longer  property by Vox

It does for one that stops early

  $ cat > first.ml <<'EOF'
  > let rec first l = match l with [] -> 0 | x :: rest -> if x then 1 + first rest else 0
  > let swapped a b = first (a @ b) = first (b @ a) [@@vox.check]
  > EOF
  $ vox check first.ml 2>&1 | head -n 1
  first.ml:2:19: V110 swapped with a = [true], b = [false] fails because the checked property returns false.

Properties about lists of anything can use each other too

  $ cat > any.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let turned l = size (List.rev l) = size l [@@vox.check]
  > let swapped a b = size (a @ b) = size (b @ a) [@@vox.check]
  > let thrice a b c = size (a @ b @ c) = size (c @ b @ a) [@@vox.check]
  > EOF
  $ check any.ml
  Both AnTT kernels checked 9 claims without axioms.
  any.ml
       1  size  safety by Vox
       2  turned  property by Vox
       3  swapped  property by Vox
       4  thrice  property by Vox

It also learns this for a count of what another function returns

  $ cat > through.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let rec twice (l : int list) = match l with [] -> [] | x :: rest -> x :: x :: twice rest
  > let kept l = size (List.filter (fun x -> x > 1) (List.rev l)) = size (List.filter (fun x -> x > 1) l) [@@vox.check]
  > let doubled l = size (twice (List.rev l)) = size (twice l) [@@vox.check]
  > let onto (a : int list) b = size (List.rev (List.rev_append a b)) = size (b @ a) [@@vox.check]
  > EOF
  $ check through.ml
  Both AnTT kernels checked 20 claims without axioms.
  through.ml
       1  size  safety by Vox
       2  twice  safety by Vox
       3  kept  property by Vox
       4  doubled  property by Vox
       5  onto  property by Vox

A few counts can be added

  $ cat > sums.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let both a b = size a + size b
  > let with_stamp a = let n = size a in n + 1
  > let joined a b = size (a @ b) = both a b [@@vox.check]
  > let one_more x a = size (x :: a) = with_stamp a [@@vox.check]
  > let two_more x a = size (x :: x :: a) = 2 + size a [@@vox.check]
  > let library (a : int list) b = List.length (a @ b) = List.length b + List.length a [@@vox.check]
  > EOF
  $ check sums.ml
  Both AnTT kernels checked 14 claims without axioms.
  sums.ml
       1  size  safety by Vox
       2  both  safety by Vox
       3  with_stamp  safety by Vox
       4  joined  property by Vox
       5  one_more  property by Vox
       6  two_more  property by Vox
       7  library  property by Vox
  $ cat > wrong.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let joined (a : int list) b = size (a @ b) = size a + size b + 1 [@@vox.check]
  > EOF
  $ vox check wrong.ml 2>&1 | head -n 1
  wrong.ml:2:31: V110 joined with a = [], b = [] fails because the checked property returns false.

But not five, and not those of a list of lists, which can have the same list many times

  $ cat > five.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let five (a : int list) = size a + size a + size a + size a + size a
  > EOF
  $ vox check five.ml 2>&1 | head -n 1 | cut -c1-80
  five.ml:2:27: V302 five needs a proof of a result within min_int and max_int. Vo
  $ cat > lists.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let rec all (a : int list list) = match a with [] -> 0 | l :: rest -> size l + all rest
  > EOF
  $ vox check lists.ml 2>&1 | head -n 1 | cut -c1-80
  lists.ml:2:71: V302 all needs a proof of a result within min_int and max_int. Vo

If the largest element counts, the order doesn't matter either

  $ cat > largest.ml <<'EOF'
  > let rec largest l = match l with [] -> 0 | x :: rest -> let m = largest rest in if (x : int) > m then x else m
  > let swapped a b = largest (a @ b) = largest (b @ a) [@@vox.check]
  > let turned l = largest (List.rev l) = largest l [@@vox.check]
  > EOF
  $ check largest.ml
  Both AnTT kernels checked 5 claims without axioms.
  largest.ml
       1  largest  safety by Vox
       2  swapped  property by Vox
       3  turned  property by Vox

A function for two types can be used with one

  $ cat > types.ml <<'EOF'
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let longer a b = size a >= size b
  > let same a = longer a a [@@vox.check]
  > let swapped a b = size (a @ b) = size (b @ a) [@@vox.check]
  > let thrice a b c = size (a @ b @ c) = size (c @ b @ a) [@@vox.check]
  > EOF
  $ check types.ml
  Both AnTT kernels checked 6 claims without axioms.
  types.ml
       1  size  safety by Vox
       2  longer  safety by Vox
       3  same  property by Vox
       4  swapped  property by Vox
       5  thrice  property by Vox

A count that is carried along has the same laws, and agrees with the simple one

  $ cat > along.ml <<'EOF'
  > let rec plain l = match l with [] -> 0 | _ :: rest -> 1 + plain rest
  > let size l = let rec go n l = match l with [] -> n | _ :: rest -> go (n + 1) rest in go 0 l
  > let folded l = List.fold_left (fun n _ -> n + 1) 0 l
  > let agrees box = size box = plain box [@@vox.check]
  > let together a b = size (a @ b) = size a + plain b [@@vox.check]
  > let turned l = folded (List.rev l) = size l [@@vox.check]
  > let library (l : int list) = folded l = List.length l [@@vox.check]
  > EOF
  $ check along.ml
  Both AnTT kernels checked 31 claims without axioms.
  along.ml
       1  plain  safety by Vox
       2  size  safety by Vox
       3  folded  safety by Vox
       4  agrees  property by Vox
       5  together  property by Vox
       6  turned  property by Vox
       7  library  property by Vox
  $ cat > late_by_one.ml <<'EOF'
  > let size l = let rec go n l = match l with [] -> n | _ :: rest -> go (n + 1) rest in go 1 l
  > let library (l : int list) = size l = List.length l [@@vox.check]
  > EOF
  $ vox check late_by_one.ml 2>&1 | head -n 1
  late_by_one.ml:2:30: V110 library with l = [] fails because the checked property returns false.

A sum of carried counts has the same limit

  $ cat > six.ml <<'EOF'
  > let size l = let rec go n l = match l with [] -> n | _ :: rest -> go (n + 1) rest in go 0 l
  > let two a b = size a + size b
  > let four a b = two a b + two b a
  > let six a b = two a b + four a b
  > EOF
  $ vox check six.ml 2>&1 | head -n 1 | cut -c1-79
  six.ml:4:15: V302 six needs a proof of a result within min_int and max_int. Vox

The largest or smallest number has laws like a count

  $ cat > dearest.ml <<'EOF'
  > type item = { price : int; sold : bool }
  > let dearest items = List.fold_left (fun best item -> max best item.price) 0 items
  > let rec top items = match items with [] -> 0 | item :: rest -> max item.price (top rest)
  > let same items = dearest items = top items [@@vox.check]
  > let in_parts a b = dearest (a @ b) = max (dearest a) (dearest b) [@@vox.check]
  > let any_order items = dearest (List.rev items) = dearest items [@@vox.check]
  > let priced items = List.fold_left max 0 (List.map (fun item -> item.price) items)
  > let same_price items = dearest items = priced items [@@vox.check]
  > let coldest (days : int list) = match days with [] -> 0 | first :: rest -> List.fold_left min first rest
  > let no_colder day days = (not (List.mem day days)) || coldest days <= day [@@vox.check]
  > EOF
  $ check dearest.ml
  Both AnTT kernels checked 29 claims without axioms.
  dearest.ml
       2  dearest  safety by Vox
       3  top  safety by Vox
       4  same  property by Vox
       5  in_parts  property by Vox
       6  any_order  property by Vox
       7  priced  safety by Vox
       8  same_price  property by Vox
       9  coldest  safety by Vox
      10  no_colder  property by Vox
  $ edit dearest.ml 'max best item.price) 0' 'max best item.price) 1'
  $ vox diagnose dearest.ml --run
  dearest.ml:4:18: V110 same with items = [] fails because the checked property returns false. Native call produced false.
  [1]

What to count can come later, as a test

  $ check parcels.ml
  Both AnTT kernels checked 20 claims without axioms.
  parcels.ml
       3  count  safety by Vox
       8  heavier  safety by Vox
      10  heavy  safety by Vox
      11  unpaid  safety by Vox
      13  fewer_are_heavier  property by Vox
      14  two_vans  property by Vox
      16  paid_or_not  property by Vox
  count assumes argument 1 is pure, total, deterministic.
  two_vans assumes argument 1 is pure, total, deterministic.
  $ try() { edit parcels.ml "$1" "$2"; vox diagnose parcels.ml --run; restore parcels.ml; }
  $ try 'heavy 20 parcels <= heavy 10' 'heavy 10 parcels <= heavy 20'
  parcels.ml:13:33: V110 fewer_are_heavier with parcels = [{ weight = 20; paid = false }] fails because the checked property returns false. Native call produced false.
  $ try 'count test a + count test b' 'count test a'
  parcels.ml:14:25: V110 two_vans with test = (fun _ -> true), a = [], b = [false] fails because the checked property returns false. Native call produced false.
  $ try 'parcel.weight > limit' 'parcel.weight - 1 >= limit'
  parcels.ml:8:28: V110 heavier with limit = 0, parcel = { weight = min_int; paid = false } fails because min_int - 1 wraps to max_int. Native call produced true.

A test helps with laws about order, and in functions that are generic, nested or in steps

  $ cat > tests.ml <<'EOF'
  > let rec all test l = match l with [] -> true | x :: rest -> test x && all test rest
  > let above limit l = all (fun (x : int) -> x > limit) l
  > let lower limit l = limit < 0 || not (above limit l) || above 0 l [@@vox.check]
  > let rec hits test l = match l with [] -> 0 | x :: rest -> if test x then 1 + hits test rest else hits test rest
  > let both f g l = hits (fun x -> f x && g x) l
  > let fewer f g l = both f g l <= hits g l [@@vox.check]
  > let between low high l = both (fun x -> low < x) (fun (x : int) -> x < high) l
  > let none limit l = between limit limit l = 0 [@@vox.check]
  > let split test l = hits test l = List.length (List.filter test l) [@@vox.check]
  > EOF
  $ check tests.ml
  Both AnTT kernels checked 20 claims without axioms.
  tests.ml
       1  all  no direct claim
       2  above  safety by Vox
       3  lower  property by Vox
       4  hits  safety by Vox
       5  both  safety by Vox
       6  fewer  property by Vox
       7  between  safety by Vox
       8  none  property by Vox
       9  split  property by Vox
  all assumes argument 1 is pure, total, deterministic.
  hits assumes argument 1 is pure, total, deterministic.
  both assumes argument 1 is pure, total, deterministic.
  both assumes argument 2 is pure, total, deterministic.
  fewer assumes argument 1 is pure, total, deterministic.
  fewer assumes argument 2 is pure, total, deterministic.
  split assumes argument 1 is pure, total, deterministic.
  $ edit tests.ml 'limit < 0 ||' 'limit < -1 ||'
  $ vox diagnose tests.ml --run
  tests.ml:3:1: V110 Tests.lower (-1) [0] returned false. The property requires true.
  [1]

A test that Vox doesn't know can be a part of the counterexample

  $ cat > divide.ml <<'EOF'
  > let share (test : int -> bool) a b = if test a && not (test b) && a > b then 10 / (a - b - 1) else 0
  > EOF
  $ vox diagnose divide.ml --run
  divide.ml:1:78: V110 share with test = (fun x -> x = 1), a = 1, b = 0 fails because dividing 10 by zero raises Division_by_zero. Native call produced Division_by_zero.
  [1]

It can't return integers here, because nothing would say how large they are

  $ cat > sizes.ml <<'EOF'
  > let rec total size (l : bool list) = match l with [] -> 0 | x :: rest -> size x + total size rest
  > EOF
  $ vox check sizes.ml
  sizes.ml:1:1: V201 a function that is an argument can't return integers here, because nothing says how large they are
  Vox cannot check this construct yet. No proof was issued.
  [1]

Several totals in one record, with a limit that Vox finds, and three mistakes

  $ vox check van.ml | sed '/^Proof directory/d'
  Both AnTT kernels checked 7 claims without axioms.
  van.ml
       6  load  safety by Vox
      16  never_too_heavy  property by Vox
      19  each_weighs_something  property by Vox
      22  heaviest_fits  property by Vox
  $ try() { edit van.ml "$1" "$2"; vox diagnose van.ml --run; restore van.ml; }
  $ try 'w > limit - van.weight' 'w > limit'
  van.ml:16:1: V110 Van.never_too_heavy [1; 1000] returned false. The property requires true.
  $ try 'w <= 0' 'w < 0'
  van.ml:19:37: V110 each_weighs_something with weights = [0] fails because the checked property returns false. Native call produced false.
  $ try '| _ -> w in' '| _ -> limit in'
  van.ml:23:3: V110 heaviest_fits with weights = [1] fails because the checked property returns false. Native call produced false.

Each part is a count or not, and a fold can have a step with a name

  $ cat > parts.ml <<'EOF'
  > let limit = 1000
  > let add (count, sum) x = if sum < 0 || count < 0 || count > limit then 0, 0 else if x < 0 || x > limit - sum then count, sum else count + 1, sum + x
  > let totals l = List.fold_left add (0, 0) l
  > let kept l = let _, sum = totals l in sum <= limit [@@vox.check]
  > let rec sides (l : int list) = match l with [] -> 0, 0 | x :: rest -> let a, b = sides rest in if x > 0 then a + 1, b else a, b + 1
  > let all l = let a, b = sides l in a + b = List.length l [@@vox.check]
  > let rec last = function [] -> None | [ x ] -> Some x | _ :: rest -> last rest
  > let next (l : int list) = match last l with Some n when n < limit -> n + 1 | _ -> 0
  > EOF
  $ vox check parts.ml | sed '/^Proof directory/d'
  Both AnTT kernels checked 13 claims without axioms.
  parts.ml
       2  add  safety by Vox
       3  totals  safety by Vox
       4  kept  property by Vox
       5  sides  safety by Vox
       6  all  property by Vox
       7  last  no direct claim
       8  next  safety by Vox

A part that doubles isn't a count, and neither is one that takes the place of an element

  $ cat > double.ml <<'EOF'
  > let rec twice (l : int list) = match l with [] -> 1, 0 | _ :: rest -> let a, b = twice rest in a + a, b + 1
  > EOF
  $ vox check double.ml
  double.ml:1:96: V302 twice needs a proof of a result within min_int and max_int. Say what twice returns with [@@vox.ensures], because Vox doesn't look inside a function that calls itself. Use vox model double.ml --goal twice for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose double.ml --run
  [1]
  $ cat > swap.ml <<'EOF'
  > let rec swap (l : int list) = match l with [] -> 0, 0 | x :: rest -> let a, _ = swap rest in x, a + 1
  > EOF
  $ vox check swap.ml
  swap.ml:1:97: V110 swap with l = [0; max_int] fails because max_int + 1 wraps to min_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose swap.ml --run
  [1]
  $ cat > start.ml <<'EOF'
  > let count (l : int list) =
  >   let rec go (a, b) = function [] -> a | _ :: rest -> go (a + 1, b) rest in
  >   if go (0, 0) l > 5 then go (max_int, 0) l else 0
  > EOF
  $ vox check start.ml
  start.ml:2:59: V302 go in count needs a proof of a result within min_int and max_int. It would go wrong with arg = (max_int, false), arg = [false] because max_int + 1 wraps to min_int. Vox found no such call, but can't rule it out. Move the function to the top level, and say what it accepts with [@@vox.requires].
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose start.ml --run
  [1]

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

A quicksort that puts its list in order, and one that doesn't, never ends, or loses a number

  $ vox check doors.ml | head -1
  Both AnTT kernels checked 30 claims without axioms.
  $ try() { sed "s/$1/$2/" doors.ml > broken.ml; vox check broken.ml | head -1; }
  $ try 'sort (up_to door rest) @ door :: sort (after door rest)' 'sort (after door rest) @ door :: sort (up_to door rest)'
  broken.ml:36:27: V110 sort_in_order with doors = [1; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try 'sort (up_to door rest) @' 'sort (up_to door doors) @'
  broken.ml:5:1: V110 sort with doors = [0] never ends, because it calls itself with the same arguments again.
  The model found a counterexample.
  $ try 'd <= door) doors$' 'd < door) doors'
  broken.ml:12:3: V110 up_to_has with door = 0, d = 0, doors = [0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ try '@ door :: sort (after door rest)' '@ [ door ]'
  broken.ml:15:28: V110 nothing_lost with d = 0, doors = [-1; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property about a function whose lists or numbers get smaller together, and a false one

  $ cat > turns.ml <<'EOF'
  > let rec turns (a : int list) b = match a with [] -> b | x :: rest -> x :: turns b rest
  > let keeps (k : int) a b = List.mem k (turns a b) = (List.mem k a || List.mem k b) [@@vox.check]
  > let rec upto low high = if low > high then [] else (low : int) :: (if low = max_int then [] else upto (low + 1) high)
  > let inside (k : int) low high = not (List.mem k (upto low high)) || (low <= k && k <= high) [@@vox.check]
  > EOF
  $ vox check turns.ml | head -1
  Both AnTT kernels checked 5 claims without axioms.
  $ sed 's/k a || List/k a \&\& List/' turns.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:2:27: V110 keeps with k = 0, a = [0], b = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/k <= high/k < high/' turns.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:4:33: V110 inside with k = 0, low = 0, high = 0 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

The same for a function on any list, and for one with a precondition

  $ cat > any.ml <<'EOF'
  > let rec turns a b = match a with [] -> b | x :: rest -> x :: turns b rest
  > let same_length a b = List.length (turns a b) = List.length a + List.length b [@@vox.check]
  > let small (n : int) (_ : int list) = 0 <= n && n <= 1000
  > let rec down n l = if n = 0 then l else down (n - 1) (n :: l) [@@vox.requires small]
  > let longer n l = not (small n l) || List.length (down n l) >= List.length l [@@vox.check]
  > EOF
  $ vox check any.ml | head -1
  Both AnTT kernels checked 9 claims without axioms.
  $ sed 's/not (small n l) || //' any.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:5:30: V110 longer with n = -1, l = [] fails because the call to down requires small(-1, []).
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/>= List/> List/' any.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:5:18: V110 longer with n = 0, l = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property about two functions that need each other, and about a call with a constant

  $ cat > group.ml <<'EOF'
  > type token = Quote | Word of int
  > let rec outside (l : token list) = match l with [] -> [] | Word n :: rest -> n :: outside rest | Quote :: rest -> quoted rest
  > and quoted (l : token list) = match l with [] -> [] | Word _ :: rest -> quoted rest | Quote :: rest -> outside rest
  > let shorter l = List.length (outside l) <= List.length l && List.length (quoted l) <= List.length l [@@vox.check]
  > let rec flip (n : int) (up : bool) = if n <= 0 then up else flip (n - 1) (not up)
  > let differ n = flip n true <> flip n false [@@vox.check]
  > EOF
  $ vox check group.ml | head -1
  Both AnTT kernels checked 10 claims without axioms.
  $ sed 's/(quoted l) <=/(quoted l) </' group.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:4:17: V110 shorter with l = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/true <> flip/true = flip/' group.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:6:16: V110 differ with n = 0 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

A property about one function of a group, or about one value of a flag, needs the same for the others

  $ cat > alone.ml <<'EOF'
  > let rec one (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then x :: two rest else one rest
  > and two (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then two rest else three rest
  > and three (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then three rest else x :: one rest
  > let member k l = not (List.mem k (one l)) || List.mem k l [@@vox.check]
  > let rec every (l : int list) (now : bool) = match l with [] -> [] | x :: rest -> if now then x :: every rest false else every rest true
  > let shorter l = List.length (every l true) <= List.length l [@@vox.check]
  > EOF
  $ vox check alone.ml | head -1
  Both AnTT kernels checked 12 claims without axioms.
  $ sed 's/else x :: one rest/else 7 :: one rest/' alone.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:4:18: V110 member with k = 7, l = [max_int; 0; 0] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run
  $ sed 's/true) <=/true) </' alone.ml > broken.ml; vox check broken.ml | head -1
  broken.ml:6:17: V110 shorter with l = [] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose broken.ml --run

An inner function can leave the type of its answer open

  $ cat > untyped.ml <<'EOF'
  > let f (l : int list) =
  >   let rec go (which : int) (l : int list) = match l with [] -> [] | x :: rest -> if x > 2 then go which rest else go (1 - which) rest in
  >   go 0 l
  > let law l = List.for_all (fun x -> x > 2) (f l) [@@vox.check]
  > EOF
  $ vox check untyped.ml | head -1
  Both AnTT kernels checked 9 claims without axioms.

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
