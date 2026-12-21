val bump : int option -> int option
val batch : int option iarray -> int option iarray
val repeat : Aurox.Parallel.pool -> int option iarray -> int option iarray
val correct : int option iarray -> bool iarray [@@vox.check]
val verify_batch : Aurox.Parallel.pool -> int option iarray -> bool iarray [@@vox.check]
val require : Aurox.Parallel.pool -> int option iarray -> int iarray
