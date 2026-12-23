Fold into a record, an option and a Boolean, and compare whole values.

  $ . ../test.sh
  $ check summary.ml
  Both AnTT kernels checked 13 claims without axioms.
  summary.ml
       4  around_zero  safety by Vox
       5  so_far  safety by Vox
       6  correct  safety by Vox
       8  widen  safety by Vox
      11  extent  contract by Vox
      16  valid  safety by Vox
      17  valid_so_far  safety by Vox
      18  last_valid  safety by Vox
      20  latest  contract by Vox
      25  stays_on  safety by Vox
      27  alarm  contract by Vox
      32  differs  safety by Vox
      33  moved  contract by Vox
  extent ensures correct [int iarray] invariant so_far [int iarray, int]
  latest ensures last_valid [int iarray] invariant valid_so_far [int iarray, int]
  alarm step stays_on [int, int iarray, int]
  moved ensures differs
  $ run main summary.ml
  from -1 to 31
  latest 8
  above 30: true, above 31: false
  moved: true
  $ cp tests/native.ml native.ml
  $ run native summary.ml
  781 arrays and 625 pairs of ranges passed

Each fold notices a fault in its own type of state

  $ edit summary.ml 'n < r.low then n' 'n < r.low then 1'
  $ vox diagnose summary.ml --run
  summary.ml:12:3: V110 extent with readings = [: -1 :] fails because the invariant so_far([: -1 :], 1, { low = 1; high = 0 }) fails after 1 element. Native test so_far returned false. Native call produced { low = 1; high = 0 }.
  [1]
  $ restore summary.ml
  $ edit summary.ml 'if n < 0 then' 'if n < -1 then'
  $ vox diagnose summary.ml --run
  summary.ml:21:3: V110 latest with readings = [: -1 :] fails because the invariant valid_so_far([: -1 :], 1, Some (-1)) fails after 1 element. Native test valid_so_far returned false. Native call produced Some (-1).
  [1]
  $ restore summary.ml
  $ edit summary.ml 'on || n > limit' 'n > limit'
  $ vox diagnose summary.ml --run
  summary.ml:28:3: V110 alarm with limit = 0, readings = [: 1; 0 :], fold index 1 fails because the change from true to false violates stays_on(0, [: 1; 0 :], 1, true, false). Native test stays_on returned false. Native call produced false.
  [1]
  $ restore summary.ml

A comparison that forgets a field doesn't meet the rule, and = isn't <>

  $ edit summary.ml '= a <> b [' '= a.low <> b.low ['
  $ vox diagnose summary.ml --run
  summary.ml:33:37: V110 moved with a = { low = 0; high = 0 }, b = { low = 0; high = 1 } fails because the result violates differs({ low = 0; high = 0 }, { low = 0; high = 1 }, false). Native test differs returned false. Native call produced false.
  [1]
  $ restore summary.ml
  $ edit summary.ml '= a <> b [' '= a = b ['
  $ vox diagnose summary.ml --run
  summary.ml:33:37: V110 moved with a = { low = 0; high = 0 }, b = { low = 0; high = 0 } fails because the result violates differs({ low = 0; high = 0 }, { low = 0; high = 0 }, true). Native test differs returned false. Native call produced true.
  [1]
  $ restore summary.ml

Equality goes as deep as the type

  $ cat > deep.ml <<'EOF'
  > type color = Red | Green
  > type shape = Dot | Box of color * bool
  > type item = { color : color; mark : shape option }
  > let same (a : item) (b : item) = a = b
  > let reflexive (a : item) = same a a [@@vox.check]
  > let symmetric (a : item) (b : item) = same a b = same b a [@@vox.check]
  > let nothing (xs : bool list) = xs = []
  > let kept (x : bool) (xs : bool list) = not (nothing (x :: xs)) [@@vox.check]
  > let pairs (a : color * int) (b : color * int) = a = b
  > let by_hand (a : item) (b : item) = same a b = (a.color = b.color && a.mark = b.mark) [@@vox.check]
  > EOF
  $ check deep.ml
  Both AnTT kernels checked 4 claims without axioms.
  deep.ml
       4  same  no direct claim
       5  reflexive  property by Vox
       6  symmetric  property by Vox
       7  nothing  no direct claim
       8  kept  property by Vox
       9  pairs  no direct claim
      10  by_hand  property by Vox
  $ cat > wrong.ml <<'EOF'
  > type range = { low : int; high : int }
  > let same (a : range) (b : range) = a = b [@@vox.check]
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:2:36: V110 same with a = { low = 0; high = 0 }, b = { low = 0; high = 1 } fails because the checked property returns false. Native call produced false.
  [1]

Some values have no equality, and each refusal says why

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse "let same (a : 'a) (b : 'a) = a = b"
  refused.ml:1:30: V201 = needs a known type here, since a type variable can stand for functions
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let same (a : bool list) (b : bool list) = a = b'
  refused.ml:1:44: V201 list contains itself. Compare it with a recursive function of your own
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let same (a : int iarray) (b : int iarray) = a = b'
  refused.ml:1:46: V201 compare arrays with a traversal, such as Iarray.for_all
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'type t = { f : bool }  let less (a : t) (b : t) = a < b'
  refused.ml:1:51: V201 this comparison requires integers or characters
  Vox cannot check this construct yet. No proof was issued.
  [1]
