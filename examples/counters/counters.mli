val usable : int iarray -> bool

val increment : int iarray -> int iarray
  [@@vox.requires usable]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> int iarray
  [@@vox.requires usable]
  [@@vox.same_as increment]

val present : int option iarray -> bool
val extract : int option iarray -> int iarray
  [@@vox.requires present]
