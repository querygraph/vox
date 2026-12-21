(* Both functions return the heads of all nonempty suffixes.
   Compare every answer against the source, including order. *)
let size = 1024
let depth = 256

let rec same xs options =
  match xs, options with
  | [], [] -> true
  | x :: xs, Some v :: options -> x = v && same xs options
  | _ -> false

let () =
  let run = match Sys.argv.(3) with
    | "suffixes" -> Inbox.suffixes
    | "wrapped" -> Inbox.map Inbox.wrap
    | _ -> invalid_arg "expected suffixes or wrapped" in
  let queues = Iarray.init size (fun i -> List.init depth (fun j -> i * depth + j)) in
  let check i =
    let xs = Iarray.get queues i in
    same xs (run xs) in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong heads" check
