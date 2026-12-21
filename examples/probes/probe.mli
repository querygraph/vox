val inside : 'a iarray -> int -> bool

val reading : int iarray -> int -> int
  [@@vox.requires inside]

val enabled : bool iarray -> int -> bool
  [@@vox.requires inside]

val correct : int iarray -> bool iarray -> int -> int option -> bool
val sample : int iarray -> bool iarray -> int -> int option
  [@@vox.ensures correct]
