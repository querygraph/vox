val within : int -> bool
val blue_at : int -> int option -> bool
val blue : int -> int option [@@vox.ensures blue_at]
val channel : 'a iarray -> int -> 'a option
val exact : int -> bool [@@vox.check]

val gather :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  'a iarray -> int iarray -> 'a option iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> bool iarray [@@vox.check]
