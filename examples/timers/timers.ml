type phase = Waiting | Running | Finished

let running n = n > 0

let start = function
  | Waiting -> Running
  | Running -> Running
  | Finished -> Finished

let tick n = n - 1

let left n = if running n then tick n else 0

let update expired phase =
  if expired then Finished else start phase

let terminal expired =
  update expired Finished = Finished

let rec close = function
  | [] -> []
  | (_ : phase) :: xs -> Finished :: close xs

let rec done_all = function
  | [] -> true
  | x :: xs -> x = Finished && done_all xs

let closed xs = done_all (close xs)

let timers input =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length input)
    (fun i -> left (Iarray.get input i))

let valid input =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length input)
    (fun i ->
      let n = Iarray.get input i in
      let t = left n in
      if running n then t >= 0 && t < n else t = 0)
