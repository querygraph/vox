open Leanox_core

let () =
  let grain = max_int and n = 2 in
  let count = Parallel.chunks ~grain n in
  let #(lo,hi) = Parallel.range ~grain n 0 in
  let changed = (n + grain - 1) / grain in
  if (count,lo,hi,changed) <> (1,0,2,-1) then failwith "boundary";
  if Parallel.chunks ~grain 0 <> 0 then failwith "empty";
  let #(a,b) = Parallel.range ~grain:4 10 2 in
  if (a,b) <> (8,10) then failwith "tail";
  Yojson.Safe.to_channel stdout
    (`Assoc ["chunks",`Int count; "range",`List [`Int lo;`Int hi]; "changed",`Int changed])
