val display : int -> unit
val trace : int -> int
val valid : int -> int -> bool
val follows : int -> int -> int -> bool
val advance : int -> int -> int [@@vox.requires valid] [@@vox.ensures follows]
