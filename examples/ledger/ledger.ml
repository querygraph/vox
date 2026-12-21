let counted (_ : int iarray) (seen : int) total = 0 <= total && total <= seen

let within (xs : int iarray) n = 0 <= n && n <= Iarray.length xs

let count xs =
  Iarray.fold_left (fun n x -> if x >= 0 then n + 1 else n) 0 xs
[@@vox.invariant counted]
[@@vox.ensures within]

let credit (n : int) x =
  if x <= 0 then n
  else if max_int - x < n then max_int
  else n + x

let valid (start : int) (_ : int iarray) = start >= 0
let retained (start : int) (_ : int iarray) (_ : int) balance =
  0 <= balance && start <= balance
let covered (start : int) (_ : int iarray) balance =
  0 <= balance && start <= balance

let total start xs = Iarray.fold_left credit start xs
[@@vox.requires valid]
[@@vox.invariant retained]
[@@vox.ensures covered]
