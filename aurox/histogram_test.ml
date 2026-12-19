open Aurox.Histogram

exception Failed_range of int

let reference s =
  let freq = Array.make 256 0 in
  String.iter (fun c ->
    let key = Char.code c in
    freq.(key) <- freq.(key) + 1) s;
  Iarray.of_array freq

(* This is a well-typed scheduler with no proof. Memory safety in the
   callback cannot rely on clients obeying a law the ML type omits. *)
let try_range input lo hi =
  let module Schedule = struct
    let map_ranges ~jobs:_ ~grain:_ _ f = [: f lo hi :]
  end in
  let module Count = Make (Schedule) in
  Count.count ~jobs:1 ~grain:1 input

let () =
  let cases = ref 0 in
  let check s =
    let expected = reference s in
    List.iter (fun jobs ->
      List.iter (fun grain ->
        let check name count =
          let result = count ~jobs ~grain s in
          if result <> expected then
            failwith (Printf.sprintf "%s: length %d, jobs %d, grain %d"
              name (String.length s) jobs grain);
          incr cases in
        check "fresh" Fresh.count;
        check "pooled" Pooled.count)
        [1;7;255;256;1024;max_int])
      [1;2;8] in
  let pattern n = String.init n (fun i -> Char.chr ((i * 17) mod 256)) in
  Aurox.Parallel.with_pool (fun pool ->
    let run jobs grain input =
      let result = count_with_pool ~pool ~jobs ~grain input in
      if result <> reference input then failwith "reused pool";
      incr cases;
      result in
    let first = run 2 1024 (pattern 65_539) in
    let fail lo _ = if lo = 4 || lo = 12 then raise (Failed_range lo) in
    (match Aurox.Scheduler.map ~pool ~jobs:8 ~grain:2 256 fail with
     | exception Failed_range 4 -> ()
     | _ -> failwith "expected the first failing range");
    ignore (run 1 max_int "");
    ignore (run 8 4096 (String.make 65_537 'x'));
    ignore (run 2 1 "abcd");
    if first <> reference (pattern 65_539) then failwith "changed earlier result");
  for n = 0 to 9 do check (pattern n) done;
  List.iter check ["a";"\000\255\000";String.init 256 Char.chr;
                   String.make 1025 'a';pattern 4097];
  List.iter (fun count ->
    List.iter (fun (jobs,grain) ->
      match count ~jobs ~grain "abc" with
      | exception Invalid_argument _ -> ()
      | _ -> failwith "accepted invalid jobs or grain")
      [0,1;1,0;-1,2;2,-1]) [Fresh.count; Pooled.count];
  List.iter (fun (lo,hi) ->
    match try_range "abc" lo hi with
    | exception Invalid_argument msg when msg = "Aurox.Histogram: invalid range" -> ()
    | _ -> failwith "accepted a malformed range")
    [-1,1;min_int,0;0,min_int;3,2;1,4;0,max_int];
  let input = pattern 17 in
  for lo = 0 to String.length input do
    for hi = lo to String.length input do
      if try_range input lo hi <> reference (String.sub input lo (hi - lo)) then
        failwith (Printf.sprintf "incorrect subrange [%d,%d)" lo hi);
      incr cases
    done
  done;
  Printf.printf "%d histogram comparisons passed\n" !cases
