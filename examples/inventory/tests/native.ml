open Bins

let edges = [min_int; min_int + 1; -2; -1; 0; 1; 2; max_int - 1; max_int]
let all =
  List.concat_map (fun count ->
    List.concat_map (fun floor ->
      List.map (fun locked -> { count; floor; locked }) [false; true])
      edges) edges |> Iarray.of_list

let expected b =
  if b.locked || b.count <= b.floor then b else { b with count = b.count - 1 }

let check pool n =
  let input = Iarray.init n (fun i -> Iarray.get all (i mod Iarray.length all)) in
  let before = Iarray.to_list input in
  let want = Iarray.map expected input in
  List.iter (fun (jobs, grain) ->
    let actual = batch pool ~jobs ~grain input in
    assert (actual = want);
    assert (Iarray.to_list input = before);
    assert (audit pool ~jobs ~grain input = Iarray.init n (fun _ -> true)))
    [1, 1; 2, 1; 4, 2; 8, 4; 8, 256; max_int, max_int]

let () =
  Iarray.iter (fun b ->
    assert (pick b = expected b);
    assert (picked b (pick b))) all;
  for i = -1 to Iarray.length all do
    for j = -1 to Iarray.length all do
      assert (agrees all i j)
    done
  done;
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (check pool) [0; 1; 2; 162; 256; 257; 4097]);
  print_endline "162 bins, 26896 pairs of indices and 42 batch settings passed"
