open Aurox

exception Failed of int

(* Instrument the calls independently of the result. A failed range
   still visits its tail. A failure in the next range cannot replace
   the first one, even if the first range has no room left. *)
let check_errors ?pool jobs grain limit =
  let rows = Iarray.init 13 Fun.id in
  let calls = Array.init (Iarray.length rows) (fun _ -> Atomic.make 0) in
  let decide i =
    Atomic.incr calls.(i);
    if i = 2 || i = 3 || i = 8 then raise (Failed i);
    Some i in
  let run f = Ordered.filter_map ?pool ~jobs ~grain ~limit f rows in
  (match run decide with
   | exception Failed 2 -> ()
   | _ -> failwith "least failure after the limit");
  if not (Array.for_all (fun n -> Atomic.get n = 1) calls) then
    failwith "skipped or repeated a row after failure";
  let visible i = if i mod 3 = 0 then None else Some (i mod 4) in
  let expected = List.take limit (List.filter_map visible (Iarray.to_list rows)) in
  if run visible <> expected then failwith "recovery after failure"

let () =
  let total = ref 0 in
  let sample = [: None; Some 2; Some 3; None; Some 2 :] in
  let choose ?pool ~jobs ~grain ~limit input =
    Ordered.filter_map ?pool ~jobs ~grain ~limit Fun.id input in
  if choose ~jobs:3 ~grain:1 ~limit:1 sample <> [2] then failwith "first visible";
  if choose ~jobs:3 ~grain:1 ~limit:max_int sample <> [2;3;2] then failwith "multiplicity";
  List.iter (fun (jobs,grain,limit) ->
    match choose ~jobs ~grain ~limit sample with
    | exception Invalid_argument _ -> ()
    | _ -> failwith "invalid input accepted")
    [0,1,1;0,3,1;1,0,1;1,min_int,0;1,1,-1;1,1,min_int];
  Parallel.with_pool (fun pool ->
    List.iter (fun jobs ->
      List.iter (fun grain ->
        List.iter (fun limit ->
          check_errors ~pool jobs grain limit;
          check_errors jobs grain limit)
          [0;1;max_int])
        [1;2;4;7;max_int])
      [1;2;8];
    (* Even a limit of one leaves the original callback contract intact. *)
    let fail i = if i = 3 || i = 7 then raise (Failed i) else Some i in
    (match Ordered.filter_map ~pool ~jobs:8 ~grain:1 ~limit:1 fail (Iarray.init 8 Fun.id) with
     | exception Failed 3 -> ()
     | _ -> failwith "exception order");
    for n = 0 to 7 do
      for mask = 0 to (1 lsl n) - 1 do
        let row i = if mask land (1 lsl i) = 0 then None else Some i in
        let input = Iarray.init n row in
        let visible = List.filter_map Fun.id (Iarray.to_list input) in
        for limit = 0 to n + 1 do
          let expected = List.take limit visible in
          List.iter (fun jobs ->
            List.iter (fun grain ->
              let found = choose ~pool ~jobs ~grain ~limit input in
              if found <> expected then failwith "ordered prefix";
              incr total) [1;3;max_int]) [1;2;8]
        done
      done
    done);
  Printf.printf "%d ordered prefixes passed\n" !total
