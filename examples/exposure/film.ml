let calibrated (black : int) (_ : int iarray) =
  0 <= black && black <= 255

let correct black pixels i value =
  calibrated black pixels && 0 <= i && i < Iarray.length pixels &&
  0 <= value && value <= 255 &&
  let raw = Iarray.get pixels i in
  if raw <= black then value = 0
  else if raw >= black + 255 then value = 255
  else value + black = raw

let allowed (black : int) (_ : int) = 0 <= black && black <= 255
let level black raw =
  if raw <= black then 0 else min 255 (raw - black)
[@@vox.requires allowed]

let develop black pixels =
  let out = Array.make (Iarray.length pixels) 0 in
  for i = 0 to Iarray.length pixels - 1 do
    let raw = Iarray.get pixels i in
    out.(i) <- level black raw
  done;
  Iarray.of_array out
[@@vox.requires calibrated]
[@@vox.ensures_each correct]

let direct black pixels =
  Iarray.map (fun raw -> level black raw) pixels
[@@vox.requires calibrated]
[@@vox.ensures_each correct]
