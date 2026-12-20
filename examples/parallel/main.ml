let failure early late =
  let readings = Iarray.init 1_024 (fun i ->
    if i = 70 then early else if i = 513 then late else 42) in
  match Samples.accept readings with
  | _ -> failwith "expected an invalid reading"
  | exception Invalid_argument message -> message

let () =
  let readings = Iarray.of_list [41; max_int] in
  let values = Samples.adjust readings in
  Printf.printf "first %d, last at limit %b\n"
    (Iarray.get values 0) (Iarray.get values 1 = max_int);
  Printf.printf "%s\n" (failure (-1) max_int);
  Printf.printf "%s\n" (failure max_int (-1))
