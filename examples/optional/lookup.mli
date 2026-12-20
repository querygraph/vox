val lookup : 'a iarray -> int -> 'a option [@@vox.law]
val exact : 'a iarray -> int -> bool [@@vox.check]
val step : int option -> int option
val advances : int -> bool [@@vox.check]
val next : int iarray -> int -> int option
val safe : int iarray -> int -> bool [@@vox.check]
