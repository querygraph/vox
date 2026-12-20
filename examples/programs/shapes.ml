type 'a tree =
  | Leaf of 'a
  | Branch of 'a tree * 'a tree

let rec mirror t =
  match t with
  | Leaf x -> Leaf x
  | Branch (left, right) -> Branch (mirror right, mirror left)

let rec leftmost = function
  | Leaf x -> x
  | Branch (left, _) -> leftmost left

let rightmost t = leftmost (mirror t)
