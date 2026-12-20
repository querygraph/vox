type aspect = Stop | Wait | Go

let next a =
  match a with
  | Stop -> Wait
  | Wait -> Go
  | Go -> Stop

let advance enabled held current =
  let ready = enabled && not held in
  if ready then next current else current

let rec drive start = function
  | [] -> start
  | (enabled, held) :: rest ->
      let later = advance enabled held start in
      drive later rest

let cycles a = next (next (next a)) = a [@@vox.check]

let hold_blocks enabled a = advance enabled true a = a [@@vox.check]
