(* An oven has a door and a heater, each with its own small module. *)

module Heat = struct
  type t = { degrees : int }

  let hottest = 250
  let safe (_ : int) heat = 0 <= heat.degrees && heat.degrees <= hottest

  let set degrees = { degrees = max 0 (min hottest degrees) }
  [@@vox.ensures safe]
end

module Door = struct
  type t = Open | Closed

  let push = function Open -> Closed | Closed -> Open
end

let ready door (heat : Heat.t) =
  match door with Door.Open -> false | Door.Closed -> heat.degrees >= 180

let fair (_ : int) minutes = 5 <= minutes && minutes <= 30

(* A hotter oven needs less time. *)
let bake degrees =
  let heat = Heat.set degrees in
  30 - heat.degrees / 10
[@@vox.ensures fair]
