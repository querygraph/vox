(* Use a width supplied at run time and a short last row.
   The oracle counts columns and never divides. *)
let size = 262_144
let width = Sys.opaque_identity 641

let prepare task direct =
  let colors = Iarray.init size (fun i -> 32767 - i) in
  let item i = if task = 0 then i else Iarray.get colors i in
  let row = ref 0 and column = ref 0 in
  let expected = Iarray.init size (fun _ ->
    let v = item !row in
    incr column;
    if !column = width then (column := 0; incr row);
    v) in
  let batch compute () =
    let actual = compute () in
    if Iarray.length actual <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get actual i <> Iarray.get expected i then failwith "wrong pixel"
    done in
  fun use ->
    match task, direct with
    | 0, true -> use (batch (fun () -> Iarray.init size (fun i -> i / width)))
    | 1, true -> use (batch (fun () -> Iarray.init size (fun i -> Iarray.get colors (i / width))))
    | 0, false -> use (batch (fun () -> Rows.number_rows width colors))
    | 1, false -> Aurox.Parallel.with_pool (fun pool ->
        use (batch (fun () -> Rows.paint pool ~jobs:8 ~grain:256 width colors)))
    | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
