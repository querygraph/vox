let inverted pixels i value =
  0 <= i && i < Iarray.length pixels &&
  0 <= value && value <= 255 &&
  let raw = Iarray.get pixels i in
  if raw < 0 then value = 255
  else if raw > 255 then value = 0
  else raw + value = 255

let original pixels =
  let out = Array.make (Iarray.length pixels) 0 in
  for i = 0 to Iarray.length pixels - 1 do
    let x = Iarray.get pixels i in
    if x < 0 then out.(i) <- 255
    else if x > 255 then out.(i) <- 0
    else out.(i) <- 255 - x
  done;
  Iarray.of_array out
[@@vox.ensures_each inverted]

let direct pixels =
  Iarray.map (fun x -> 255 - min 255 (max 0 x)) pixels
[@@vox.same_as original]

let batch pool ~jobs ~grain pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> max 0 (255 - max 0 (Iarray.get pixels i)))
[@@vox.same_as original]
