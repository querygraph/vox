val ready : 'a list -> bool
val supplied : 'a list -> 'a option -> bool
val first : 'a list -> 'a option
  [@@vox.requires ready] [@@vox.ensures supplied]
val peek : 'a list -> 'a option
val safe : 'a list -> bool [@@vox.check]
val map : ('a -> 'b) -> 'a list -> 'b list
val heads : 'a list list -> 'a option list
val suffixes : 'a list -> 'a option list [@@vox.law]
val wrap : 'a -> 'a option
