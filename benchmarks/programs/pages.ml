(* The two tree shapes have the same leaves in the same order.
   Validate every tile against its index in the original traversal. *)
open Album

let size = 1024
let leaves = 256

let photo i = if i mod 5 = 0 then None else Some i

let rec balanced start length =
  if length = 1 then Tile (photo start)
  else
    let half = length / 2 in
    Spread (balanced start half, balanced (start + half) (length - half))

let rec spine start length =
  let first = Tile (photo start) in
  if length = 1 then first
  else Spread (first, spine (start + 1) (length - 1))

let rec next i = function
  | Tile (Some value) when value = Option.value ~default:(-1) (photo i) -> i + 1
  | Tile _ -> failwith "wrong tile"
  | Spread (l,r) -> next (next i l) r

let () =
  let build, depth = match Sys.argv.(3) with
    | "balanced" -> balanced, 8
    | "spine" -> spine, leaves - 1
    | _ -> invalid_arg "expected balanced or spine" in
  let inputs = Iarray.init size (fun i -> build (i * leaves) leaves) in
  let check i =
    let page = Iarray.get inputs i in
    next (i * leaves) (fill (-1) page) = (i + 1) * leaves in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong page" check
