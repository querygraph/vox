type mode = Auto | Override

let drive mode hot =
  match mode with
  | Auto -> Wire.level hot
  | Override -> Wire.level true

let cooling mode hot =
  let on = Wire.level (drive mode hot) in
  match mode with
  | Auto -> on = hot
  | Override -> on
[@@vox.check]
