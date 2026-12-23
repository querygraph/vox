(* A time of day, in minutes since midnight. *)
type t = int

let real time = 0 <= time && time < 24 * 60

let kept (_ : int) time = real time
let still (_ : t) time = real time
let on_dial (_ : t) hour = 0 <= hour && hour < 24

let at minutes = if real minutes then minutes else 0
let snooze time = (time + 9) mod (24 * 60)
let hour time = time / 60
