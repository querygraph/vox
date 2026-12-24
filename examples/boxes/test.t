Properties with a condition

  $ . ../test.sh
  $ check boxes.ml
  Both AnTT kernels checked 12 claims without axioms.
  boxes.ml
       4  carries  safety by Vox
       9  insert  safety by Vox
      13  stack  safety by Vox
      18  bottom  safety by Vox
      20  safe  safety by Vox
      25  one_more  property by Vox
      28  stays_safe  property by Vox
      32  always_safe  property by Vox
      35  finds  property by Vox
      38  same_boxes  property by Vox
  $ run main boxes.ml
  large large medium small

Put a box on a smaller one, or lose one

  $ try() { edit boxes.ml "$1" "$2"; vox diagnose boxes.ml --run; restore boxes.ml; }
  $ try 'else next :: insert box rest' 'else box :: next :: rest'
  boxes.ml:28:1: V110 Boxes.stays_safe Boxes.Small [Boxes.Large] returned false. The property requires true.
  $ try 'then box :: next :: rest else' 'then box :: rest else'
  boxes.ml:35:1: V110 Boxes.finds Boxes.Medium Boxes.Large [Boxes.Medium] returned false. The property requires true.

Sort tickets with a number and a priority, and lose one, or put it in the wrong place

  $ check tickets.ml
  Both AnTT kernels checked 12 claims without axioms.
  tickets.ml
       4  before  safety by Vox
       9  insert  safety by Vox
      13  sort  safety by Vox
      18  first  safety by Vox
      20  sorted  safety by Vox
      25  inserted  property by Vox
      28  stays_sorted  property by Vox
      31  in_order  property by Vox
      35  one  property by Vox
      38  same_tickets  property by Vox
  $ try() { edit tickets.ml "$1" "$2"; vox diagnose tickets.ml --run; restore tickets.ml; }
  $ try 'then t :: next :: rest' 'then t :: rest'
  tickets.ml:35:23: V110 one with a = { id = 0; priority = Urgent }, t = { id = 1; priority = Urgent }, tickets = [{ id = 0; priority = Urgent }] fails because the checked property returns false. Native call produced false.
  $ try 'else next :: insert t rest' 'else t :: next :: rest'
  tickets.ml:28:30: V110 stays_sorted with t = { id = 0; priority = Normal }, tickets = [{ id = 0; priority = Urgent }] fails because the checked property returns false. Native call produced false.

The proof needs to know what one more box changes

  $ edit boxes.ml '(* What one more box changes. *)
  > let one_more a box boxes = bottom a (insert box boxes) = (carries a box && bottom a boxes)
  > [@@vox.check]' ''
  $ check boxes.ml
  boxes.ml:27:1: V302 AnTT could not prove stays_safe Large (Medium ∷ v₁x₁) ≡ true. This case doesn't compute to true, and no property before it helps. Run vox model boxes.ml --goal stays_safe for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose boxes.ml --run
  [1]
  $ restore boxes.ml

The other way to write a condition, two of them, and one that a property without induction has

  $ cat > doors.ml <<'EOF'
  > type door = Open | Shut
  > let rec shut = function [] -> true | door :: rest -> door = Shut && shut rest
  > let rec closed = function [] -> true | door :: rest -> not (door = Open) && closed rest
  > let same doors = not (shut doors) || closed doors [@@vox.check]
  > let both a b = if shut a then (if shut b then shut (a @ b) else true) else true [@@vox.check]
  > let one door = if door = Shut then shut [ door ] else true [@@vox.check]
  > let more door doors = if door = Shut && shut doors then closed (door :: doors) else true [@@vox.check]
  > EOF
  $ check doors.ml
  Both AnTT kernels checked 4 claims without axioms.
  doors.ml
       2  shut  no direct claim
       3  closed  no direct claim
       4  same  property by Vox
       5  both  property by Vox
       6  one  property by Vox
       7  more  property by Vox

A wrong one

  $ cat > wrong.ml <<'EOF'
  > type door = Open | Shut
  > let rec shut = function [] -> true | door :: rest -> door = Shut && shut rest
  > let half a b = if shut a then shut (a @ b) else true [@@vox.check]
  > EOF
  $ check wrong.ml
  wrong.ml:3:16: V110 half with a = [], b = [Open] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose wrong.ml --run
  [1]
  $ vox diagnose wrong.ml --run
  wrong.ml:3:1: V110 Wrong.half [] [Wrong.Open] returned false. The property requires true.
  [1]

