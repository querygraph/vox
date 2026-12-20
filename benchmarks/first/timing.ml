external clock : bool -> int64 = "vox_bench_clock"

let now () = clock false
let ns t = Int64.sub (now ()) t
let elapsed times i t = times.(i) <- ns t

let span f =
  let start = now () in
  let cpu = clock true in
  let result = f () in
  let used = Int64.sub (clock true) cpu in
  let wall = ns start in
  Printf.eprintf "work %.9f %.9f\n" (Int64.to_float wall *. 1e-9) (Int64.to_float used *. 1e-9);
  result

let samples name times =
  Printf.eprintf "%s" name;
  Array.iter (Printf.eprintf " %Ld") times;
  Printf.eprintf "\n%!"
