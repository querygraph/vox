val valid : 'a iarray -> int -> bool
val read : 'a iarray -> int -> 'a [@@vox.requires valid]
val find : 'a iarray -> int -> 'a option
