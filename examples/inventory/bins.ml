type bin = { count : int; floor : int; locked : bool }

let available b = not b.locked && b.floor < b.count

let picked b result =
  b.floor = result.floor && b.locked = result.locked &&
  if available b then result.count = b.count - 1
  else result.count = b.count

let pick b =
  if available b then { b with count = b.count - 1 } else b

let agrees bins i j =
  if 0 <= i && i < Iarray.length bins && 0 <= j && j < Iarray.length bins then
    let x = Iarray.get bins i in
    let y = Iarray.get bins j in
    i <> j || (x.count = y.count && x.floor = y.floor && x.locked = y.locked)
  else true

let batch pool ~jobs ~grain bins =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length bins)
    (fun i -> pick (Iarray.get bins i))

let audit pool ~jobs ~grain bins =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length bins)
    (fun i -> picked (Iarray.get bins i) (pick (Iarray.get bins i)))
