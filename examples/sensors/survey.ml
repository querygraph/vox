let batch pool ~jobs ~grain xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> Gauge.clamp (Iarray.get xs i))
let audit pool ~jobs ~grain xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> Gauge.clean (Iarray.get xs i))
