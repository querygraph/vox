[@@@vox.only limit]

let display n = Printf.printf "volume %d\n" n

let nonnegative n =
  if n < 0 then 0 else n

let correct n level =
  if n < 0 then level = 0
  else if n > 100 then level = 100
  else level = n

let limit n =
  let level = nonnegative n in
  if level > 100 then 100 else level
[@@vox.ensures correct]

let () =
  match Array.to_list Sys.argv with
  | [_; value] -> display (limit (int_of_string value))
  | _ -> ()
