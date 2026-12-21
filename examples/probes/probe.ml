let inside xs i = 0 <= i && i < Iarray.length xs

let reading (xs : int iarray) i =
  max 0 (Iarray.get xs i)
[@@vox.requires inside]

let enabled (xs : bool iarray) i =
  Iarray.get xs i
[@@vox.requires inside]

let some (x : int option) = Option.is_some x
let none (x : int option) = Option.is_none x

let correct levels flags i value =
  if inside levels i && inside flags i && Iarray.get flags i then
    some value && Option.get value = max 0 (Iarray.get levels i)
  else none value

let sample levels flags i =
  if inside levels i && inside flags i && enabled flags i then
    Some (reading levels i)
  else None
[@@vox.ensures correct]
