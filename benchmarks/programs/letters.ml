(* Each run receives all the same addresses and must return them
   stamped and in order. An existing stamp permits reuse by alias. *)
open Parcel

let size = 1024
let depth = 256

let letter marked i =
  if i land 1 = 0 then East (i, marked) else West (marked, i)

let rec valid i = function
  | [] -> i
  | East (x, true) :: rest when i land 1 = 0 && x = i -> valid (i + 1) rest
  | West (true, x) :: rest when i land 1 = 1 && x = i -> valid (i + 1) rest
  | _ -> failwith "wrong address, stamp or routing"

let () =
  let marked = match Sys.argv.(3) with
    | "marked" -> true
    | "fresh" -> false
    | _ -> invalid_arg "expected marked or fresh" in
  let letters = Iarray.init size (fun i ->
    List.init depth (fun j -> letter marked (i * depth + j))) in
  let check i =
    valid (i * depth) (batch (Iarray.get letters i)) = (i + 1) * depth in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong list length" check
