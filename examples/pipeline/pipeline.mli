val map : ('a -> 'b) -> 'a list -> 'b list
val keeps_length : ('a -> 'b) -> 'a list -> bool [@@vox.check]
val twice : ('a -> 'b) -> ('b -> 'c) -> 'a list -> 'c list
val once : ('a -> 'b) -> ('b -> 'c) -> 'a list -> 'c list [@@vox.law]
val inverted : bool list -> bool list
val defaults : 'a -> 'a option list -> 'a list
