let rec path n =
  if n = 1 then []
  else (n land 1 = 1) :: path (n lsr 1)

let () =
  let paths = (1 lsl 12) - 1 in
  let results = Aurox.Parallel.init ~jobs:8 ~grain:64 (2 * paths)
      (fun i ->
        let level = i land 1 = 1 in
        let wires = path (1 + i / 2) in
        Circuit.trip level wires = level && Circuit.restored level wires) in
  Iarray.iter (fun ok -> if not ok then failwith "lost signal") results;
  Printf.printf "false becomes %b, %d round trips passed\n"
    (Polarity.convert false) (Iarray.length results)
