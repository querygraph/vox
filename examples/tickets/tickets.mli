val direct : int iarray -> int iarray option
val fresh : jobs:int -> int iarray -> int iarray option
val next : Aurox.Parallel.pool -> jobs:int -> grain:int -> int iarray -> int iarray option
