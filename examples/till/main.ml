open Till

let () =
  Printf.printf "%d\n" (cost [ Price 300; Half; Price 500; Price 20 ]);
  Printf.printf "%d\n" (cost [ Half; Half; Price 500 ])
