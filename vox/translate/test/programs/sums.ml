let both x y = -1000 <= x && x <= 1000 && -1000 <= y && y <= 1000
let mix x y = (3 * x) - (y * 5) + 7 [@@vox.requires both]
let exact x y r = if both x y then r = (3 * x) - (5 * y) + 7 else true
let again x y = mix x y [@@vox.requires both] [@@vox.ensures exact]
let next x = (x + 1) [@vox.wrap]
let back x = (x - 1) [@vox.wrap]
let total x y = (x + y) [@vox.wrap]
let change x y = (x - y) [@vox.wrap]
let opposite x = (- x) [@vox.wrap]
let share x n = if n > 0 then x / n else 0
