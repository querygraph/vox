val within : int iarray -> int -> bool
val count : int iarray -> int
  [@@vox.ensures within]

val valid : int -> int iarray -> bool
val covered : int -> int iarray -> int -> bool
val total : int -> int iarray -> int
  [@@vox.requires valid]
  [@@vox.ensures covered]
