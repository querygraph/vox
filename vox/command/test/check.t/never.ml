type t = A | B
let same a b = match a, b with A, A | B, B -> true | _ -> false
let wrong a b = same a b [@@vox.check]
