let expected blank =
  let previous = ref true in
  Iarray.map (fun space ->
    let start = !previous && not space in
    previous := space;
    start) blank

let () =
  let cases = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    let check blank =
      let next = expected blank in
      let result = Words.mark pool blank in
      if next <> result || next <> Words.direct blank || next <> Words.per_item pool blank then
        failwith "different word boundary";
      Iarray.iteri (fun i flag ->
        if not (Words.begins blank i flag) then failwith "contract") result;
      incr cases in
    for length = 0 to 10 do
      for mask = 0 to (1 lsl length) - 1 do
        check (Iarray.init length (fun i -> mask land (1 lsl i) <> 0))
      done
    done;
    List.iter (fun length ->
      List.iter (fun f -> check (Iarray.init length f))
        [(fun _ -> false); (fun _ -> true); (fun i -> i mod 2 = 1);
         (fun i -> i mod 256 = 255); (fun i -> i mod 256 = 0);
         (fun i -> i mod 263 = 255 || i mod 97 = 0)])
      [255; 256; 257; 511; 512; 513; 1025; 4095; 8_192; 16_385; 131_073; 262_145]);
  Printf.printf "%d boundaries passed\n" !cases
