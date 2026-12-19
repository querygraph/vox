exception Bad of string

let rows = [: "A"; "B"; "B"; "C"; "D"; "E"; "F"; "G"; "H" :]
let read id = if id = "A" then None else Some id

let broken = function
  | ("C" | "D") as id -> raise (Bad id)
  | id -> read id

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let search limit f =
      Aurox.Ordered.filter_map ~pool ~jobs:3 ~grain:4 ~limit f rows in
    List.iter (fun k ->
      match search k broken with
      | exception Bad id -> Printf.printf "limit %d failed on %s\n" k id
      | _ -> failwith "expected a failure") [2; 0];
    print_endline (String.concat ", " (search 2 read)))
