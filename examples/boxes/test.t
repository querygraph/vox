Properties with a condition

  $ . ../test.sh
  $ check boxes.ml
  Both AnTT kernels checked 6 claims without axioms.
  boxes.ml
       4  carries  no direct claim
       9  insert  no direct claim
      13  stack  no direct claim
      18  bottom  no direct claim
      20  safe  no direct claim
      25  lower  property by Vox
      28  one_more  property by Vox
      31  stays_safe  property by Vox
      35  always_safe  property by Vox
      38  finds  property by Vox
      41  same_boxes  property by Vox
  $ run main boxes.ml
  large large medium small

Put a box on a smaller one, or lose one

  $ try() { edit boxes.ml "$1" "$2"; vox diagnose boxes.ml --run; restore boxes.ml; }
  $ try 'else next :: insert box rest' 'else box :: next :: rest'
  boxes.ml:31:1: V110 Boxes.stays_safe Boxes.Small [Boxes.Large] returned false. The property requires true.
  $ try 'then box :: next :: rest else' 'then box :: rest else'
  boxes.ml:41:1: V110 Boxes.same_boxes Boxes.Medium [Boxes.Large; Boxes.Medium] returned false. The property requires true.

Sort tickets with a number and a priority, and lose one, or put it in the wrong place

  $ check tickets.ml
  Both AnTT kernels checked 7 claims without axioms.
  tickets.ml
       4  before  no direct claim
       9  insert  no direct claim
      13  sort  no direct claim
      18  first  no direct claim
      20  sorted  no direct claim
      25  chain  property by Vox
      28  further  property by Vox
      31  inserted  property by Vox
      34  stays_sorted  property by Vox
      37  in_order  property by Vox
      41  one  property by Vox
      44  same_tickets  property by Vox
  $ try() { edit tickets.ml "$1" "$2"; vox diagnose tickets.ml --run; restore tickets.ml; }
  $ try 'then t :: next :: rest' 'then t :: rest'
  No problem found in tickets.ml. Run vox check for a proof.
  $ try 'else next :: insert t rest' 'else t :: next :: rest'
  tickets.ml:34:1: V110 Tickets.stays_sorted ({ Tickets.id = min_int; Tickets.priority = Tickets.Low } : Tickets.ticket) [({ Tickets.id = 1; Tickets.priority = Tickets.Urgent } : Tickets.ticket)] returned false. The property requires true.

The proof needs to know that a larger box carries what a smaller one does

  $ edit boxes.ml '(* What one more box changes. *)
  > let lower a b boxes = if carries a b && bottom b boxes then bottom a boxes else true
  > [@@vox.check]' ''
  $ check boxes.ml
  boxes.ml:30:1: V302 AnTT could not prove stays_safe Large (Medium ∷ v₁x₁) ≡ true. This case doesn't compute to true, and no property before it helps. Run vox model boxes.ml --goal stays_safe for the full goal.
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
  wrong.ml:3:54: V302 AnTT could not prove half [] (Open ∷ v₁x₁) ≡ true. This case doesn't compute to true, and no property before it helps. Run vox model wrong.ml --goal half for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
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
  open.ml:5:64: V302 AnTT could not prove stays Large (Small ∷ v₁x₁) ≡ true. This case doesn't compute to true, and no property before it helps. Run vox model open.ml --goal stays for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose open.ml --run
  [1]
