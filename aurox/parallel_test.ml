open Aurox.Parallel

exception Invalid_record of int

let decode i =
  if i = 5 || i = 11 then raise (Invalid_record i);
  i

let expect_invalid f =
  match f () with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "expected invalid argument"

let batch ?pool ~jobs ~grain n =
  let build f = init ?pool ~jobs ~grain n f in
  let expected = Iarray.init n (fun i -> i * i) in
  if build (fun i -> i * i) <> expected then failwith "wrong value or order";
  (match build decode with
   | exception Invalid_record 5 when n > 5 -> ()
   | a when n <= 5 && a = Iarray.init n Fun.id -> ()
   | _ -> failwith "wrong first error");
  if build Fun.id <> Iarray.init n Fun.id then failwith "failed reuse"

(* Check the generic result type, including values with the same
   representation as an exception or a suspended computation. *)
let representations ?pool () =
  let n = 1025 in
  let build f = init ?pool ~jobs:8 ~grain:32 n f in
  let check f =
    if build f <> Iarray.init n f then failwith "result representation" in
  check (fun i -> float_of_int i *. 0.25);
  let bits i = if i land 1 = 0 then Int64.min_int else Int64.add 0x7ff8000000000000L (Int64.of_int i) in
  let floats = build (fun i -> Int64.float_of_bits (bits i)) in
  Iarray.iteri (fun i x ->
    if Int64.bits_of_float x <> bits i then failwith "changed float bits") floats;
  check (fun i -> if i mod 3 = 0 then None else Some i);
  check (fun i -> Invalid_record i);
  let pending = lazy (raise (Invalid_record 7)) in
  let held = build (fun _ -> pending) in
  if not (Iarray.for_all (fun v -> v == pending) held) || Lazy.is_val pending then
    failwith "changed a lazy result";
  let calls = Array.init n (fun _ -> Atomic.make 0) in
  let first = Invalid_record 31 in
  let fail i =
    Atomic.incr calls.(i);
    if i = 31 then raise first;
    if i >= 32 then raise (Invalid_record i);
    i in
  (match build fail with
   | exception ex when ex == first -> ()
   | _ -> failwith "replaced exception");
  (* When parallel, every callback runs before observation, including
     those after the first error. The inline path stops at index 31. *)
  Array.iteri (fun i visits ->
    let expected = if capacity = 1 && i > 31 then 0 else 1 in
    if Atomic.get visits <> expected then failwith "callback count") calls;
  (* A batch with no success never needs a value array. A single
     failure at the end must still suppress the entire copy. *)
  List.iter (fun at ->
    let expected = Invalid_record at in
    match build (fun i ->
      if i = at then raise expected;
      if i > at then raise (Invalid_record i);
      float_of_int i) with
    | exception ex when ex == expected -> ()
    | _ -> failwith "wrong exception at boundary") [0; n-1];
  check (fun i -> i, i + 1)

let () =
  let tests = ref 0 in
  representations ();
  with_pool (fun pool ->
    representations ~pool ();
    List.iter (fun jobs ->
      List.iter (fun grain ->
        List.iter (fun n ->
          batch ~jobs ~grain n;
          batch ~pool ~jobs ~grain n;
          tests := !tests + 2)
          [0;1;5;6;12;257;4097])
        [1;4;256;max_int])
      [1;2;8]);
  List.iter (fun (jobs,grain,n) ->
    expect_invalid (fun () -> init ~jobs ~grain n Fun.id))
    [0,1,0;1,0,0;2,1,-1;2,1,Sys.max_array_length + 1];
  let grain = max_int in
  let n = Sys.max_array_length in
  let #(lo,hi) = range ~grain n 0 in
  if chunks ~grain n <> 1 || lo <> 0 || hi <> n then failwith "large grain";
  Printf.printf "%d parallel array batches passed\n" !tests
