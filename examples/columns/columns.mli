val aligned : ('a * 'b) list -> 'a list * 'b list -> bool
val split : ('a * 'b) list -> 'a list * 'b list
  [@@vox.ensures aligned] [@@vox.law]
val join : 'a list -> 'b list -> ('a * 'b) list
