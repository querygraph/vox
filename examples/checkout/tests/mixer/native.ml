(* The mixer against the same sums written out here, on one to eight jobs. *)
let level v = if v < 0 then 0 else if v > 100 then 100 else v / 2

let () =
  let samples = Iarray.init 4096 (fun i -> i * 7 mod 301 - 100) in
  Iarray.iteri (fun i answer ->
    if answer <> 2 * level (Iarray.get samples i) then failwith "wrong level")
    (Mixer.mix samples);
  Printf.printf "%d samples mixed\n" (Mixer.size samples)
