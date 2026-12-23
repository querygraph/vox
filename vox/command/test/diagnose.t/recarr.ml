type t = { a : int; b : bool }
let f (ts : t iarray) = Iarray.map (fun t -> { t with a = t.a + 1 }) ts
