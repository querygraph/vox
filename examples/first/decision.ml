let keep granted expired =
  match granted, expired with
  | false, false -> false
  | false, true -> false
  | true, false -> true
  | true, true -> false
