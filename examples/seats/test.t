A search tree with integers

  $ . ../test.sh
  $ check seats.ml
  Both AnTT kernels checked 10 claims without axioms.
  seats.ml
       4  reserve  safety by Vox
      12  taken  safety by Vox
      16  below  safety by Vox
      20  above  safety by Vox
      24  ordered  safety by Vox
      29  still_below  property by Vox
      32  still_above  property by Vox
      36  stays_ordered  property by Vox
      39  is_taken  property by Vox
      42  others_stay  property by Vox
  $ run main seats.ml
  seat 8 taken
  seat 9 free

Put a seat on the wrong side, or forget the tree below it

  $ try() { edit $1 "$2" "$3"; vox diagnose $1 --run; restore $1; }
  $ try seats.ml 'Seat (reserve n left, m, right)' 'Seat (left, m, reserve n right)'
  seats.ml:36:29: V110 stays_ordered with n = -1, seats = Seat (Empty, 0, Empty) fails because the checked property returns false. Native call produced false.
  $ try seats.ml 'Seat (left, m, reserve n right)' 'Seat (left, m, Seat (Empty, n, Empty))'
  seats.ml:42:29: V110 others_stay with n = 1, m = 0, seats = Seat (Empty, -1, Seat (Empty, 0, Empty)) fails because the checked property returns false. Native call produced false.

The order needs to know that all the seats on one side stay there

  $ edit seats.ml 'let still_below n m seats = if n < m && below m seats then below m (reserve n seats) else true
  > [@@vox.check]' ''
  $ check seats.ml
  seats.ml:32:1: V302 AnTT could not prove still_above (pos₀ (suc₀ v₀)) (pos₀ zero₀) (Seat v₂x₀ (pos₀ (suc₀ v₂x₁)) v₂x₂) ≡ true. This case doesn't compute to true, and no property before it helps. Run vox model seats.ml --goal still_above for the full goal.
  seats.ml:39:1: V302 AnTT could not prove is_taken (pos₀ (suc₀ v₀)) Empty ≡ true. TypeMismatch: in `check_is_taken`: as printed, the two types differ only where one has `true` (expected), right after `is_taken (pos₀ (suc₀ v₀)) Empty ≡` Run vox model seats.ml --goal is_taken for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose seats.ml --run
  [1]
  $ restore seats.ml

Sort by price, with a rule about neighbors

  $ check prices.ml
  Both AnTT kernels checked 8 claims without axioms.
  prices.ml
       3  insert  safety by Vox
       7  sort  safety by Vox
      12  sorted  safety by Vox
      16  stays_sorted  property by Vox
      19  in_order  property by Vox
      22  one  property by Vox
      25  same_items  property by Vox

Compare the wrong way around, or lose an item

  $ try prices.ml 'item.price <= next.price' 'item.price >= next.price'
  prices.ml:16:31: V110 stays_sorted with item = { price = 1; paid = false }, items = [{ price = 0; paid = false }] fails because the checked property returns false. Native call produced false.
  $ try prices.ml 'then item :: next :: rest' 'then item :: rest'
  prices.ml:22:27: V110 one with item = { price = 0; paid = false }, new_ = { price = -1; paid = false }, items = [{ price = 0; paid = false }] fails because the checked property returns false. Native call produced false.
