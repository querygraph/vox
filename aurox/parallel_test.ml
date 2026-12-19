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

let () =
  let tests = ref 0 in
  with_pool (fun pool ->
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
