let present (x : int option) = Option.is_some x
let extract (x : int option) = Option.get x

let chosen (fallback : int) original answer =
  match original with
  | None -> answer = fallback
  | Some n -> answer = n

let read fallback x =
  if Option.is_none x then fallback else extract x

let choose (fallback : int) x = Option.value x ~default:fallback

let expected fallback (values : int option iarray) i answer =
  0 <= i && i < Iarray.length values &&
  chosen fallback (Iarray.get values i) answer

let fill pool ~jobs ~grain (fallback : int) (values : int option iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length values)
    (fun i -> Option.value ~default:fallback (Iarray.get values i))

let select pool ~jobs ~grain (fallback : int) (values : int option iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length values)
    (fun i ->
       match Iarray.get values i with
       | Some n -> n
       | None -> fallback)
