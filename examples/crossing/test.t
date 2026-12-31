Records with a choice and a number.

  $ . ../test.sh
  $ check signal.ml
  Both AnTT kernels checked 8 claims without axioms.
  signal.ml
       4  next  safety by Vox
       5  seconds  safety by Vox
       7  working  safety by Vox
      10  follows  safety by Vox
      14  tick  contract by Vox
      20  keeps_working  property by Vox
      23  safe  no direct claim
      28  symmetric  property by Vox
      30  stopped  safety by Vox
  tick requires working ensures follows
  $ run main signal.ml
  amber for 3 seconds
  red for 30 seconds
  green for 25 seconds
  amber for 3 seconds
  red and amber true, green and amber false
  $ cp tests/native.ml native.ml
  $ run native signal.ml
  58 seconds passed

Each of these mistakes has a small example

  $ edit signal.ml '{ left; _ } when left > 1' '{ left; _ } when left > 0'
  $ vox diagnose signal.ml --run
  signal.ml:15:3: V110 tick with signal = { light = Red; left = 1 } fails because the result violates follows({ light = Red; left = 1 }, { light = Red; left = 0 }). Native test follows returned false. Native call produced { light = Red; left = 0 }.
  [1]
  $ restore signal.ml
  $ edit signal.ml 'light = next light; left' 'light = light; left'
  $ vox diagnose signal.ml --run
  signal.ml:15:3: V110 tick with signal = { light = Red; left = 1 } fails because the result violates follows({ light = Red; left = 1 }, { light = Red; left = 25 }). Native test follows returned false. Native call produced { light = Red; left = 25 }.
  [1]
  $ restore signal.ml
  $ edit signal.ml 'left = seconds (next light)' 'left = seconds light'
  $ vox diagnose signal.ml --run
  signal.ml:15:3: V110 tick with signal = { light = Red; left = 1 } fails because the result violates follows({ light = Red; left = 1 }, { light = Green; left = 30 }). Native test follows returned false. Native call produced { light = Green; left = 30 }.
  [1]
  $ restore signal.ml
  $ edit signal.ml '| Red, _ | _, Red' '| Red, _'
  $ edit signal.ml '| Amber, (Green | Amber) -> false' '| Amber, _ | Green, Red -> false'
  $ vox diagnose signal.ml --run
  signal.ml:28:1: V110 Signal.symmetric ({ Signal.light = Signal.Red; Signal.left = 0 } : Signal.signal) ({ Signal.light = Signal.Green; Signal.left = 0 } : Signal.signal) returned false. The property requires true.
  [1]
  $ restore signal.ml

Patterns take options, records and choices apart, in parameters and in arrays too

  $ cat > parts.ml <<'EOF'
  > type color = Red | Green | Blue
  > type item = { color : color; size : int; on : bool }
  > let next c = match c with Red -> Green | Green -> Blue | Blue -> Red
  > let cycle c n = n = 0 || next (next (next c)) = c [@@vox.check]
  > let grown { color; size; on } =
  >   if size < 100 then { color; size = size + 1; on } else { color = Red; size; on = not on }
  > let either (a : item) b = match a, b with
  >   | { color = Red; size; _ }, { size = other; _ } when size < other -> size
  >   | { color = Red | Green; on = true; _ }, _ -> b.size
  >   | { size; _ }, { color = Blue; _ } -> size
  >   | x, { size; on = false; _ } -> if x.size < size then x.size else size
  >   | _, y -> y.size
  > let one a b r = r = a.size || r = b.size
  > let either_one a b = either a b [@@vox.ensures one]
  > let paint (o : color option) n = match o with
  >   | Some Red -> n
  >   | Some (Green | Blue as c) when n > 2 -> if c = Blue then 0 else 1
  >   | None -> 7
  >   | Some _ -> n
  > let fits (o : color option) (n : int) r = o <> Some Red || r = n
  > let painted o n = paint o n [@@vox.ensures fits]
  > let total (xs : item iarray) =
  >   Iarray.fold_left (fun n { size; on; _ } -> if on && 0 <= size && size < 10 && n < 1000 then n + size else n) 0 xs
  > let first_red (xs : color iarray) = Iarray.find_opt (fun c -> c = Red) xs
  > let colors (xs : item iarray) =
  >   Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length xs) (fun i -> next (Iarray.get xs i).color)
  > EOF
  $ check parts.ml
  Both AnTT kernels checked 12 claims and 12 scheduler claims without axioms.
  parts.ml
       3  next  safety by Vox
       4  cycle  property by Vox
       5  grown  safety by Vox
       7  either  safety by Vox
      13  one  safety by Vox
      14  either_one  contract by Vox
      15  paint  safety by Vox
      20  fits  safety by Vox
      21  painted  contract by Vox
      22  total  safety by Vox
      24  first_red  safety by Vox
      25  colors  safety by Vox
  either_one ensures one
  painted ensures fits
  $ edit parts.ml 'Blue -> Red' 'Blue -> Green'
  $ vox diagnose parts.ml --run
  parts.ml:4:17: V110 cycle with c = Red, n = -1 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore parts.ml
  $ edit parts.ml 'x.size < size then x.size else size' 'x.size < size then x.size else size - 1'
  $ vox diagnose parts.ml --run
  parts.ml:11:69: V110 either with a = { color = Red; size = 0; on = false }, b = { color = Red; size = min_int; on = false } fails because min_int - 1 wraps to max_int. Native call produced 4611686018427387903.
  [1]
  $ restore parts.ml

