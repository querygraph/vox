let half n = if n < 0 then 0 else n / 2

let inside xs i = 0 <= i && i < Iarray.length xs

let bounded (xs : int iarray) (i : int) answer = 0 <= answer && answer <= 100

let level xs i =
  let v = Iarray.get xs i in
  if v < 0 then 0 else if v > 100 then 100 else half v

let known (xs : 'a iarray) (i : int) (answer : 'a) = 0 <= i && i < Iarray.length xs

let item xs i = Iarray.get xs i

let sized xs (answer : int) = answer = Iarray.length xs

let count xs = Iarray.length xs

let first xs = if Iarray.length xs > 0 then Some (Iarray.get xs 0) else None
