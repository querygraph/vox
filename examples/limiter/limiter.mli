val ordered : int -> int -> int iarray -> bool
val within : int -> int -> int iarray -> int -> int -> bool

val direct : int -> int -> int iarray -> int iarray
  [@@vox.requires ordered]
  [@@vox.ensures_each within]

val limit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int -> int iarray -> int iarray
  [@@vox.requires ordered]
  [@@vox.same_as direct]

val clipped : int -> int -> int iarray -> int option iarray
  [@@vox.requires ordered]

val audit : int -> int -> int iarray -> int option iarray
  [@@vox.requires ordered]
  [@@vox.same_as clipped]
