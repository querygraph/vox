(* This benchmark links the independent predicate from test_recall
   and the timing and allocation probes from the V4 benchmark. *)
open Recall
open Verified

let length = 131_072
let grain = 512
let limit = 8
let ceiling = Internal

(* Each block visits the same 128 tuples once, in a seeded shuffle.
   In the mixed case only two of the tuples pass. In the second
   case every row reaches disclosure and half pass. *)
let candidates mode =
  let state = Random.State.make [|913; 42|] in
  let levels = [|Public; Internal; Sensitive; Secret|] in
  let order = Array.init 128 Fun.id in
  let row i =
    if i mod 128 = 0 then
      for j = 127 downto 1 do
        let k = Random.State.int state (j + 1) in
        let old = order.(j) in order.(j) <- order.(k); order.(k) <- old
      done;
    let code = order.(i mod 128) in
    let bit j = code land (1 lsl j) <> 0 in
    let facts = mode = "clearance" in
    {id=string_of_int i; level=levels.(code lsr 5);
     inside=facts || bit 0; unrestricted=facts || bit 1; valid=facts || bit 2;
     expired=not facts && bit 3; allowed=facts || bit 4} in
  if mode <> "mixed" && mode <> "clearance" then invalid_arg "recall workload";
  Iarray.init length row

let direct ~pool ~jobs rows =
  let decide r = if Oracle.visible ceiling r then Some r.id else None in
  Aurox.Ordered.filter_map ~pool ~jobs ~grain ~limit decide rows

let checked ~pool ~jobs rows = search ~pool ~jobs ~grain ~limit ~ceiling rows

let workload side mode jobs =
  let rows = candidates mode in
  let query = match side with
    | "predicate" -> direct
    | "tables" -> checked
    | _ -> invalid_arg "recall variant" in
  fun runs ->
    Aurox.Parallel.with_pool (fun pool ->
      for _ = 1 to runs do
        List.iter print_endline (query ~pool ~jobs rows)
      done)

let () =
  match Array.to_list Sys.argv with
  | [_; "capacity"] -> print_int (Domain.recommended_domain_count ())
  | [_; "validate"; mode] ->
      let rows = candidates mode in
      Iarray.iter (fun r ->
        let expected = if Oracle.visible ceiling r then Some r.id else None in
        if decide ceiling r <> expected then failwith "different decisions") rows;
      List.iter print_endline (Oracle.reference ceiling limit rows)
  | [_; side; "profile"; mode; jobs; _] ->
      Meter.allocations (workload side mode (int_of_string jobs))
  | [_; side; mode; jobs; runs; _] ->
      Meter.measure (workload side mode (int_of_string jobs)) (int_of_string runs)
  | _ -> invalid_arg "recall benchmark arguments"
