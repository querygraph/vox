let () =
  let count = ref 0 in
  let check frame last =
    let expected =
      if frame < 0 || frame > last then None
      else if frame = last then Some 0
      else Some (Int64.to_int (Int64.succ (Int64.of_int frame))) in
    if Player.next frame last <> expected || not (Player.wraps frame last) then
      failwith "wrong next frame";
    incr count in
  let edges = [min_int; -1; 0; 1; 2; max_int - 1; max_int] in
  List.iter (fun last -> List.iter (fun i -> check i last) edges) edges;
  for last = -1 to 255 do
    for i = -1 to 256 do check i last done
  done;
  Printf.printf "%d frame checks passed\n" !count
