open Decoder

let show = function
  | Bit b -> if b then "1" else "0"
  | Missing -> "-"
  | Unknown -> "?"

let () =
  let jobs, grain =
    match Sys.argv with
    | [|_; j; g|] -> int_of_string j, int_of_string g
    | _ -> 8, 2 in
  let input = [: High; Gap; Low; Reserved :] in
  let output = decode_batch ~jobs ~grain input in
  Aurox.Parallel.with_pool (fun pool ->
    assert (Iarray.for_all Fun.id (audit pool ~jobs ~grain input)));
  print_endline (String.concat " " (List.map show (Iarray.to_list output)))
