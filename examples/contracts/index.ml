let valid xs i = 0 <= i && i < Iarray.length xs
let read xs i = Iarray.get xs i
let find xs i = if valid xs i then Some (read xs i) else None
