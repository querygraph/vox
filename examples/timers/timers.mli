type phase = Waiting | Running | Finished
val running : int -> bool
val start : phase -> phase
val tick : int -> int [@@vox.requires running]
val left : int -> int
val update : bool -> phase -> phase
val terminal : bool -> bool [@@vox.check]
val close : phase list -> phase list [@@vox.law]
val done_all : phase list -> bool
val closed : phase list -> bool [@@vox.check]
val timers : int iarray -> int iarray
val valid : int iarray -> bool iarray [@@vox.check]
