type aspect = Stop | Wait | Go

val drive : aspect -> (bool * bool) list -> aspect [@@vox.law]
val cycles : aspect -> bool [@@vox.check]
val hold_blocks : bool -> aspect -> bool [@@vox.check]
