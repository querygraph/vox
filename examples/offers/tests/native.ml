(* Build the set of eligible offers from the right. Keep the winning
   price and position together and compare both public functions. *)
let checks = ref 0

let check expected actual =
  incr checks;
  if actual <> expected then failwith "wrong first offer"

let run prices =
  let n = Iarray.length prices in
  List.iter (fun budget ->
    let offers = ref [] in
    for i = n - 1 downto 0 do
      let p = Iarray.get prices i in
      if p >= 0 && p <= budget then offers := (i, p) :: !offers
    done;
    let first = match !offers with [] -> None | pair :: _ -> Some pair in
    check (Option.map fst first) (Quotes.position budget prices);
    check (Option.map snd first) (Quotes.price budget prices))
    [0; 1; max_int];
  let samples = Iarray.map (fun p -> if p < 0 then None else Some p) prices in
  let expected =
    if List.exists (fun p -> p < 0) (Iarray.to_list prices) then Some None else None in
  check expected (Quotes.withdrawn samples)

let rec generate depth prefix =
  run (Iarray.of_list prefix);
  if depth > 0 then
    List.iter (fun p -> generate (depth - 1) (p :: prefix))
      [min_int; -1; 0; 1; max_int]

let () =
  generate 5 [];
  List.iter (fun n ->
    List.iter (fun first ->
      run (Iarray.init n (fun i -> if i = first then 0 else -1)))
      [0; 1; n / 2; n - 1; n])
    [2; 4096; 65_537];
  Printf.printf "%d answers checked\n" !checks
