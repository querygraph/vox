val valid : int -> int -> bool
val fair : int -> int -> int -> bool
val total : int -> int -> int
  [@@vox.requires valid]
  [@@vox.ensures fair]
