open Aurox

exception Failed of int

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
    [0,1,1;1,0,1;1,1,-1;1,1,min_int];
  Parallel.with_pool (fun pool ->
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
