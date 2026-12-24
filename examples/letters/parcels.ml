type parcel = { weight : int; paid : bool }

let rec count test parcels =
  match parcels with
  | [] -> 0
  | parcel :: rest -> (if test parcel then 1 else 0) + count test rest

let heavier limit parcel = parcel.weight > limit

let heavy limit parcels = count (heavier limit) parcels
let unpaid parcels = count (fun parcel -> not parcel.paid) parcels

let fewer_are_heavier parcels = heavy 20 parcels <= heavy 10 parcels [@@vox.check]
let two_vans test a b = count test (a @ b) = count test a + count test b [@@vox.check]

let paid_or_not parcels =
  unpaid parcels + count (fun parcel -> parcel.paid) parcels = List.length parcels
[@@vox.check]
