open Quota

let limits = [min_int; min_int + 1; -2; -1; 0; 1; 2; max_int - 1; max_int]

let expected q =
  let used =
    if q.paused || q.used >= q.limit then q.used else q.used + 1 in
  { q with used }

let check q =
  let result = reserve q in
  assert (result = expected q);
  assert (correct q result);
  assert (q.paused || q.used <> result.used || q.used >= q.limit);
  assert (not (correct q { result with paused = not q.paused }))

let rows = [0; 1; 2; 9; 17; 256; 257; 4097]
let settings = [1, 1; 2, 1; 4, 2; 8, 4; 8, 256; max_int, max_int]

let check_array pool n =
  let source = Iarray.of_list limits in
  let input = Iarray.init n (fun i -> Iarray.get source (i mod Iarray.length source)) in
  let want =
    Iarray.map (fun limit -> expected { used = 0; limit; paused = false }) input in
  List.iter (fun (jobs, grain) ->
    assert (batch pool ~jobs ~grain input = want);
    assert (audit pool ~jobs ~grain input = Iarray.init n (fun _ -> true))) settings

let () =
  List.iter (fun limit ->
    assert (empty limit = { used = 0; limit; paused = false });
    assert (first limit = expected (empty limit) && valid limit);
    List.iter (fun used ->
      List.iter (fun paused -> check { used; limit; paused }) [true; false])
      limits) limits;
  Aurox.Parallel.with_pool (fun pool -> List.iter (check_array pool) rows);
  print_endline "162 quotas, 9 openings and 48 batch settings passed"
