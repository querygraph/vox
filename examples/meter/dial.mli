val exact : int option -> int -> bool
val tick : int option -> int [@@vox.ensures exact]

val inside : int iarray -> int -> bool
val cell : int iarray -> int -> int [@@vox.requires inside]
val read : int iarray -> int -> int option -> int

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int option iarray -> int iarray

val strict :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int option iarray -> int iarray

val sample :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> int -> int option iarray -> int iarray
