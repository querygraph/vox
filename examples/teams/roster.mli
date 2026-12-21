val freeze :
  Aurox.Parallel.pool -> 'a Badge.badge list iarray -> 'a Badge.badge list iarray
val review :
  Aurox.Parallel.pool -> 'a Badge.badge list iarray -> bool iarray [@@vox.check]
val singles : 'a Badge.badge iarray -> bool iarray [@@vox.check]
