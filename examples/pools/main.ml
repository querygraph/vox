let print xs =
  let show = function None -> "-" | Some n -> string_of_int n in
  print_endline (String.concat ", " (List.map show (Iarray.to_list xs)))

let () =
  let readings = [: Some 40; None; Some max_int; Some (-1) :] in
  Aurox.Parallel.with_pool (fun pool ->
    let first = Batches.repeat pool readings in
    let second = Batches.repeat pool first in
    assert (Iarray.for_all Fun.id (Batches.verify_batch pool first));
    print first;
    print second)