A rule about neighbors. The proof has to look at the next box as well, so the prover for arithmetic takes over

  $ cat > open.ml <<'EOF'
  > type box = Large | Small
  > let carries a b = a = Large || b = Small
  > let rec insert box l = match l with [] -> [ box ] | next :: rest -> if carries box next then box :: l else next :: insert box rest
  > let rec safe = function [] -> true | box :: rest -> (match rest with [] -> true | next :: _ -> carries box next) && safe rest
  > let stays box l = if safe l then safe (insert box l) else true [@@vox.check]
  > EOF
  $ check open.ml
  Both AnTT kernels checked 4 claims without axioms.
  open.ml
       2  carries  safety by Vox
       3  insert  safety by Vox
       4  safe  safety by Vox
       5  stays  property by Vox

The same, but the box goes in at the wrong place

  $ edit open.ml 'then box :: l' 'then next :: box :: rest'
  $ check open.ml
  open.ml:5:19: V110 stays with box = Large, l = [Small] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose open.ml --run
  [1]

Sort by an order that is an argument, lose a film, and use an order in which equal films can't be next to each other

  $ check films.ml
  Both AnTT kernels checked 20 claims without axioms.
  films.ml
       4  insert  safety by Vox
       8  sort  safety by Vox
      12  sorted  no direct claim
      16  older  safety by Vox
      17  better  safety by Vox
      19  by_year  safety by Vox
      20  by_stars  safety by Vox
      23  one_more  property by Vox
      26  same_length  property by Vox
      30  stays_older  property by Vox
      33  oldest_first  property by Vox
      36  stays_better  property by Vox
      39  best_first  property by Vox
  insert assumes argument 1 is pure, total, deterministic.
  sort assumes argument 1 is pure, total, deterministic.
  sorted assumes argument 1 is pure, total, deterministic.
  one_more assumes argument 1 is pure, total, deterministic.
  same_length assumes argument 1 is pure, total, deterministic.
  $ try() { edit films.ml "$1" "$2"; vox diagnose films.ml --run; restore films.ml; }
  $ try 'then x :: y :: rest' 'then x :: rest'
  films.ml:23:34: V110 one_more with before = (fun _ _ -> true), film = false, films = [false] fails because the checked property returns false. Native call produced false.
  $ try 'a.stars = b.stars && older a b' 'a.stars = b.stars && a.year < b.year'
  films.ml:36:31: V110 stays_better with film = { id = 0; year = 0; stars = 0 }, films = [{ id = 0; year = 0; stars = 0 }] fails because the checked property returns false. Native call produced false.

An operator, a function that still needs two arguments, one with cases, and three arguments

  $ cat > orders.ml <<'EOF'
  > type color = Red | Green | Blue
  > let rec count same x = function [] -> 0 | y :: rest -> (if same x y then 1 else 0) + count same x rest
  > let near limit (a : int) b = a = b || (a < limit && b < limit)
  > let some (l : int list) = count ( <= ) 3 l + count (near 5) 3 l
  > let split same (x : color) a b = count same x (a @ b) = count same x a + count same x b [@@vox.check]
  > let warm l = count (fun a -> function Blue -> false | b -> a = b) Red l
  > let cold a = warm (Blue :: a) = warm a [@@vox.check]
  > let both same (x : color) y = count (fun a b -> same b a) x [ y ] = count same y [ x ] [@@vox.check]
  > let rec all3 test = function (a, b, c) :: rest -> test a b c && all3 test rest | [] -> true
  > let fine l = all3 (fun a b c -> a = Red || not b || c <> Green || a <> Red) l [@@vox.check]
  > EOF
  $ check orders.ml
  Both AnTT kernels checked 24 claims without axioms.
  orders.ml
       2  count  safety by Vox
       3  near  safety by Vox
       4  some  safety by Vox
       5  split  property by Vox
       6  warm  safety by Vox
       7  cold  property by Vox
       8  both  property by Vox
       9  all3  no direct claim
      10  fine  property by Vox
  count assumes argument 1 is pure, total, deterministic.
  split assumes argument 1 is pure, total, deterministic.
  both assumes argument 1 is pure, total, deterministic.
  all3 assumes argument 1 is pure, total, deterministic.

A test that Vox makes up can look at its second argument

  $ cat > swap.ml <<'EOF'
  > let rec any test (x : bool) = function [] -> false | y :: rest -> test y x || any test x rest
  > let swap test x y = any test x [ y ] = any test y [ x ] [@@vox.check]
  > let same test x y l = any test x l = any test y l [@@vox.check]
  > EOF
  $ vox diagnose swap.ml --run
  swap.ml:2:1: V110 Swap.swap (fun _ x -> x) false true returned false. The property requires true.
  [1]
  $ sed -i.old '/let swap/d' swap.ml
  $ vox diagnose swap.ml --run
  swap.ml:2:1: V110 Swap.same (fun _ x -> x) false true [false] returned false. The property requires true.
  [1]
