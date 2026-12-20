let lookup table i =
  if 0 <= i && i < Iarray.length table then Iarray.get table i
  else -1

let follow table i = lookup table (lookup table i)

let same_slot table i j =
  i <> j || lookup table i = lookup table j
[@@vox.check]

let same_tag (flags : bool iarray) i j =
  let n = Iarray.length flags in
  if 0 <= i && i < n && 0 <= j && j < n then
    let a = Iarray.get flags i in
    let b = Iarray.get flags j in
    a = b || i <> j
  else true
[@@vox.check]

let with_sentinel items = Iarray.length items + 1
