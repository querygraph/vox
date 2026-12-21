(* Walk backwards with a counter. The oracle never computes length - n. *)
let last n xs =
  let remaining = ref n in
  let out = Array.make (Iarray.length xs) 0 in
  for i = Array.length out - 1 downto 0 do
    if !remaining > 0 then begin
      let value = Iarray.get xs i in
      if value > 0 then out.(i) <- value;
      decr remaining
    end
  done;
  Iarray.of_array out

let inputs size = Iarray.init size (fun i ->
  match i mod 5 with
  | 0 -> max_int
  | 1 -> min_int
  | 2 -> 0
  | 3 -> -i
  | _ -> i)

let () =
  let direct = ref 0 and pooled = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun size ->
      let xs = inputs size in
      if Window.clamp xs <> last size xs then failwith "clamp";
      List.iter (fun n ->
        if not (Window.keep_count n xs) then failwith "rejected count";
        let expected = last n xs in
        let check actual =
          if actual <> expected then failwith "wrong result";
          Iarray.iteri (fun i v ->
            if not (Window.kept n xs i v) then failwith "wrong predicate") actual in
        check (Window.recent n xs);
        check (Window.positions n xs);
        incr direct;
        List.iter (fun jobs ->
          List.iter (fun grain ->
            check (Window.together pool ~jobs ~grain n xs);
            incr pooled) [1;3;64;max_int]) [1;2;4;8])
        [0;1;size / 2;size;size + 1;max_int];
      if Window.keep_count min_int xs || Window.keep_count (-1) xs then
        failwith "accepted count";
      if xs <> inputs size then failwith "input changed")
      [0;1;2;3;5;8;31;64;65;259;513;2049]);
  Printf.printf "%d direct pairs and %d pooled windows passed\n" !direct !pooled
