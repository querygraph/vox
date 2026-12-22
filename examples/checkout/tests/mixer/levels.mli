val inside : 'a iarray -> int -> bool
val bounded : int iarray -> int -> int -> bool
val level : int iarray -> int -> int
  [@@vox.requires inside]
  [@@vox.ensures bounded]
val known : 'a iarray -> int -> 'a -> bool
val item : 'a iarray -> int -> 'a
  [@@vox.requires inside]
  [@@vox.ensures known]
val first : 'a iarray -> 'a option
val sized : 'a iarray -> int -> bool
val count : 'a iarray -> int
  [@@vox.ensures sized]
