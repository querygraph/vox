type light = Red | Green | Amber
type signal = { light : light; left : int }

let next light = match light with Red -> Green | Green -> Amber | Amber -> Red
let seconds light = match light with Red -> 30 | Green -> 25 | Amber -> 3

let working { light; left } = 0 < left && left <= seconds light

(* A light counts down to one. Only then the next one comes, for all of its seconds. *)
let follows before after =
  if before.left > 1 then after = { before with left = before.left - 1 }
  else after.light = next before.light && after.left = seconds after.light

let tick signal =
  match signal with
  | { left; _ } when left > 1 -> { signal with left = left - 1 }
  | { light; _ } -> { light = next light; left = seconds (next light) }
[@@vox.requires working] [@@vox.ensures follows]

let keeps_working signal = not (working signal) || working (tick signal) [@@vox.check]

(* Two streets cross here. Cars may not come from both of them. *)
let safe a b =
  match a.light, b.light with
  | Red, _ | _, Red -> true
  | Green, (Green | Amber) | Amber, (Green | Amber) -> false

let symmetric a b = safe a b = safe b a [@@vox.check]

let stopped (signals : signal iarray) =
  Iarray.for_all (fun { light; _ } -> light = Red) signals
