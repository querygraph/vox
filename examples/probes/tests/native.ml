let checked = ref 0

let check readings flags i =
  let expected =
    if i < 0 || i >= Array.length readings || i >= Array.length flags then None
    else if flags.(i) then Some (Int.max readings.(i) 0)
    else None in
  let levels = Iarray.of_array readings and bits = Iarray.of_array flags in
  if Probe.sample levels bits i <> expected || not (Probe.correct levels bits i expected)
  then failwith "availability";
  incr checked

let () =
  let values = [| min_int; -1; 0; 1; max_int |] in
  for n = 0 to Array.length values do
    let levels = Array.sub values 0 n in
    for m = 0 to 8 do
      for mask = 0 to (1 lsl m) - 1 do
        let flags = Array.init m (fun i -> mask land (1 lsl i) <> 0) in
        for i = -1 to 9 do check levels flags i done;
        check levels flags min_int;
        check levels flags max_int
      done
    done
  done;
  Printf.printf "%d checked probes\n" !checked
