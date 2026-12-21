let () =
  let trials = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun n ->
      let xs = Iarray.init n (fun i ->
        match i land 7 with
        | 0 -> min_int
        | 7 -> max_int
        | _ -> (i / 2) mod 9) in
      let previous = ref max_int in
      let flags = Array.make n false in
      for i = 0 to n - 1 do
        let x = Iarray.get xs i in
        flags.(i) <- x > !previous;
        previous := x
      done;
      let rises = Iarray.of_array flags in
      let check result = if result <> rises then failwith "wrong comparison" in
      check (Edges.direct xs);
      check (Edges.serial xs);
      check (Edges.fresh xs);
      List.iter (fun grain ->
        List.iter (fun jobs ->
          match Edges.reuse pool ~jobs ~grain xs with
          | result when grain > 0 && jobs > 0 && result = rises -> incr trials
          | exception Invalid_argument msg when grain < 1 && msg = "invalid parallel range" -> incr trials
          | exception Invalid_argument msg when grain > 0 && jobs < 1
              && msg = "invalid parallelism" -> incr trials
          | _ -> failwith "unexpected reading or scheduler failure")
        [min_int; 0; 1; 2; 4; 8; 11; max_int])
      [min_int; 0; 1; 2; 3; 7; 8; 256; max_int])
    [0; 1; 2; 3; 5; 7; 8; 9; 15; 255; 256; 257; 511; 513; 1025; 4095]);
  Printf.printf "%d schedules passed\n" !trials
