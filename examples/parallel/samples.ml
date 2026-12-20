let raise_one x = if x < max_int then x + 1 else x

let adjust readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i -> raise_one (Iarray.get readings i))

let monotone readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      x <= raise_one x)

let peaks (left : int iarray) right =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length left)
    (fun i ->
      let x = Iarray.get left i in
      if i < Iarray.length right then
        let y = Iarray.get right i in
        if x < y then y else x
      else x)

let accept readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i ->
      let x = Iarray.get readings i in
      if x < 0 then invalid_arg "negative reading"
      else if x = max_int then invalid_arg "missing reading"
      else x)

let copy readings =
  Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
    (fun i -> Iarray.get readings i)
