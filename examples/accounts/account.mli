type account = { balance : int; frozen : bool }

val can_pay : int -> account -> bool
val pay : int -> account -> account [@@vox.requires can_pay]
