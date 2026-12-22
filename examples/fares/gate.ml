let buy age =
  if Fare.valid age then Some (Fare.ticket age) else None

let allowed age =
  match buy age with
  | None -> age < 0
  | Some _ -> 0 <= age
[@@vox.check]
