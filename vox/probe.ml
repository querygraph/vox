open Leanox_core

let call = function
  | `List [`Int grain; `Int n] -> `Int (Parallel.chunks ~grain n)
  | `List [`Int grain; `Int n; `Int k] ->
      let #(lo,hi) = Parallel.range ~grain n k in
      `List [`Int lo; `Int hi]
  | _ -> failwith "expected [grain,n] or [grain,n,k]"

let boundary () =
  let grain = max_int and n = 2 in
  let count = Parallel.chunks ~grain n in
  let #(lo,hi) = Parallel.range ~grain n 0 in
  let changed = (n + grain - 1) / grain in
  if (count,lo,hi,changed) <> (1,0,2,-1) then failwith "boundary";
  if Parallel.chunks ~grain 0 <> 0 then failwith "empty";
  let #(a,b) = Parallel.range ~grain:4 10 2 in
  if (a,b) <> (8,10) then failwith "tail";
  (`Assoc ["chunks",`Int count; "range",`List [`Int lo;`Int hi]; "changed",`Int changed])

(* A minimal verified caller, checked in the native probe annotation. *)
let indices ~jobs ~grain n = Parallel.init ~jobs ~grain n (fun i -> i)

let pooled_indices ~jobs ~grain n =
  Parallel.with_pool (fun pool -> Parallel.init ~pool ~jobs ~grain n (fun j -> j))

exception At of int

let slots jobs =
  let cases = ref 0 in
  List.iter (fun n ->
    List.iter (fun grain ->
      let init f = Parallel.init ~jobs ~grain n f in
      let a = indices ~jobs ~grain n in
      if a <> Iarray.init n Fun.id then failwith "gather order";
      if pooled_indices ~jobs ~grain n <> a then failwith "pooled gather order";
      if n >= 4 then begin
        match init (fun i -> if i = 1 || i = n - 1 then raise (At i) else i) with
        | exception At 1 -> ()
        | _ -> failwith "expected least failing index"
      end;
      incr cases) [1;2;7;max_int]) [0;1;2;4;9;127];
  `Assoc ["jobs",`Int jobs; "capacity",`Int Parallel.capacity; "cases",`Int !cases]

let () =
  let result = match Array.to_list Sys.argv with
    | [_] -> boundary ()
    | [_;"--slots";jobs] -> slots (int_of_string jobs)
    | [_;"--mailbox"] -> Pool_probe.check ()
    | [_;"--calls"] ->
        let calls = Yojson.Safe.Util.to_list (Yojson.Safe.from_channel stdin) in
        `List (List.map call calls)
    | _ -> failwith "unexpected probe arguments" in
  Yojson.Safe.to_channel stdout result
