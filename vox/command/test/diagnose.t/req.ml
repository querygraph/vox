let ok a = a > 2
let g a = a - 1 [@@vox.requires ok]
let f a = if a > 1 then g a else 0
