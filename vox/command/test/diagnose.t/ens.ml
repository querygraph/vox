let small _ r = r < 100
let f a = if a < 1000 then a else 0 [@@vox.ensures small]
