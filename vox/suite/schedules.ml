(* Every schedule of a few small calls of Parallel.init, by brute force. The proof is about traces of
   any length. This looks at the same rules in another way. *)

(* A worker that owns some indices, or is ready to claim a chunk. One that retired is gone. *)
type worker = Ready | Owns of int * int

type state = { cursor : int; workers : worker list; written : int list }

module Seen = Set.Make (struct type t = state let compare = compare end)

let rec without x = function [] -> [] | y :: rest -> if x = y then rest else y :: without x rest

(* The number of states, and whether the first index could be the last one written. *)
let explore p ~n ~grain ~jobs =
  let number = function Run.Number n -> Z.to_int n | _ -> assert false in
  let z = Z.of_int in
  let chunks = number (Run.run_call p (Chunks (grain, z n))) in
  let count = min chunks jobs in
  if count <= 1 then 1, false
  else begin
    let seen = ref Seen.empty and delayed = ref false and completed = ref false in
    let step state worker =
      let others = without worker state.workers in
      let next cursor workers written = { cursor; workers = List.sort compare workers; written } in
      match worker with
      | Ready when state.cursor >= chunks -> next (state.cursor + 1) others state.written
      | Ready ->
        (match Run.run_call p (Range (grain, z n, z state.cursor)) with
         | Numbers (a, b) -> next (state.cursor + 1) (Owns (Z.to_int a, Z.to_int b) :: others) state.written
         | _ -> assert false)
      | Owns (i, stop) ->
        if List.mem i state.written || not (0 <= i && i < stop && stop <= n) then failwith "a duplicate store, or one out of range";
        next state.cursor ((if i + 1 = stop then Ready else Owns (i + 1, stop)) :: others) (List.sort compare (i :: state.written)) in
    let rec go = function
      | [] -> ()
      | state :: rest when Seen.mem state !seen -> go rest
      | state :: rest ->
        seen := Seen.add state !seen;
        let retired = count - List.length state.workers in
        if retired <> max 0 (state.cursor - chunks) then failwith "the retired workers don't match the cursor";
        if state.workers = [] then begin
          if state.written <> List.init n Fun.id then failwith "a write is missing at the join";
          completed := true
        end;
        if retired = count - 1 && List.mem (n - 1) state.written && not (List.mem 0 state.written) then delayed := true;
        go (List.map (step state) (List.sort_uniq compare state.workers) @ rest) in
    go [ { cursor = 0; workers = List.init count (fun _ -> Ready); written = [] } ];
    if not !completed then failwith "no schedule completes";
    Seen.cardinal !seen, !delayed
  end

type summary = { cases : int; states : int; delayed : int }

let check (p : Run.t) =
  let grains = [ Z.one; Z.of_int 2; Z.of_int 3; p.maximum ] in
  let runs =
    List.concat_map (fun n -> List.concat_map (fun grain -> List.map (fun jobs -> explore p ~n ~grain ~jobs) [ 1; 2; 3; 8 ]) grains) (List.init 8 Fun.id) in
  let delayed = List.length (List.filter snd runs) in
  if delayed = 0 then failwith "never saw the first index written last";
  { cases = List.length runs; states = List.fold_left (fun sum (n, _) -> sum + n) 0 runs; delayed }
