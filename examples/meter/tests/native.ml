open Dial

let numbers = [min_int; min_int + 1; -1; 0; 1; 2; 3; max_int - 1; max_int]
let readings = Iarray.of_list (None :: List.map Option.some numbers)

let increase = function
  | None -> 0
  | Some n -> if n = max_int then n else succ n

let lookup table fallback key =
  let get i = if i < 0 then None else List.nth_opt table i in
  Option.value (Option.bind key get) ~default:fallback

let scalars () =
  Iarray.iter (fun value ->
    let answer = increase value in
    assert (tick value = answer);
    assert (exact value answer);
    assert (not (exact value (lnot answer)))) readings;
  List.iter (fun rows ->
    let table = Iarray.of_list rows in
    Iarray.iter (fun key ->
      assert (read table 42 key = lookup rows 42 key)) readings)
    [[]; [min_int]; [11; 22; 33]; numbers]

let sizes = [0; 1; 2; 15; 16; 17; 255; 256; 257; 4097]
let settings = [1, 1; 2, 1; 4, 16; 8, 16; 8, 256; max_int, max_int]

let batches pool n =
  let input = Iarray.init n (fun i -> Iarray.get readings (i mod Iarray.length readings)) in
  let rows = [10; min_int; 30] in
  let table = Iarray.of_list rows in
  let counts = Iarray.map increase input in
  let selected = Iarray.map (lookup rows (-1)) input in
  let complete = Iarray.init n (fun i -> Some (i - 5)) in
  let strict_counts = Iarray.map increase complete in
  List.iter (fun (jobs, grain) ->
    assert (batch pool ~jobs ~grain input = counts);
    assert (strict pool ~jobs ~grain complete = strict_counts);
    assert (sample pool ~jobs ~grain table (-1) input = selected)) settings

let failures pool a b expected =
  let input = Iarray.init 32_769 (fun i ->
    if i = 255 then a else if i = 16_384 then b else Some i) in
  match strict pool ~jobs:8 ~grain:256 input with
  | _ -> failwith "expected an invalid reading"
  | exception Invalid_argument message -> assert (message = expected)

let () =
  scalars ();
  Aurox.Parallel.with_pool (fun pool ->
    failures pool None (Some max_int) "missing";
    failures pool (Some max_int) None "full";
    List.iter (batches pool) sizes);
  print_endline "10 readings, 40 lookups, 60 settings and both failure orders passed"
