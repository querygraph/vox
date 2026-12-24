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
