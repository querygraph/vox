val too_slow : int -> int iarray -> int -> bool

val slow : int -> int iarray -> int option
  [@@vox.first too_slow]

val negative : int -> bool
val clock_error : int iarray -> int option
val missing : int option iarray -> int option
