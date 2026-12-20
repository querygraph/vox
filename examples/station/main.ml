let () =
  let readings = Iarray.of_list [18; 23; 41] in
  let samples = Sensor.hot readings 30 in
  let hot = Iarray.get samples 2 in
  let fan = Wire.level (Fan.drive Fan.Auto hot) in
  let lamp = Wire.level (Lamp.drive hot false) in
  Printf.printf "hot %b, fan %b, lamp %b\n" hot fan lamp
