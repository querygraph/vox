val fits : int -> int iarray -> int -> bool
val invalid : int -> int iarray -> int -> bool

val ready : int -> int iarray -> bool
  [@@vox.test fits]

val rejected : int -> int iarray -> bool
  [@@vox.test invalid]

val incomplete : int option iarray -> bool
