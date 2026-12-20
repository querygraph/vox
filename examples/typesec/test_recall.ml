open Recall
open Verified

let rank = function Public -> 0 | Internal -> 1 | Sensitive -> 2 | Secret -> 3

(* Independent of the generated decision tables, pool and gathering loop. *)
let visible ceiling r =
  r.inside && r.unrestricted && r.valid && not r.expired && r.allowed &&
  rank r.level <= rank ceiling

let reference ceiling limit rows =
  Iarray.to_list rows |> List.filter (visible ceiling) |> List.map (fun r -> r.id)
  |> List.take limit

let all_levels = [Public; Internal; Sensitive; Secret]

let reason r =
  if not r.inside then Outside
  else if not r.unrestricted then Quarantined
  else if not r.valid then Invalid
  else if r.expired then Expired
  else if not r.allowed then Denied
  else Visible

let audit_policy () =
  let checked = ref 0 in
  List.iter (fun ceiling ->
    List.iter (fun level ->
      let within = rank level <= rank ceiling in
      let join = if within then ceiling else level in
      if labels level ceiling <> (within, join) then failwith "labels";
      if disclosure within false <> (if within then Reveal else Suppress)
         || disclosure within true <> (if within then Reveal else Redact)
      then failwith "direct and search disclosure";
      for bits = 0 to 31 do
        let bit i = bits land (1 lsl i) <> 0 in
        let r = {id=string_of_int bits; level; inside=bit 0; unrestricted=bit 1;
                 valid=bit 2; expired=bit 3; allowed=bit 4} in
        let expected = if visible ceiling r then Some r.id else None in
        if verdict r.inside r.unrestricted r.valid r.expired r.allowed <> reason r
        then failwith "reason priority";
        if decide ceiling r <> expected then failwith "policy mismatch";
        incr checked
      done) all_levels) all_levels;
  !checked

let row id level =
  {id; level; inside=true; unrestricted=true; valid=true; expired=false; allowed=true}

let suppress reason r =
  match reason mod 6 with
  | 0 -> {r with inside=false}
  | 1 -> {r with unrestricted=false}
  | 2 -> {r with valid=false}
  | 3 -> {r with expired=true}
  | 4 -> {r with allowed=false}
  | _ -> {r with level=Secret}


(* Observe reads with test counters. Production callbacks are pure.
   Project the query first, and fail if a forbidden payload is touched. *)
let check_ranked ceiling limit rows =
  let visited = ref [] and opened = ref [] in
  let project (i, matches, r) =
    visited := i :: !visited;
    if matches then Some r else None in
  let reveal (i, matches, r) =
    if not (matches && visible ceiling r) then failwith "forbidden payload";
    opened := i :: !opened;
    i, r.id in
  let expected = List.filter_map (fun (i, matches, r) ->
      if matches && visible ceiling r then Some (i, r.id) else None) rows
    |> List.take limit in
  let n = if limit = 0 then 0 else if List.length expected < limit then List.length rows
    else fst (List.hd (List.rev expected)) + 1 in
  let actual = Ranked.search ~limit ~ceiling ~project ~reveal rows in
  if actual <> expected || List.rev !opened <> List.map fst expected ||
     List.rev !visited <> List.init n Fun.id then failwith "ranked payload or visit order"

let test_ranked () =
  let count = ref 0 in
  let run ceiling limit rows =
    check_ranked ceiling limit rows;
    incr count in
  let pub = row "duplicate" Public and high = row "secret" Secret in
  let expired = {pub with expired=true} in
  let rows = [0,true,high; 1,false,pub; 2,true,expired; 3,true,pub; 4,true,pub] in
  List.iter (fun ceiling ->
    List.iter (fun limit -> run ceiling limit rows) [0;1;2;3;max_int]) all_levels;
  let random = Random.State.make [| 7; 67 |] in
  let draw bound = Random.State.int random bound in
  for n = 0 to 127 do
    let rows = List.init n (fun i ->
        let r = row (string_of_int (draw 4)) (List.nth all_levels (draw 4)) in
        i, draw 3 <> 0, if draw 2 = 0 then suppress (draw 5) r else r) in
    List.iter (fun ceiling ->
      List.iter (fun limit -> run ceiling limit rows)
        [0;1;2;8;n;max_int]) all_levels
  done;
  !count

exception Failed of int

(* Force the second range to publish its failure before the first
   can raise. Starting the third interval witnesses publication.
   Only this diagnostic callback coordinates with another worker. *)
