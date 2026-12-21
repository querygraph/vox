type quota = { used : int; limit : int; paused : bool }

let empty limit = { used = 0; limit; paused = false }
let open_slot q = not q.paused && q.used < q.limit

let correct q result =
  result.limit = q.limit && result.paused = q.paused &&
  if open_slot q then result.used = q.used + 1
  else result.used = q.used

let reserve q =
  if open_slot q then { q with used = q.used + 1 } else q

let first limit = reserve (empty limit)
let valid limit =
  let q = empty limit in
  correct q (first limit)

let batch pool ~jobs ~grain limits =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length limits)
    (fun i -> first (Iarray.get limits i))

let audit pool ~jobs ~grain limits =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length limits)
    (fun i -> valid (Iarray.get limits i))
