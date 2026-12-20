let drive hot fault = Wire.level (hot || fault)

let visible hot fault =
  let lit = Wire.level (drive hot fault) in
  (not fault || lit) && (not hot || lit)
[@@vox.check]
