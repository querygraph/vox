(* A board of any width and height, stored row after row in one string. *)
type size = { width : int; height : int }

let most = 10_000

let fits size = 0 <= size.width && size.width <= most && 0 <= size.height && size.height <= most

let on_board size ~x ~y = fits size && 0 <= x && x < size.width && 0 <= y && y < size.height

let position size ~x ~y = (y * size.width) + x
[@@vox.requires on_board]

let stored size cells ~x ~y = on_board size ~x ~y && String.length cells = size.width * size.height

let cell size cells ~x ~y = String.get cells (position size ~x ~y)
[@@vox.requires stored]

let cell_or size cells ~x ~y ~outside =
  if stored size cells ~x ~y then cell size cells ~x ~y else outside

(* No two squares share a position, because a position leads back to its square. *)
let leads_back size ~x ~y =
  if on_board size ~x ~y then
    let p = position size ~x ~y in
    p / size.width = y && p mod size.width = x
  else true
[@@vox.check]
