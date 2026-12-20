val add : int -> int -> int
val reverse : int -> int
val plus : int -> int -> int
val minus : int -> int -> int
val undo : int -> int -> bool [@@vox.check]
val shift : int iarray -> int iarray -> int iarray
val monotone : int iarray -> int -> bool iarray [@@vox.check]
