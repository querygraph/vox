type reading = { station : int; level : int }
val clamp : reading -> reading [@@vox.law]
val clean : reading -> bool [@@vox.check]
