(* One verified call per series. The driver owns the outer loop,
   worker pool, data distribution and independent expected index. *)
let size = 1024 and width = 1024 and budget = 50

let make task i =
  let first =
    match task with
    | 0 -> Some (i mod 8)
    | 1 -> if i mod 2 = 0 then Some (width - 1) else None
    | _ -> invalid_arg "timing distribution" in
  let times = Iarray.init width (fun j ->
    match first with
    | Some hit when j >= hit -> budget + 1
    | _ -> if j mod 3 = 0 then budget else j mod budget) in
  times, first

let () =
  let task = int_of_string Sys.argv.(3) in
  let samples = Iarray.init size (make task) in
  let check i =
    let times, first = Iarray.get samples i in
    Timings.slow budget times = first in
  Runner.run ~size ~depth:task ~grain:8 ~failure:"slow request" check
