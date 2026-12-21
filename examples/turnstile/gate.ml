let valid (capacity : int) initial (_ : bool iarray) =
  0 <= initial && initial <= capacity

let bounded (capacity : int) initial n (people : int) =
  0 <= initial && 0 <= people && people <= capacity &&
  abs (people - initial) <= n

let progress capacity initial (_ : bool iarray) n people =
  bounded capacity initial n people

let within capacity initial (events : bool iarray) people =
  bounded capacity initial (Iarray.length events) people

let moved (capacity : int) (_ : int) events i before after =
  0 <= i && i < Iarray.length events &&
  0 <= before && before <= capacity &&
  if Iarray.get events i then
    after = (if before = capacity then before else before + 1)
  else after = (if before = 0 then 0 else before - 1)

let count (capacity : int) initial events =
  let people = ref initial in
  for i = 0 to Iarray.length events - 1 do
    if Iarray.get events i then (
      if !people < capacity then incr people)
    else if !people > 0 then decr people
  done;
  !people
[@@vox.requires valid]
[@@vox.invariant progress]
[@@vox.step moved]
[@@vox.ensures within]

let accumulate (capacity : int) initial events =
  Iarray.fold_left (fun n entering ->
    if entering then (if n = capacity then n else n + 1)
    else max 0 (n - 1)) initial events
[@@vox.requires valid]
[@@vox.invariant progress]
[@@vox.step moved]
[@@vox.ensures within]
