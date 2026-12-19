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

let () =
  let result = match Array.to_list Sys.argv with
    | [_] -> boundary ()
    | [_;"--calls"] ->
        let calls = Yojson.Safe.Util.to_list (Yojson.Safe.from_channel stdin) in
        `List (List.map call calls)
    | _ -> failwith "unexpected probe arguments" in
  Yojson.Safe.to_channel stdout result
