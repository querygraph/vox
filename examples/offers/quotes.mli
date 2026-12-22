val funded : int -> int iarray -> bool
val affordable : int -> int iarray -> int -> bool

val price : int -> int iarray -> int option
  [@@vox.requires funded]
  [@@vox.first affordable]

val position : int -> int iarray -> int option
  [@@vox.requires funded]
  [@@vox.first affordable]

val withdrawn : int option iarray -> int option option
