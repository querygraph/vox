let advance i =
  if i < max_int then i + 1 else i

let retreat i =
  if i > min_int then i - 1 else i

let forward i = advance i >= i

let next items i fallback =
  let n = Iarray.length items in
  if 0 <= i && i < n - 1 then Iarray.get items (i + 1)
  else fallback

let cycle i = (i + 1 [@vox.wrap])
let previous i = (i - 1 [@vox.wrap])
let reversible i = previous (cycle i) = i
