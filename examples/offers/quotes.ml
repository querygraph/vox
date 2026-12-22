let funded (budget : int) (_ : int iarray) = 0 <= budget

let affordable (budget : int) (prices : int iarray) i =
  0 <= i && i < Iarray.length prices &&
  let p = Iarray.get prices i in 0 <= p && p <= budget

let price (budget : int) (prices : int iarray) =
  Iarray.find_opt (fun p -> p >= 0 && budget >= p) prices
[@@vox.requires funded]
[@@vox.first affordable]

let position (budget : int) (prices : int iarray) =
  Iarray.find_index (fun p -> p >= 0 && budget >= p) prices
[@@vox.requires funded]
[@@vox.first affordable]

let withdrawn (prices : int option iarray) =
  Iarray.find_opt (fun x -> Option.is_none x) prices
