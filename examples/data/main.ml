open Channel

let () =
  let samples = [Reading "oak"; Missing; Conflict ("ash", "elm"); Reading "oak"] in
  let values = List.map value samples in
  let packed = Pack.compact values in
  Printf.printf "full %b, values %s\n" (Pack.full values)
    (String.concat ", " (Pack.contents packed))
