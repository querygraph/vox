(* Choose Verify above limit. Try changing the last 100 to 99. *)
let display volume = Printf.printf "Volume %d\n" volume

let nonnegative n = if n < 0 then 0 else n

let correct n volume =
  if n < 0 then volume = 0
  else if n > 100 then volume = 100
  else volume = n

let limit n =
  let level = nonnegative n in
  if level > 100 then 100 else level
[@@vox.ensures correct]

let () = display (limit 101)
