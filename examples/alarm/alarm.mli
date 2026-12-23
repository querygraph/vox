type t

val real : t -> bool
val kept : int -> t -> bool
val still : t -> t -> bool
val on_dial : t -> int -> bool

val at : int -> t [@@vox.ensures kept]
val snooze : t -> t [@@vox.requires real] [@@vox.ensures still]
val hour : t -> int [@@vox.requires real] [@@vox.ensures on_dial]
