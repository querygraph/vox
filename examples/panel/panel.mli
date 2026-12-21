val correct : int iarray -> int -> int -> bool
val advance : int -> int

val press : int iarray -> int iarray
  [@@vox.ensures_each correct]

val again :
  Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> int iarray
  [@@vox.ensures_each correct]
