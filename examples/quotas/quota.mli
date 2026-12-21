type quota = { used : int; limit : int; paused : bool }

val empty : int -> quota
val open_slot : quota -> bool
val correct : quota -> quota -> bool
val reserve : quota -> quota [@@vox.ensures correct] [@@vox.law]
val first : int -> quota
val valid : int -> bool [@@vox.check]

val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> quota iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  int iarray -> bool iarray [@@vox.check]
