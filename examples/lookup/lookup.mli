val right :
  int iarray -> int ->
  int option -> bool

val read :
  int iarray -> int -> int option
  [@@vox.ensures right]
