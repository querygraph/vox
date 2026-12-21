let values = [: min_int; -1; 0; 1; 127; 128; 254; 255; 256; max_int :]

let negative x =
  let v = Int64.sub 255L (Int64.of_int x) in
  Int64.to_int (Int64.max 0L (Int64.min 255L v))

let () =
  let checks = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun size ->
      let pixels = Iarray.init size (fun i ->
        if i < Iarray.length values then Iarray.get values i
        else ((i * 313) land 511) - 128) in
      let expected = Iarray.map negative pixels in
      let original = Negative.original pixels in
      let direct = Negative.direct pixels in
      if expected <> original || direct <> original then failwith "direct";
      Iarray.iteri (fun i x ->
        if not (Negative.inverted pixels i x) then failwith "pixel") direct;
      List.iter (fun jobs ->
        List.iter (fun grain ->
          if Negative.batch pool ~jobs ~grain pixels <> original then failwith "batch";
          incr checks) [1; 3; 256; max_int]) [1; 2; 4; 8])
      [0; 1; 2; 3; 7; 10; 127; 255; 256; 257; 1025; 16_384]);
  Printf.printf "%d replacements passed\n" !checks
