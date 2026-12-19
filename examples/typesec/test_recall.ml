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

let audit_policy () =
  let checked = ref 0 in
  List.iter (fun ceiling ->
    List.iter (fun level ->
      for bits = 0 to 31 do
        let bit i = bits land (1 lsl i) <> 0 in
        let r = {id=string_of_int bits; level; inside=bit 0; unrestricted=bit 1;
                 valid=bit 2; expired=bit 3; allowed=bit 4} in
        let expected = if visible ceiling r then Some r.id else None in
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

let () =
  let facts = audit_policy () in
  let ceiling = Internal in
  let hidden = row "A" Secret and b = row "B" Internal and c = row "C" Public in
  let witness = [: hidden; b; c :] in
  let query = search ~jobs:3 ~grain:1 ~limit:1 ~ceiling in
  if query witness <> ["B"] || query [: b; c :] <> ["B"] then failwith "suppression witness";
  let premature xs = Iarray.to_list xs |> List.take 1 |> List.filter_map (decide ceiling) in
  if premature witness <> [] || premature [: b; c :] <> ["B"] then failwith "bad witness";
  let batches = ref 0 and controls = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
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
  Printf.printf "%d policy cases, %d controls, %d ordered prefixes. Limit one returns B with or without A.\n"
    facts !controls !batches
