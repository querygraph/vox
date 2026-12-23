Compare the loop and fold. Break an update that preserves the net bound.

  $ . ../test.sh
  $ check gate.ml
  Both AnTT kernels checked 7 claims without axioms.
  gate.ml
       1  valid  safety by Vox
       4  bounded (private)  safety by Vox
       8  progress (private)  safety by Vox
      11  within  safety by Vox
      14  moved  safety by Vox
      21  count  contract by Vox
      34  accumulate  contract by Vox
  count requires valid ensures within invariant progress step moved
  accumulate requires valid ensures within invariant progress step moved
  $ run main gate.ml
  loop 1, fold 1
  loop 0, fold 0
  loop 1, fold 1
  $ cp tests/native.ml native.ml
  $ run native gate.ml
  24553 pairs of occupancy counts passed
  $ change gate.ml '
  > let accumulate (capacity : int) initial events =
  >   Iarray.fold_left (fun n entering ->
  >     if entering then (if n = capacity then n else n + 1)
  >     else max 0 (n - 1)) initial events
  > [@@vox.requires valid]
  > [@@vox.invariant progress]
  > [@@vox.step moved]
  > [@@vox.ensures within]
  > ' '' | change - '[@@vox.step moved]
  > ' '' | change - '      if !' '      if i > 0 && !people = initial && !people <= capacity - 2 then
  >         people := !people + 2
  >       else if !' > weak.ml
  $ check weak.ml
  Both AnTT kernels checked 6 claims without axioms.
  weak.ml
       1  valid  safety by Vox
       4  bounded  safety by Vox
       8  progress  safety by Vox
      11  within  safety by Vox
      14  moved  safety by Vox
      21  count  contract by Vox
  count requires valid ensures within invariant progress
  $ change gate.ml 'let accumulate (capacity : int) initial events =
  >   Iarray.fold_left (fun n entering ->
  >     if entering then (if n = capacity then n else n + 1)
  >     else max 0 (n - 1)) initial events
  > [@@vox.requires valid]
  > [@@vox.invariant progress]
  > [@@vox.step moved]
  > [@@vox.ensures within]
  > ' '' | change - '      if !' '      if i > 0 && !people = initial && !people <= capacity - 2 then
  >         people := !people + 2
  >       else if !' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:22:3: V110 count with capacity = 2, initial = 0, events = [: false; true :], loop index 1 fails because the change from 0 to 2 violates moved(2, 0, [: false; true :], 1, 0, 2). Native test moved returned false. Native call produced 2.
  [1]
  $ change gate.ml 'events
  > [@@vox.requires valid]
  > [@@vox.invariant progress]
  > [@@vox.step moved]
  > [@@vox.ensures within]
  > ' 'events
  > [@@vox.requires valid]
  > [@@vox.invariant progress]
  > [@@vox.step moved]
  > [@@vox.ensures within]
  > 
  > ' | change - 'else n + 1' 'else n' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:35:3: V110 accumulate with capacity = 1, initial = 0, events = [: true :], fold index 0 fails because the change from 0 to 0 violates moved(1, 0, [: true :], 0, 0, 0). Native test moved returned false. Native call produced 0.
  [1]
  $ change gate.ml 'let accumulate (capacity : int) initial events =
  >   Iarray.fold_left (fun n entering ->
  >     if entering then (if n = capacity then n else n + 1)
  >     else max 0 (n - 1)) initial events
  > [@@vox.requires valid]
  > [@@vox.invariant progress]
  > [@@vox.step moved]
  > [@@vox.ensures within]
  > ' '' | change - ' !people <' ' !people <=' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:25:35: V110 count with capacity = max_int, initial = max_int, events = [: true :], loop index 0 fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let f (xs : int iarray) =
  >   let n = ref min_int in
  >   for i = 0 to Iarray.length xs - 1 do decr n done;
  >   !n
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:3:40: V110 f with xs = [: 0 :], loop index 0 fails because min_int - 1 wraps to max_int. Native call produced 4611686018427387903.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let valid (capacity : int) initial (_ : bool iarray) =
  >   0 <= initial && initial <= capacity
  > 
  > let bounded (capacity : int) initial n (people : int) =
  >   0 <= initial && 0 <= people && people <= capacity &&
  >   abs (people - initial) <= n
  > 
  > let progress capacity initial (_ : bool iarray) n people =
  >   bounded capacity initial n people
  > 
  > let within capacity initial (events : bool iarray) people =
  >   bounded capacity initial (Iarray.length events) people
  > 
  > let moved (capacity : int) (_ : int) events i before after =
  >   0 <= i && i < Iarray.length events &&
  >   0 <= before && before <= capacity &&
  >   if Iarray.get events i then
  >     after = (if before = capacity then before else before + 1)
  >   else after = (if before = 0 then 0 else before - 1)
  > 
  > let count (capacity : int) initial events =
  >   let people = ref initial in
  >   for i = 0 to Iarray.length events - 1 do
  >     if Iarray.get events (i + 1) then (
  >       if !people < capacity then incr people)
  >     else if !people > 0 then decr people
  >   done;
  >   !people
  > [@@vox.requires valid]
  > [@@vox.invariant progress]
  > [@@vox.step moved]
  > [@@vox.ensures within]
  > 
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:24:8: V110 count with capacity = 0, initial = 0, events = [: false :], loop index 0 fails because index 1 is outside an array of length 1. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ edit gate.mli 'count : int -> int -> bool iarray -> int
  >   [@@vox.requires valid]
  >   [@@vox.step moved]' 'count : int -> int -> bool iarray -> int
  >   [@@vox.requires valid]
  >   '
  $ check gate.ml
  gate.ml:31:1: V301 declare the same [@@vox.step moved] in gate.mli
  [1]
