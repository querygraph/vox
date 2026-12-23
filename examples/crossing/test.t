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

Vox still wants an option in a match of its own

  $ cat > nested.ml <<'EOF'
  > type color = Red | Green
  > let f (o : color option) (n : int) m = match o, n < m with Some Red, true -> n + 1 | _ -> m
  > EOF
  $ check nested.ml
  nested.ml:2:60: V201 match on this option separately
  Vox cannot check this construct yet. No proof was issued.
  [1]
