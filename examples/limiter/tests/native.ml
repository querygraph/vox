(* An independent oracle chooses the closer endpoint when the
   input is outside. An Int64 difference covers both machine limits. *)
let distance x y = Int64.abs (Int64.sub (Int64.of_int x) (Int64.of_int y))

let expected lo hi xs =
  let inside x = lo <= x && x <= hi in
  let keep x =
    if inside x then x
    else if distance lo x <= distance hi x then lo else hi in
  Iarray.map keep xs, Iarray.map (fun x -> if inside x then None else Some x) xs

let readings n =
  let inputs = [: min_int; max_int; -9; -8; -7; 0; 1; 7; 8; 9 :] in
  Iarray.init n (fun i -> Iarray.get inputs (i mod Iarray.length inputs))

let () =
  let count = ref 0 and batches = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun size ->
      let xs = readings size in
      List.iter (fun (lo, hi) ->
        if not (Limiter.ordered lo hi xs) then failwith "limits";
        let values, changes = expected lo hi xs in
        if Limiter.direct lo hi xs <> values || Limiter.clipped lo hi xs <> changes then
          failwith "direct";
        if Limiter.audit lo hi xs <> changes then failwith "audit";
        incr count;
        List.iter (fun jobs ->
          List.iter (fun grain ->
            let result = Limiter.limit pool ~jobs ~grain lo hi xs in
            if Iarray.length result <> size || result <> values then failwith "limit";
            Iarray.iteri (fun i x ->
              if not (Limiter.within lo hi xs i x) then failwith "outside") result;
            incr batches) [1;3;256;max_int]) [1;2;4;8])
        [min_int,max_int; -8,8; 0,0; min_int,min_int; max_int,max_int; -12,-1; 2,4];
      if Limiter.ordered max_int min_int xs || readings size <> xs then failwith "caller")
      [0;1;2;3;8;10;11;255;256;257;513;4097]);
  Printf.printf "%d reference pairs and %d pooled batches passed\n" !count !batches
