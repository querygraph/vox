val valid : int -> int -> bool
val nonnegative : int -> int -> int -> bool
val saving : int -> int -> int
  [@@vox.requires valid]
  [@@vox.ensures nonnegative]
