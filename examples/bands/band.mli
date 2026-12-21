type band = { start : int; stop : int; active : bool }

val allowed : band -> int -> bool
val advanced : band -> int -> int -> bool
val next : band -> int -> int [@@vox.ensures advanced] [@@vox.law]
val exact : band -> int -> bool [@@vox.check]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  band -> int iarray -> int iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  band -> int iarray -> bool iarray [@@vox.check]
