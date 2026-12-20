(* The reference examines all rows and then takes a prefix. *)
module S = Aurox.Snapshot
module P = Aurox.Parallel

let require why ok = if not ok then failwith why

let requests n =
  Iarray.init n (fun i ->
    let k = match i mod 7 with 0 -> 0 | 1 -> max_int | _ -> i mod 9 in
    let accept row =
      if row mod (i mod 11 + 1) = i mod 5 then Some (i, row) else None in
    k, accept)

let expected view queries =
  Iarray.map (fun (k, decide) -> List.take k (List.filter_map decide (S.read view))) queries

let () =
  let original = List.init 513 (fun i -> i mod 17) in
  let store = S.create original in
  let before = S.acquire store in
  require "failed publication" (S.publish store ~seen:before [-1; 17; 17]);
  let after = S.acquire store in
  let trials = ref 0 in
  let check ?pool jobs grain view queries =
    let actual = Aurox.First.batch ?pool ~jobs ~grain view queries in
    require "changed revision, order or prefix" (actual = expected view queries);
    incr trials in
  P.with_pool (fun pool ->
    List.iter (fun jobs ->
      List.iter (fun (n, grain) ->
        let queries = requests n in
        List.iter (fun view ->
          check jobs grain view queries;
          check ~pool jobs grain view queries)
          [before;after]) [0,1; 1,1; 19,3; 65,1; 131,17; 2,max_int];
      let invalid = Iarray.init 31 (fun i -> (if i = 3 then -1 else i), Fun.id) in
      let none = S.acquire (S.create []) in
      require "accepted a negative limit"
        (match Aurox.First.batch ~pool ~jobs ~grain:2 none invalid with
         | _ -> false | exception Invalid_argument _ -> true);
      check ~pool jobs 1 before (requests 23))
      [1;2;4;8]);
  require "lost old rows" (S.read before = original);
  Printf.printf "%d batches matched whole-list filtering in request order.\n" !trials
