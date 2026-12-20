(* A table with repeated keys. Inspect the two output columns
   directly or reconstruct the rows and compare those. *)
let size = 1024
let depth = 256

let rec same rows keys values =
  match rows, keys, values with
  | [], [], [] -> true
  | (k, v) :: rows, x :: keys, y :: values ->
      k = x && v = y && same rows keys values
  | _ -> false

let joined rows keys values =
  List.equal (fun (k, v) (x, y) -> k = x && v = y) rows (Columns.join keys values)

let () =
  let compare = match Sys.argv.(3) with
    | "split" -> same
    | "join" -> joined
    | _ -> invalid_arg "expected split or join" in
  let inputs = Iarray.init size (fun i ->
    List.init depth (fun j -> let k = i * depth + j in k mod 17, k)) in
  let check i =
    let rows = Iarray.get inputs i in
    let keys, values = Columns.split rows in
    compare rows keys values in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong columns" check
