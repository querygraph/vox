(* Run a sequence on one pool. Check every answer against a different
   implementation, including the first valid frame after a rejection. *)
let () =
  let calls = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    let check input =
      let expected =
        if Iarray.exists (fun p -> p < 0 || p > 255) input then None
        else Some (Iarray.map (fun p -> p lxor 255) input) in
      List.iter (fun apply ->
        if apply input <> expected then failwith "incorrect negative";
        incr calls) [Photos.direct; Photos.fresh; Photos.reuse pool] in
    check [: :];
    List.iter (fun n ->
      let first = Iarray.init n (fun i -> i land 255) in
      check first;
      List.iter (fun wrong ->
        check (Iarray.mapi (fun i p -> if i = n / 2 then wrong else p) first))
        [min_int; -1; 256; max_int];
      check (Iarray.map (fun p -> p lxor 255) first))
      [1; 2; 255; 256; 257; 512; 1024; 2047; 2048; 2049; 8193; 65537]);
  Printf.printf "%d frame calls checked\n" !calls
