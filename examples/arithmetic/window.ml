let get a start len i absent =
  let n = Iarray.length a in
  if 0 <= start && start <= n &&
     0 <= len && len <= n - start && 0 <= i && i < len
  then Iarray.get a (start + i)
  else absent

let clamp x = if x < 0 then 0 else if x > 255 then 255 else x

let byte x =
  let y = clamp x in
  y >= 0 && y < 256
[@@vox.check]
