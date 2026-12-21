let sample = [: None; Some min_int; Some (-1); Some 0; Some 1; Some max_int :]
let defaults = [min_int; -11; 0; 17; max_int]
let lengths = [0; 1; 2; 5; 6; 7; 15; 31; 32; 257; 641; 1025]
let reference z = function None -> z | Some value -> value

let scalar z x =
  let want = reference z x in
  if Config.read z x <> want || Config.choose z x <> want then failwith "scalar";
  if Config.present x && Config.extract x <> want then failwith "present"

let schedules = [1,1; 8,1; 3,5; 8,256; 8,max_int]

let check pool z n =
  let xs = Iarray.init n (fun i -> Iarray.get sample (i mod Iarray.length sample)) in
  let want = Iarray.map (reference z) xs in
  List.iter (fun (jobs,grain) ->
    let left = Config.fill pool ~jobs ~grain z xs in
    let right = Config.select pool ~jobs ~grain z xs in
    if left <> want || right <> want then failwith "different cells")
    schedules

let () =
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun z ->
      Iarray.iter (scalar z) sample;
      List.iter (check pool z) lengths) defaults);
  Printf.printf "%d scalar cases, %d pairs of batches passed\n"
    (List.length defaults * Iarray.length sample)
    (List.length defaults * List.length lengths * List.length schedules)
