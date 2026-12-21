val keep_count : int -> int iarray -> bool
val clean : int -> int
val nonnegative : int iarray -> int -> int -> bool
val clamp : int iarray -> int iarray [@@vox.ensures_each nonnegative]

val kept : int -> int iarray -> int -> int -> bool

val recent : int -> int iarray -> int iarray
  [@@vox.requires keep_count]
  [@@vox.ensures_each kept]

val positions : int -> int iarray -> int iarray
  [@@vox.requires keep_count]
  [@@vox.ensures_each kept]

val together :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int iarray -> int iarray
  [@@vox.requires keep_count]
  [@@vox.ensures_each kept]
