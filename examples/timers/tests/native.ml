open Timers

let rec visit n rows =
  assert (close rows = List.map (fun _ -> Finished) rows);
  assert (closed rows);
  if n = 0 then 1
  else List.fold_left (fun k x -> k + visit (n - 1) (x :: rows)) 1
         [Waiting; Running; Finished]

let () =
  let small = visit 8 [] in
  let times = [min_int; -1; 0; 1; 2; max_int] in
  List.iter (fun n ->
    assert (left n = (if n > 0 then n - 1 else 0));
    if running n then assert (tick n = n - 1)) times;
  let samples = Array.of_list times in
  let total = ref 0 in
  List.iter (fun n ->
    let input = Iarray.init n (fun i -> samples.(i mod Array.length samples)) in
    let result = timers input in
    assert (Iarray.length result = n);
    assert (Iarray.for_all Fun.id (valid input));
    Iarray.iteri (fun i t ->
      let original = Iarray.get input i in
      let expected = if original <= 0 then 0 else original - 1 in
      assert (t = expected);
      assert (terminal (t = 0));
      assert (update (t = 0) Waiting = (if t = 0 then Finished else Running));
      incr total) result) [0; 1; 255; 256; 257; 65536];
  Printf.printf "%d transition lists and %d timer positions passed\n" small !total
