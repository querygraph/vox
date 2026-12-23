let wanted granted expired = granted && not expired

let keep granted expired =
  match granted, expired with
  | false, false -> false
  | false, true -> false
  | true, false -> true
  | true, true -> false

let agrees granted expired =
  keep granted expired = wanted granted expired
[@@vox.check]
