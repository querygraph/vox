type band = { start : int; stop : int; active : bool }

let allowed r n = r.active && r.start <= n && n < r.stop
let advanced r n y = if allowed r n then y = n + 1 else y = n
let next r n = if allowed r n then n + 1 else n
let exact r n = advanced r n (next r n)

let batch pool ~jobs ~grain r xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> next r (Iarray.get xs i))

let audit pool ~jobs ~grain r xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> exact r (Iarray.get xs i))
