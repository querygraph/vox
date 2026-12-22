(* Both operations check the same 1,024 independent batches.
   The expected decision comes from the way each batch was made. *)
let size = 1024 and cap = 1500 and width = 1024

let make i =
  let length, fault =
    match i mod 4 with
    | 0 -> 0, None
    | 1 -> width, Some 0
    | 2 -> width, Some (width - 1)
    | _ -> width, None in
  let sizes = Iarray.init length (fun j ->
    if Some j = fault then (if i mod 8 < 4 then 0 else cap + 1)
    else if j mod 3 = 0 then cap else 1 + j mod cap) in
  sizes, Option.is_none fault

let () =
  let task = int_of_string Sys.argv.(3) in
  let batches = Iarray.init size make in
  let accepts = match task with
    | 0 -> Frames.ready
    | 1 -> (fun limit sizes -> not (Frames.rejected limit sizes))
    | _ -> invalid_arg "unknown decision" in
  let check i =
    let sizes, expected = Iarray.get batches i in
    accepts cap sizes = expected in
  Runner.run ~size ~depth:task ~grain:8 ~failure:"batch validation" check
