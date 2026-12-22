val ready : int -> int -> int -> bool
val covered : int -> int -> int -> int -> bool
val pay : int -> int -> int -> int
  [@@vox.requires ready]
  [@@vox.ensures covered]
