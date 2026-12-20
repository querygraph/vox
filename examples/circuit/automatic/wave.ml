type state = On | Off
let has = function On -> true | Off -> false
let correct s b =
  let a = Bits.invert b in
  let both = Bits.mask (has s) a in
  (not both || a) && (not both || has s) [@@vox.check]
