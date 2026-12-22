let loud (xs : int iarray) (i : int) answer = 0 <= answer && answer <= 200

let mix xs =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length xs)
    (fun i -> Levels.level xs i + Levels.level xs i)

let start xs = match Levels.first xs with Some x -> x | None -> 0

let on (xs : bool iarray) i = Levels.inside xs i && Levels.item xs i

let some xs i = if Levels.inside xs i then Some (Levels.item xs i) else None

let size (xs : 'a iarray) = Levels.count xs

let quiet xs = if Iarray.length xs > 0 then Levels.level xs 0 - 100 <= 0 else true
