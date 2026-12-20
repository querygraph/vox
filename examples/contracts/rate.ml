let room x = x < max_int
let advanced (x : int) y = y > x

let step (x : int) = x + 1
[@@vox.requires room]
[@@vox.ensures advanced]

let saturate x = if room x then step x else x

let forward x = saturate x >= x [@@vox.check]

let undo x = step x - 1 = x
[@@vox.requires room]
[@@vox.check]
