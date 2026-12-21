type code = Low | High | Gap | Reserved
type symbol = Bit of bool | Missing | Unknown
val decode : code -> symbol
val encode : symbol -> code
val lossless : code -> bool [@@vox.check]
val decode_batch : jobs:int -> grain:int -> code iarray -> symbol iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int -> code iarray -> bool iarray
  [@@vox.check]
