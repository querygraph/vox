type 'a plan =
  | Send of 'a option
  | Receive of 'a option
  | Choose of 'a plan * 'a plan
  | Offer of 'a plan * 'a plan
val peer : 'a plan -> 'a plan [@@vox.law]
val fits : 'a plan -> 'b plan -> bool
val compatible : 'a plan -> bool [@@vox.check]
val partners : Aurox.Parallel.pool -> 'a plan iarray -> 'a plan iarray
val validate : Aurox.Parallel.pool -> 'a plan iarray -> bool iarray [@@vox.check]
