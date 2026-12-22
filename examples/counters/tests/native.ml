let test pool values =
  let n = Iarray.length values in
  let required = Iarray.map (fun x -> Some x) values in
  if not (Counters.present required) || Counters.extract required <> values then
    failwith "optional reading";
  if n > 0 then begin
    List.iter (fun bad ->
      let hole = Iarray.mapi (fun i x -> if i = bad then None else x) required in
      if Counters.present hole then failwith "missed a hole";
      let overflow = Iarray.mapi (fun i x -> if i = bad then max_int else x) values in
      if Counters.usable overflow then failwith "missed an overflow")
      [0; n / 2; n - 1]
  end;
  if not (Counters.usable values) then failwith "valid";
  let expected = Iarray.map (fun x -> Int64.(to_int (succ (of_int x)))) values in
  if Counters.increment values <> expected then failwith "direct";
  let batches = ref 0 in
  List.iter (fun jobs ->
    List.iter (fun grain ->
      let result = Counters.batch pool ~jobs ~grain values in
      if result <> expected then failwith "parallel";
      incr batches) [1; 3; 256; max_int]) [1; 2; 4; 8];
  !batches

let () =
  let sizes = [0; 1; 2; 3; 5; 15; 255; 256; 257; 1025; 4097] in
  let choices = [: min_int; -1; 0; 1; max_int - 1 :] in
  let batches = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun n ->
      for offset = 0 to Iarray.length choices - 1 do
        let values = Iarray.init n (fun i -> Iarray.get choices ((i + offset) mod 5)) in
        batches := !batches + test pool values
      done) sizes);
  Printf.printf "%d guarded batches passed\n" !batches
