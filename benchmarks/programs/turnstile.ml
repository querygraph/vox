(* Read the same event streams with a private reference and with a
   fold. Use wider arithmetic and clamp after every event in the oracle.
   Only the per-room functions and their helpers are verified. *)
type room = { capacity : int; initial : int; events : bool iarray; expected : int }

let make i =
  let capacity = match i mod 4 with
    | 0 -> 0 | 1 -> 2 | 2 -> 37 | _ -> max_int in
  let initial = if i land 4 = 0 then 0 else capacity in
  let events = Iarray.init 1024 (fun j ->
    ((j * 12_389 + i * 257) land 65_535) < 8192 * (1 + i mod 7)) in
  let upper = Int64.of_int capacity in
  let count = ref (Int64.of_int initial) in
  Iarray.iter (fun entering ->
    let next = Int64.add !count (if entering then 1L else -1L) in
    count := Int64.min upper (Int64.max 0L next)) events;
  { capacity; initial; events; expected = Int64.to_int !count }

let () =
  let size = 1024 and task = int_of_string Sys.argv.(3) in
  let rooms = Iarray.init size make in
  let check i =
    let { capacity; initial; events; expected } = Iarray.get rooms i in
    Gate.valid capacity initial events &&
    match task with
    | 0 -> Gate.count capacity initial events = expected
    | 1 -> Gate.accumulate capacity initial events = expected
    | _ -> invalid_arg "turnstile task" in
  Runner.run ~size ~depth:task ~grain:8 ~failure:"turnstile" check
