val valid : int -> int -> bool iarray -> bool
val within : int -> int -> bool iarray -> int -> bool
val moved : int -> int -> bool iarray -> int -> int -> int -> bool

val count : int -> int -> bool iarray -> int
  [@@vox.requires valid]
  [@@vox.step moved]
  [@@vox.ensures within]

val accumulate : int -> int -> bool iarray -> int
  [@@vox.requires valid]
  [@@vox.step moved]
  [@@vox.ensures within]
