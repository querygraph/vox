let right (a : int iarray) i answer =
  match answer with
  | None -> i < 0 || Iarray.length a <= i
  | Some v -> 0 <= i && i < Iarray.length a && v = Iarray.get a i

let read (a : int iarray) i =
  if 0 <= i && i < Iarray.length a then Some (Iarray.get a i)
  else None
