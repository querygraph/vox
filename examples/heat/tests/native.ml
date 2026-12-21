let settings = [min_int; -1; 0; 1; 2; 7; 256; max_int]

let check expected run =
  match run () with
  | result when expected = Ok result -> ()
  | exception Invalid_argument message when expected = Error message -> ()
  | _ -> failwith "unexpected mask or scheduler failure"

let () =
  let trials = ref 0 in
  let bad_jobs = Error "invalid parallelism" in
  let bad_grain = Error "invalid parallel range" in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun n ->
      let values = Iarray.init n (fun i ->
        match i land 7 with
        | 0 -> min_int
        | 1 -> max_int
        | _ -> i mod 51) in
      let limit = 25 in
      let expected = Iarray.init n (fun i -> limit < Iarray.get values i) in
      let correct = Ok expected in
      check correct (fun () -> Heat.direct limit values);
      check correct (fun () -> Heat.fixed pool limit values);
      List.iter (fun grain ->
        check (if grain < 1 then bad_grain else correct) (fun () -> Heat.tiles ~grain limit values);
        List.iter (fun jobs ->
          let scan = if grain < 1 then bad_grain else if jobs < 1 then bad_jobs else correct in
          let items = if jobs < 1 then bad_jobs else if grain < 1 then bad_grain else correct in
          check scan (fun () -> Heat.scan pool ~jobs ~grain limit values);
          check items (fun () -> Heat.items ~jobs ~grain limit values);
          incr trials) settings) settings)
      [0; 1; 2; 3; 7; 8; 15; 255; 256; 257; 511; 513; 1025; 4095]);
  Printf.printf "%d schedules passed\n" !trials
