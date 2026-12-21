let correct (before : int iarray) i answer =
  0 <= i && i < Iarray.length before &&
  let n = Iarray.get before i in
  if n = max_int then answer = n else answer = n + 1

let advance n = if n < max_int then n + 1 else n

let press counts =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length counts)
    (fun i -> advance (Iarray.get counts i))

let again pool ~jobs ~grain counts =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length counts)
    (fun i -> advance (Iarray.get counts i))
