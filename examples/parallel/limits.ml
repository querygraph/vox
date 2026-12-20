let broken readings =
  Aurox.Parallel.init ~jobs:4 ~grain:1 (Iarray.length readings)
    (fun i ->
      if i = 0 then invalid_arg "first"
      else Iarray.get readings i + 1)
