let keep_count n (_ : int iarray) = n >= 0

let clean x = max 0 x

let nonnegative xs i value =
  i >= 0 && i < Iarray.length xs &&
  let input = Iarray.get xs i in
  value = (if input < 0 then 0 else input)

let clamp xs = Iarray.map clean xs
[@@vox.ensures_each nonnegative]

let kept n xs i value =
  0 <= i && i < Iarray.length xs &&
  if Iarray.length xs - i > n then value = 0
  else nonnegative xs i value

let recent n xs =
  Iarray.mapi (fun i x ->
    if i < Iarray.length xs - n then 0 else clean x) xs
[@@vox.requires keep_count]
[@@vox.ensures_each kept]

let positions n xs =
  Iarray.init (Iarray.length xs) (fun i ->
    if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
[@@vox.requires keep_count]
[@@vox.ensures_each kept]

let together pool ~jobs ~grain n xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
[@@vox.requires keep_count]
[@@vox.ensures_each kept]
