let exact reading answer =
  match reading with
  | None -> answer = 0
  | Some n -> if n = max_int then answer = n else answer = n + 1

let tick = function
  | Some n when n < max_int -> n + 1
  | Some n -> n
  | None -> 0

let inside (table : int iarray) i = 0 <= i && i < Iarray.length table
let cell (table : int iarray) i = Iarray.get table i

let read table fallback = function
  | Some i when inside table i -> cell table i
  | _ -> fallback

let batch pool ~jobs ~grain readings =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length readings)
    (fun i -> tick (Iarray.get readings i))

let strict pool ~jobs ~grain readings =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length readings)
    (fun i ->
      match Iarray.get readings i with
      | Some n when n < max_int -> n + 1
      | None -> invalid_arg "missing"
      | _ -> invalid_arg "full")

let sample pool ~jobs ~grain table fallback keys =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length keys)
    (fun i ->
      match Iarray.get keys i with
      | Some j when inside table j -> cell table j
      | _ -> fallback)
