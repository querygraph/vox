val valid : int -> bool
val limit : int -> int
  [@@vox.requires valid]
val fair : int -> int -> bool
val line : int -> int
  [@@vox.requires valid]
  [@@vox.ensures fair]
