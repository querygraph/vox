let clip n = Int.max (-100) (min 100 n)

let change x y =
  let delta = abs (clip x - clip y) in
  assert (0 <= delta && delta <= 200);
  delta

let before pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i ->
      let left = max 0 (Int.pred i) in
      change (Iarray.get a left) (Iarray.get a i))

let after pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i ->
      let right = Int.min (succ i) (pred (Iarray.length a)) in
      change (Iarray.get a i) (Iarray.get a right))