let failures pool ~grain ~limit =
  let parallel = Aurox.Parallel.capacity >= 2 in
  let lock = Mutex.create () and ready = Condition.create () in
  let recorded = ref false in
  let first = grain - 1 in
  let fail i =
    if i = first then begin
      if parallel then Mutex.protect lock (fun () ->
        while not !recorded do Condition.wait ready lock done);
      raise (Failed i)
    end;
    if i = grain then raise (Failed i);
    if i = 2 * grain then
      Mutex.protect lock (fun () -> recorded := true; Condition.signal ready);
    Some i in
  let rows = Iarray.init (2 * grain + 1) Fun.id in
  match Aurox.Ordered.filter_map ~pool ~jobs:2 ~grain ~limit fail rows with
  | exception Failed i when i = first -> ()
  | _ -> failwith "failure order"

(* Independent oracle by request. Swapping just the clocks changes the
   winner even for two requests at the same clearance and limit. *)
let test_queries () =
  let module S = Aurox.Snapshot in
  let module Q = Queries in
  let total = ref 0 in
  let live = row "fresh" Public in
  let expired = {live with expired = true} in
  let run ?pool jobs n =
    let decisions = Iarray.init n (fun i -> if i mod 2 = 0 then live else expired) in
    let secret = row "secret" Secret and other = row "later" Public in
    let rows = Q.[Shared secret; Timed decisions; Shared other; Shared other] in
    let store = S.create rows in
    let view = S.acquire store in
    if not (S.publish store ~seen:view []) then failwith "replace search facts";
    let requests = Iarray.init n (fun i ->
        match i mod 7 with
        | 0 | 1 -> 1, Public
        | 2 -> 0, Secret
        | 3 -> 3, Secret
        | 4 -> 4, Sensitive
        | 5 -> max_int, Public
        | _ -> 2, Internal) in
    let ids = Q.search ?pool ~jobs ~grain:2 view requests in
    let expected = Iarray.mapi (fun i (k, c) ->
        let timed = if i mod 2 = 0 then live else expired in
        reference c k [: secret; timed; other; other :]) requests in
    if ids <> expected then failwith "reader used the wrong time, rank or clearance";
    total := !total + n in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun jobs ->
      List.iter (fun n -> run jobs n; run ~pool jobs n) [0;1;2;7;33;129])
      [1;2;4;8]);
  !total

let () =
  let grouped = test_queries () in
  let facts = audit_policy () in
  let ranked = test_ranked () in
  let ceiling = Internal in
  let hidden = row "A" Secret and b = row "B" Internal and c = row "C" Public in
  let witness = [: hidden; b; c :] in
  let query = search ~jobs:3 ~grain:1 ~limit:1 ~ceiling in
  if query witness <> ["B"] || query [: b; c :] <> ["B"] then failwith "suppression witness";
  let premature xs = Iarray.to_list xs |> List.take 1 |> List.filter_map (decide ceiling) in
  if premature witness <> [] || premature [: b; c :] <> ["B"] then failwith "bad witness";
  let batches = ref 0 and controls = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    failures pool ~grain:1 ~limit:0;
    failures pool ~grain:4 ~limit:1;
    let duplicates = [: hidden; b; hidden; b; c :] in
    if search ~pool ~jobs:3 ~grain:1 ~limit:2 ~ceiling duplicates <> ["B";"B"] ||
       search ~pool ~jobs:3 ~grain:max_int ~limit:max_int ~ceiling duplicates
         <> ["B";"B";"C"] then failwith "multiplicity after failure";
    for n = 0 to 7 do
      for bits = 0 to (1 lsl n) - 1 do
        let rows = Iarray.init n (fun i ->
          let r = row (string_of_int i) Internal in
          if bits land (1 lsl i) = 0 then suppress (i + bits) r else r) in
        let public = Iarray.to_list rows |> List.filter (visible ceiling) |> Iarray.of_list in
        for limit = 0 to n + 1 do
          let expected = reference ceiling limit rows in
          let baseline = search ~jobs:1 ~grain:1 ~limit ~ceiling public in
          if baseline <> expected then failwith "visible-only control";
          incr controls;
          List.iter (fun jobs ->
            List.iter (fun grain ->
              let found = search ~pool ~jobs ~grain ~limit ~ceiling rows in
              if found <> baseline then failwith "hidden insertion changed an answer";
              incr batches) [1;3;max_int]) [1;2;8]
        done
      done
    done);
  Printf.printf "%d policy cases, %d controls, %d ordered prefixes, %d ranked reads, %d grouped requests. Limit one returns B with or without A.\n"
    facts !controls !batches ranked grouped