Constants can be anywhere in a pattern, and a name can have a prime

  $ cat > constants.ml <<'EOF'
  > type color = Red | Green
  > type item = { color : color; size : int }
  > let least a b = match a, b with 0, _ | _, 0 -> 0 | _ -> if a < b then a else b
  > let small a b r = r = 0 || (r <= a && r <= b)
  > let least' a b = least a b [@@vox.ensures small]
  > let points item = match item with
  >   | { size = 0 | 1; color = Red } -> item.size + 1
  >   | { size = 0; _ } | { color = Red; _ } -> 2
  >   | _ -> 3
  > let below _ r = 0 <= r && r <= 3
  > let points' item = points item [@@vox.ensures below]
  > let key c k n = match c, k with
  >   | Red, 'a' .. 'f' -> n
  >   | Green, ('0' | '9') -> 5
  >   | (Red | Green), _ -> 7
  > EOF
  $ check constants.ml
  Both AnTT kernels checked 7 claims without axioms.
  constants.ml
       3  least  safety by Vox
       4  small  safety by Vox
       5  least'  contract by Vox
       6  points  safety by Vox
      10  below  safety by Vox
      11  points'  contract by Vox
      12  key  safety by Vox
  least' ensures small
  points' ensures below [item]
  $ edit constants.ml '{ size = 0 | 1; color' '{ size = 0 | 2 | 3; color'
  $ vox diagnose constants.ml --run
  constants.ml:11:20: V110 points' with item = { color = Red; size = 3 } fails because the result violates below({ color = Red; size = 3 }, 4). Native test below returned false. Native call produced 4.
  [1]
  $ restore constants.ml
  $ cat > guarded.ml <<'EOF'
  > let f a b = match a, b with (0 as x), (y : int) | x, (0 as y) when x < 5 -> x < y | _ -> true [@@vox.check]
  > EOF
  $ check guarded.ml
  guarded.ml:1:30: V201 bind this part to a variable and test it in a guard
  Vox cannot check this construct yet. No proof was issued.
  [1]

A general rule can serve a function on particular types

  $ cat > general.ml <<'EOF'
  > let kept a _ r = match a with None -> r | Some _ -> true
  > let given a _ = match a with None -> true | Some _ -> false
  > let keep a (b : bool) = match a with None -> true | Some c -> b && c
  > [@@vox.requires given] [@@vox.ensures kept]
  > let used (b : bool) = keep None b [@@vox.check]
  > EOF
  $ check general.ml
  Both AnTT kernels checked 4 claims without axioms.
  general.ml
       1  kept  safety by Vox
       2  given  safety by Vox
       3  keep  contract by Vox
       5  used  property by Vox
  keep requires given [bool, bool] ensures kept [bool, bool]
  $ edit general.ml 'None -> true | Some c' 'None -> b | Some c'
  $ vox diagnose general.ml --run
  general.ml:3:25: V110 keep with a = None, b = false fails because the result violates kept(None, false, false). Native test kept returned false. Native call produced false.
  [1]
  $ restore general.ml

A few names belong to the proof

  $ echo 'let use a = not a || a [@@vox.check]' > use.ml
  $ check use.ml
  use.ml:1:1: V201 choose another name for use, because AnTT keeps this word for itself
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ echo 'let _use a = not a || a [@@vox.check]' > use.ml
  $ check use.ml
  use.ml:1:1: V201 start the name _use with a letter, and use only the letters a to z, digits, _ and '
  Vox cannot check this construct yet. No proof was issued.
  [1]

An option can go into the same match

  $ cat > nested.ml <<'EOF'
  > type color = Red | Green
  > let f (o : color option) (n : int) m = match o, n < m with Some Red, true -> n + 1 | _ -> m
  > EOF
  $ check nested.ml
  Both AnTT kernels checked 1 claim without axioms.
  nested.ml
       2  f  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
