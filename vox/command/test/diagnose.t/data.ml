type t = A | B | C of t * bool
let rec size = function A -> true | B -> false | C (x, b) -> size x && b
let same (a : t) = size a [@@vox.check]
