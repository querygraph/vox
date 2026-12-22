val valid : int -> bool
val correct : int -> int -> bool
val ticket : int -> int
  [@@vox.requires valid]
  [@@vox.ensures correct]
