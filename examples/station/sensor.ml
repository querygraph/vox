let at_least x (threshold : int) = x >= threshold

let hot readings threshold =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i -> at_least (Iarray.get readings i) threshold)

let ordered readings low high =
  Aurox.Parallel.init ~jobs:8 ~grain:1024 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      high < low || not (at_least x high) || at_least x low)
[@@vox.check]
