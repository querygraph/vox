val direct : int iarray -> bool iarray

val serial : int iarray -> bool iarray
  [@@vox.same_as direct]

val fresh : int iarray -> bool iarray
  [@@vox.same_as direct]

val reuse : Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> bool iarray
  [@@vox.same_as serial]
