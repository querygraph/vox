(* Compare both implementations with a list model. The lengths straddle
   grain and job boundaries and include a final partial chunk. *)
let check xs =
  let input = Iarray.of_list xs in
  let expected =
    if List.exists Option.is_none xs then None else Some (List.filter_map Fun.id xs) in
  let run f = Option.map Iarray.to_list (f input) in
  if run Telemetry.direct <> expected then failwith "direct";
  if run Telemetry.collect <> expected then failwith "parallel"

let reading i =
  match i mod 6 with
  | 0 -> min_int
  | 1 -> max_int
  | 2 -> -i
  | _ -> i

let () =
  let tests = ref 0 in
  let visit xs = check xs; incr tests in
  visit [];
  List.iter (fun n ->
    let full = List.init n (fun i -> Some (reading i)) in
    visit full;
    List.iter (fun j ->
      visit (List.mapi (fun i x -> if i = j then None else x) full))
      (List.sort_uniq Int.compare [0; n / 2; n - 1]);
    visit (List.mapi (fun i x -> if i mod 97 = 0 then None else x) full))
    [1; 2; 3; 255; 256; 257; 511; 512; 513; 2047; 2048; 2049; 8193; 65537];
  Printf.printf "%d batches checked twice\n" !tests
