val advance : int -> int [@@vox.law]
val retreat : int -> int
val forward : int -> bool [@@vox.check]
val next : 'a iarray -> int -> 'a -> 'a
val cycle : int -> int
val reversible : int -> bool [@@vox.check]
