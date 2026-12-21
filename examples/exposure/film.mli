val calibrated : int -> int iarray -> bool
val correct : int -> int iarray -> int -> int -> bool

val develop : int -> int iarray -> int iarray
  [@@vox.requires calibrated]
  [@@vox.ensures_each correct]

val direct : int -> int iarray -> int iarray
  [@@vox.requires calibrated]
  [@@vox.ensures_each correct]
