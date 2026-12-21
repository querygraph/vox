val batch :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  Gauge.reading iarray -> Gauge.reading iarray
val audit :
  Aurox.Parallel.pool -> jobs:int -> grain:int ->
  Gauge.reading iarray -> bool iarray [@@vox.check]
