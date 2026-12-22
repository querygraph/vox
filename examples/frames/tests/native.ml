let answers = ref 0

let check condition =
  if not condition then failwith "wrong batch decision";
  incr answers

let run sizes =
  let n = Iarray.length sizes in
  List.iter (fun cap ->
    let failures = ref 0 in
    for i = 0 to n - 1 do
      let x = Iarray.get sizes i in
      if x < 1 || cap < x then incr failures
    done;
    check (Frames.ready cap sizes = (!failures = 0));
    check (Frames.rejected cap sizes = (!failures <> 0)))
    [min_int; 0; 1; 64; max_int];
  let readings = Iarray.map (fun n -> if n < 0 then None else Some n) sizes in
  check (Frames.incomplete readings = List.exists (fun n -> n < 0) (Iarray.to_list sizes))

let rec generate n prefix =
  run (Iarray.of_list prefix);
  if n > 0 then List.iter (fun x -> generate (n - 1) (x :: prefix))
    [min_int; 0; 1; 64; max_int]

let () =
  generate 5 [];
  List.iter (fun n ->
    List.iter (fun at ->
      run (Iarray.init n (fun i -> if at = i then 0 else 64)))
      [0; 1; n / 2; n - 1; n])
    [12; 1024; 65_537];
  Printf.printf "%d decisions checked\n" !answers
