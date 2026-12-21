type bin = { count : int; floor : int; locked : bool }

val available : bin -> bool
val picked : bin -> bin -> bool
val pick : bin -> bin [@@vox.ensures picked] [@@vox.law]
val agrees : bin iarray -> int -> int -> bool [@@vox.check]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  bin iarray -> bin iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  bin iarray -> bool iarray [@@vox.check]
