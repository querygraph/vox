let add x delta =
  if delta > 0 then
    if x > max_int - delta then max_int else x + delta
  else
    if x < min_int - delta then min_int else x + delta

let reverse x =
  if x = min_int then max_int else -x

let plus x y = (x + y [@vox.wrap])
let minus x y = (x - y [@vox.wrap])
let undo x y = minus (plus x y) y = x

let shift readings deltas =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      if i < Iarray.length deltas then add x (Iarray.get deltas i)
      else x)

let monotone readings delta =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      delta < 0 || add x delta >= x)
