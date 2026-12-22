(* Scan from the end and overwrite each hit. This deliberately uses
   a different algorithm from the standard first-match search. *)
let earliest test xs =
  let found = ref None in
  for i = Iarray.length xs - 1 downto 0 do
    if test (Iarray.get xs i) then found := Some i
  done;
  !found

let count = ref 0
let check actual expected =
  if actual <> expected then failwith "unexpected first position";
  incr count

let limits = [min_int; -1; 0; 1; max_int]

let run xs =
  List.iter (fun budget ->
    check (Timings.slow budget xs) (earliest (fun ms -> budget < ms) xs)) limits;
  check (Timings.clock_error xs) (earliest (fun ms -> ms < 0) xs);
  let times = Iarray.map (fun x -> if x = -1 then None else Some x) xs in
  check (Timings.missing times) (earliest ((=) None) times)

let rec visit n prefix =
  run (Iarray.of_list prefix);
  if n > 0 then List.iter (fun x -> visit (n - 1) (x :: prefix)) limits

let () =
  visit 5 [];
  List.iter (fun n ->
    List.iter (fun first ->
      run (Iarray.init n (fun i -> if i = first then max_int else 0)))
      [0; 1; n / 2; n - 1; n])
    [31; 4096; 65_537];
  Printf.printf "%d searches passed\n" !count
