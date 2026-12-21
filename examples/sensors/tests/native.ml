open Gauge

let levels = [| min_int; -42; -2; -1; 0; 1; 2; 42; max_int |]

let row i =
  let width = Array.length levels in
  { station = levels.((i / width) mod width); level = levels.(i mod width) }

let check pool jobs grain n =
  let input = Iarray.init n row in
  let actual = Survey.batch pool ~jobs ~grain input in
  let correct = Survey.audit pool ~jobs ~grain input in
  assert (Iarray.length actual = n && Iarray.length correct = n);
  Iarray.iteri (fun i value ->
    let x = row i in
    assert (Iarray.get input i = x && Iarray.get correct i);
    assert (value.station = x.station && value.level = max 0 x.level)) actual

let () =
  let rows = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun jobs ->
      List.iter (fun grain ->
        List.iter (fun n ->
          check pool jobs grain n;
          rows := !rows + n) [0; 1; 80; 81; 82; 4097])
        [1; 2; 81; 256; max_int])
      [1; 2; 4; 8; max_int]);
  Printf.printf "%d readings passed\n" !rows
