let within pixel = 0 <= pixel && pixel < 65_536

let blue_at pixel offset =
  match offset with
  | None -> not (within pixel)
  | Some i -> within pixel && i = pixel + pixel + pixel + 2

let blue pixel =
  if within pixel then Some (3 * pixel + 2) else None

let channel bytes pixel =
  match blue pixel with
  | None -> None
  | Some i ->
      if 0 <= i && i < Iarray.length bytes then Some (Iarray.get bytes i)
      else None

let exact pixel = blue_at pixel (blue pixel)

let gather pool ~jobs ~grain bytes pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> channel bytes (Iarray.get pixels i))

let audit pool ~jobs ~grain pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> exact (Iarray.get pixels i))
