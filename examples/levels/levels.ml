let clip n =
  let x = if n < 0 then 0 else if n > 100 then 100 else n in
  assert (0 <= x && x <= 100);
  x

let normalize pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i -> clip (Iarray.get a i))

let invert pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i ->
      let light = clip (Iarray.get a i) in
      let dark = 100 - light in
      assert (0 <= dark && dark <= 100);
      dark)
