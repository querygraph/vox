val valid : int iarray -> int -> bool
val selected : int iarray -> int -> int -> bool
val read : int iarray -> int -> int
  [@@vox.requires valid]
  [@@vox.ensures selected]

val batch : int iarray -> int iarray
val correct : int iarray -> bool iarray [@@vox.check]
