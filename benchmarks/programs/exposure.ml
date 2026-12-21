(* Each row is a separate verified call. Prepare expected bytes
   using wider arithmetic before starting the timer. *)
type row = { black : int; pixels : int iarray; expected : int iarray }

let make i =
  let black = i land 255 in
  let pixels = Iarray.init 1024 (fun j ->
    match j with
    | 0 -> min_int
    | 1 -> max_int
    | _ -> ((i * 257 + j * 601) land 1023) - 256) in
  let expected = Iarray.map (fun x ->
    let raw = Int64.sub (Int64.of_int x) (Int64.of_int black) in
    Int64.to_int (Int64.max 0L (Int64.min raw 255L))) pixels in
  { black; pixels; expected }

let () =
  let size = 256 and task = int_of_string Sys.argv.(3) in
  let rows = Iarray.init size make in
  let check i =
    let { black; pixels; expected } = Iarray.get rows i in
    if not (Film.calibrated black pixels) then invalid_arg "black level";
    let actual =
      match task with
      | 0 -> Film.develop black pixels
      | 1 -> Film.direct black pixels
      | _ -> invalid_arg "exposure task" in
    Iarray.length actual = Iarray.length expected &&
    Iarray.for_all2 Int.equal actual expected in
  Runner.run ~size ~depth:task ~grain:4 ~failure:"exposure" check
