val inverted : int iarray -> int -> int -> bool

val original : int iarray -> int iarray
  [@@vox.ensures_each inverted]

val direct : int iarray -> int iarray
  [@@vox.same_as original]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> int iarray
  [@@vox.same_as original]
