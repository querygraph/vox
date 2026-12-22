let usable (a : int iarray) = Iarray.for_all (fun x -> x < max_int) a

let increment (a : int iarray) = Iarray.map succ a
[@@vox.requires usable]

let batch pool ~jobs ~grain (a : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length a)
    (fun i -> Iarray.get a i + 1)
[@@vox.requires usable]
[@@vox.same_as increment]

let present (a : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) a

let extract (a : int option iarray) =
  Iarray.map (fun x -> Option.get x) a
[@@vox.requires present]
