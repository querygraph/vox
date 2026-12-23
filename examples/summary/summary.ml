type range = { low : int; high : int }

(* The range of the readings so far. It always contains zero. *)
let around_zero r = r.low <= 0 && 0 <= r.high
let so_far _readings _seen r = around_zero r
let correct _readings r = around_zero r

let widen r n =
  { low = (if n < r.low then n else r.low); high = (if n > r.high then n else r.high) }

let extent (readings : int iarray) =
  Iarray.fold_left widen { low = 0; high = 0 } readings
[@@vox.invariant so_far] [@@vox.ensures correct]

(* A sensor that is off sends a negative number. *)
let valid = function None -> true | Some n -> n >= 0
let valid_so_far _readings _seen last = valid last
let last_valid _readings last = valid last

let latest (readings : int iarray) =
  Iarray.fold_left (fun last n -> if n < 0 then last else Some n) None readings
[@@vox.invariant valid_so_far] [@@vox.ensures last_valid]

(* An alarm stays on. *)
let stays_on _limit _readings _i before after = not before || after

let alarm limit (readings : int iarray) =
  Iarray.fold_left (fun on n -> on || n > limit) false readings
[@@vox.step stays_on]

(* Did the range move since yesterday? *)
let differs a b moved = moved = (a.low <> b.low || a.high <> b.high)
let moved (a : range) (b : range) = a <> b [@@vox.ensures differs]
