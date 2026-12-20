val within : 'a iarray -> int -> bool
val take : 'a iarray -> int -> 'a [@@vox.requires within]

val ready : int -> bool
val shipped : int -> int -> bool
val ship : int -> int [@@vox.requires ready] [@@vox.ensures shipped]
