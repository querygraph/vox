val positive : int -> int iarray -> bool
val numbered : int -> int iarray -> int -> int -> bool

val number_rows : int -> int iarray -> int iarray
  [@@vox.requires positive]
  [@@vox.ensures_each numbered]

val matches : int -> int iarray -> int -> int -> bool

val paint :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int iarray -> int iarray
  [@@vox.requires positive]
  [@@vox.ensures_each matches]
