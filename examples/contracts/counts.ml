let valid (xs : int iarray) i = 0 <= i && i < Iarray.length xs
let selected xs i x = valid xs i && Iarray.get xs i = x
let read (xs : int iarray) (i : int) = Iarray.get xs i

let batch xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> read xs i)

let correct xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> read xs i = Iarray.get xs i)
