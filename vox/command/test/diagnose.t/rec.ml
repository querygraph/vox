type t = { a : int; b : bool }
let f t = { t with a = t.a + 1 }
