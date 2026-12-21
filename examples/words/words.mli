val begins : bool iarray -> int -> bool -> bool

val mark : Aurox.Parallel.pool -> bool iarray -> bool iarray
  [@@vox.ensures_each begins]

val direct : bool iarray -> bool iarray
  [@@vox.ensures_each begins]

val per_item : Aurox.Parallel.pool -> bool iarray -> bool iarray
  [@@vox.ensures_each begins]
