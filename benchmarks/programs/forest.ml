(* Every position holds a different finite tree. Compare the observed
   mirror directly with the input, descending in opposite directions.
   The handwritten proof of involution is a separate guarantee. *)
open Shapes

let depth = 8
let size = 1024

let rec build path = function
  | 0 -> Leaf path
  | depth ->
      Branch (build (2 * path) (depth - 1), build (2 * path + 1) (depth - 1))

let rec observed before after =
  match before, after with
  | Leaf x, Leaf y -> Int.equal x y
  | Branch (l,r), Branch (r',l') -> observed l l' && observed r r'
  | _ -> false

let () =
  let trees = Iarray.init size (fun i -> build (size + i) depth) in
  let check i =
    let tree = Iarray.get trees i in
    observed tree (mirror tree) in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong mirrored tree" check
