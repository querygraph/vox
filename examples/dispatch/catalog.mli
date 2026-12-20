val find : 'a iarray -> int -> 'a option [@@vox.law]
val available : int iarray -> int -> bool
val exact : int iarray -> int -> bool [@@vox.check]
