val loud : int iarray -> int -> int -> bool
val mix : int iarray -> int iarray
  [@@vox.ensures_each loud]
val start : int iarray -> int
val on : bool iarray -> int -> bool
val some : 'a iarray -> int -> 'a option
val size : 'a iarray -> int
val quiet : int iarray -> bool
  [@@vox.check]
