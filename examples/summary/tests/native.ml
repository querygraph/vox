(* Compare every function with a list version, at the limits of the machine too. *)
open Summary

let values = [ min_int; -1; 0; 1; max_int ]

let rec inputs n =
  if n = 0 then [ [] ] else [] :: List.concat_map (fun x -> List.map (List.cons x) (inputs (n - 1))) values

let () =
  let inputs = List.sort_uniq compare (inputs 4) in
  let least = List.fold_left min 0 and greatest = List.fold_left max 0 in
  let check xs =
    let readings = Iarray.of_list xs in
    assert (extent readings = { low = least xs; high = greatest xs });
    assert (latest readings = List.find_opt (fun n -> n >= 0) (List.rev xs));
    List.iter (fun limit -> assert (alarm limit readings = List.exists (fun n -> n > limit) xs)) values in
  List.iter check inputs;
  let ranges = List.concat_map (fun low -> List.map (fun high -> { low; high }) values) values in
  let compare_ranges a b = assert (moved a b = not (a.low = b.low && a.high = b.high)) in
  List.iter (fun a -> List.iter (compare_ranges a) ranges) ranges;
  Printf.printf "%d arrays and %d pairs of ranges passed\n" (List.length inputs) (List.length ranges * List.length ranges)
