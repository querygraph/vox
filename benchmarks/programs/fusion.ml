(* Normalize missing readings, then assign each a numeric mark. The reference
   checks the value at every position independently of either map. *)
let size = 1024
let depth = 256

let sample i = if i mod 5 = 0 then None else Some i
let read = function None -> -1 | Some i -> i
let mark x = if x < 0 then 0 else x + 1

let rec check_position i = function
  | [] -> i
  | y :: rest ->
      if y <> (if i mod 5 = 0 then 0 else i + 1) then failwith "wrong reading";
      check_position (i + 1) rest

let () =
  let program = match Sys.argv.(3) with
    | "once" -> Pipeline.once
    | "twice" -> Pipeline.twice
    | _ -> invalid_arg "expected once or twice" in
  let inputs = Iarray.init size (fun i ->
    List.init depth (fun j -> sample (i * depth + j))) in
  let check i =
    let values = program read mark (Iarray.get inputs i) in
    check_position (i * depth) values = (i + 1) * depth in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong output length" check
