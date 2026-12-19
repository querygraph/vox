module P = Aurox.Parallel
exception Bad of int

let decode i =
  if i = 5 || i = 11 then raise (Bad i);
  i

let () =
  P.with_pool (fun pool ->
    let run f = P.init ~pool ~jobs:4 ~grain:3 12 f in
    (match run decode with
     | exception Bad i -> Printf.printf "first error = %d\n" i
     | _ -> failwith "expected an error");
    let good = run Fun.id in
    Printf.printf "next batch = %d rows\n" (Iarray.length good))
