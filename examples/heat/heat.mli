val marked : int -> int iarray -> int -> bool -> bool

val scan : Aurox.Parallel.pool -> jobs:int -> grain:int -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val fixed : Aurox.Parallel.pool -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val tiles : grain:int -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val items : jobs:int -> grain:int -> int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]

val direct : int -> int iarray -> bool iarray
  [@@vox.ensures_each marked]
