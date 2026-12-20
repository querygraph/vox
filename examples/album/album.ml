type 'a page = Tile of 'a | Spread of 'a page * 'a page

let rec fill fallback = function
  | Tile None -> Tile (Some fallback)
  | Tile (Some x) -> Tile (Some x)
  | Spread (l, r) -> Spread (fill fallback l, fill fallback r)

let rec complete = function
  | Tile None -> false
  | Tile (Some _) -> true
  | Spread (l, r) -> complete l && complete r

let filled fallback page = complete (fill fallback page)
[@@vox.check]

let rec render fallback = function
  | Tile None -> Tile fallback
  | Tile (Some x) -> Tile x
  | Spread (l, r) -> Spread (render fallback l, render fallback r)
