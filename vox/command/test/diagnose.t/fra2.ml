let fits cap (sizes : int iarray) i =
  0 <= i && i < Iarray.length sizes &&
  let n = Iarray.get sizes i in 0 < n && n <= cap

let invalid cap (sizes : int iarray) i =
  0 <= i && i < Iarray.length sizes &&
  let n = Iarray.get sizes i in n <= 0 || n > cap

let ready (cap : int) (sizes : int iarray) =
  Iarray.for_all (fun n -> n >= 0 && cap >= n) sizes
[@@vox.test fits]

let rejected (cap : int) (sizes : int iarray) =
  Iarray.exists (fun n -> n <= 0 || cap < n) sizes
[@@vox.test invalid]

let incomplete (sizes : int option iarray) =
  Iarray.exists (fun n -> Option.is_none n) sizes
