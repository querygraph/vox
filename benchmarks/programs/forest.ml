(* Every position holds a different finite tree. Compare the observed
   mirror directly with the input, descending in opposite directions.
   The handwritten proof of involution is a separate guarantee. *)
open Shapes
module P = Aurox.Parallel

let depth = 8
let size = 1024

let rec build path = function
  | 0 -> Leaf path
  | depth ->
      Branch (build (2 * path) (depth - 1), build (2 * path + 1) (depth - 1))

let rec observed before after =
  match before, after with
  | Leaf x, Leaf y -> Int.equal x y
  | Branch (l,r), Branch (r',l') -> observed l l' && observed r r'
  | _ -> false

let run trees jobs measurements =
  let check i =
    let tree = Iarray.get trees i in
    observed tree (mirror tree) in
  let batch ?pool () =
    let results =
      if jobs = 0 then Iarray.init size check
      else P.init ?pool ~jobs ~grain:8 size check in
    if not (Iarray.for_all Fun.id results) then failwith "wrong mirrored tree" in
  let with_runner action =
    if jobs < 2 then action (fun () -> batch ())
    else P.with_pool (fun pool -> action (batch ~pool)) in
  if measurements = 0 then
    Meter.allocations (fun _ -> with_runner (fun f -> f ()))
  else
    with_runner (fun f ->
      f ();
      Gc.full_major ();
      Timing.span (fun () -> for _ = 1 to measurements do f () done))

let () =
  let jobs = int_of_string Sys.argv.(1) in
  let measurements = int_of_string Sys.argv.(2) in
  if jobs < 0 || jobs > P.capacity || measurements < 0 then invalid_arg "workload";
  let trees = Iarray.init size (fun i -> build (size + i) depth) in
  run trees jobs measurements;
  Printf.printf "%d\n%d\n" size depth
