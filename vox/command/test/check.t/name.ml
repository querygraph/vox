type t = A | B
let flip = function A -> B | B -> A
let same a b = match a, b with A, A | B, B -> true | _ -> false
let twice x = same (flip (flip x)) x [@@vox.check]
