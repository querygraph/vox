(* The client is an independent native test. Use wider arithmetic
   for the reference so the boundary belongs to the data. *)
let arrays =
  Iarray.init 128 (fun n -> Iarray.init n (fun k -> 1000 * n + k))

let index n = function
  | 0 -> min_int
  | 1 -> min_int + 1
  | 2 -> max_int - 1
  | 3 -> max_int
  | 4 -> n - 1
  | 5 -> n
  | 6 -> n + 1
  | 7 -> n - 2
  | k -> k - 260

let check slot =
  let n = slot mod 128 in
  let i = index n (slot / 128) in
  let next = Int64.succ (Int64.of_int i) in
  let prev = Int64.pred (Int64.of_int i) in
  let after = Int64.min (Int64.of_int max_int) next in
  let before = Int64.max (Int64.of_int min_int) prev in
  let neighbor =
    if next > 0L && next < Int64.of_int n then 1000 * n + Int64.to_int next
    else -1 in
  Cursor.advance i = Int64.to_int after &&
  Cursor.retreat i = Int64.to_int before &&
  Cursor.forward i && Cursor.reversible i &&
  Cursor.cycle i = Int64.to_int next &&
  Cursor.next (Iarray.get arrays n) i (-1) = neighbor

let () =
  let results = Aurox.Parallel.init ~jobs:8 ~grain:128 65_536 check in
  if not (Iarray.for_all Fun.id results) then failwith "bad cursor";
  Printf.printf "%d cursor checks passed\n" (Iarray.length results)
