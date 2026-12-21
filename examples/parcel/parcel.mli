type 'a parcel = East of 'a * bool | West of bool * 'a | Empty

val address : 'a -> 'a parcel -> 'a [@@vox.law]
val stamp : 'a parcel -> 'a parcel
val stamped : 'a parcel -> bool
val ready : 'a parcel -> bool [@@vox.check]
val pick : 'a -> 'a parcel -> 'a [@@vox.law]
val batch : 'a parcel list -> 'a parcel list
val complete : 'a parcel list -> bool
val sent : 'a parcel list -> bool [@@vox.check]
val priority : 'a option * 'a option -> 'a option [@@vox.law]
