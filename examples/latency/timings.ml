let too_slow budget (times : int iarray) i =
  0 <= i && i < Iarray.length times && Iarray.get times i > budget

let slow (budget : int) (times : int iarray) =
  Iarray.find_index (fun ms -> ms > budget) times
[@@vox.first too_slow]

let negative ms = ms < 0

let clock_error (times : int iarray) =
  Iarray.find_index negative times

let missing (times : int option iarray) =
  Iarray.find_index (fun t -> Option.is_none t) times
