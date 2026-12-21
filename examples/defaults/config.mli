val present : int option -> bool
val extract : int option -> int [@@vox.requires present]

val chosen : int -> int option -> int -> bool
val read : int -> int option -> int [@@vox.ensures chosen]
val choose : int -> int option -> int [@@vox.ensures chosen]

val expected : int -> int option iarray -> int -> int -> bool

val fill :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int option iarray -> int iarray
  [@@vox.ensures_each expected]

val select :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int -> int option iarray -> int iarray
  [@@vox.ensures_each expected]
