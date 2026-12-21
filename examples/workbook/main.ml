open Gauge

let () =
  let input =
    [: { station = 3; level = -4 }
     ; { station = 1; level = 29 }
     ; { station = 8; level = 30 } :]
  in
  let rows = Aurox.Parallel.with_pool (fun pool ->
    Survey.batch pool ~jobs:4 ~grain:1 input)
  in
  let hot = Sensor.hot (Iarray.map (fun r -> r.level) rows) 30 in
  Iarray.iteri (fun i r ->
    let high = Iarray.get hot i in
    let fan = Wire.level (Fan.drive Fan.Auto high) in
    let lamp = Wire.level (Lamp.drive high false) in
    Printf.printf "%d level %d fan %b lamp %b\n" r.station r.level fan lamp)
    rows
