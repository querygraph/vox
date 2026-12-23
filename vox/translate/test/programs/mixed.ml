(* Plain data next to arithmetic. [ready] has no integers, but it belongs with [size]. *)
type level = Low | Middle | High
type gauge = { reading : int; limit : int; open_ : bool }

let raise_level = function Low -> Middle | Middle -> High | High -> High
let settled level = raise_level (raise_level level) = High [@@vox.check]

let ready ok = ok
let size ok = if ok then max_int - 1 else 0 [@@vox.requires ready]

let room gauge = gauge.open_ && gauge.reading < gauge.limit
let fill gauge = { gauge with reading = gauge.reading + 1 } [@@vox.requires room]

let same (gauges : gauge iarray) i j =
  if 0 <= i && i < Iarray.length gauges && 0 <= j && j < Iarray.length gauges then
    let a = Iarray.get gauges i in
    let b = Iarray.get gauges j in
    i <> j || (a.reading = b.reading && a.limit = b.limit && a.open_ = b.open_)
  else true
[@@vox.check]

type lamp = { lit : bool; warm : bool }

let color (lamps : lamp iarray) i =
  if 0 <= i && i < Iarray.length lamps then
    let lamp = Iarray.get lamps i in
    if lamp.lit then if lamp.warm then 1 else if i < 3 then 2 else 3 else 0
  else 0
