open Shelves

let shelf = [: 1922; 1949; 1949; 1961; 1984 :]

let () =
  Printf.printf "1949 goes to place %d\n" (place shelf 1949);
  Printf.printf "%d copies\n" (copies shelf 1949);
  Printf.printf "The newest is from %d\n" (newest [ 1949; 1984; 1922 ]);
  Printf.printf "%d bookends\n" (bookends [ 5; 0; 12 ])
