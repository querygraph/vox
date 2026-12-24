type tree = Leaf | Node of tree * int * tree
let rec size t = match t with Leaf -> 0 | Node (l, _, r) -> size l + 1 + size r
let rec mirror t = match t with Leaf -> Leaf | Node (l, n, r) -> Node (mirror r, n, mirror r)
let same t = size (mirror t) = size t [@@vox.check]
