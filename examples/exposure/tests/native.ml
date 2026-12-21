(* Subtract in the wider type before clamping. *)
let expected black x =
  let v = Int64.sub (Int64.of_int x) (Int64.of_int black) in
  Int64.to_int (Int64.max 0L (Int64.min v 255L))

let tested = ref 0
let check black pixels =
  if not (Film.calibrated black pixels) then failwith "invalid calibration";
  let before = Iarray.to_array pixels in
  let a = Film.develop black pixels and b = Film.direct black pixels in
  if a <> b || Iarray.length a <> Array.length before then failwith "different images";
  Array.iteri (fun i x ->
    let value = Iarray.get a i in
    if Iarray.get pixels i <> x || value <> expected black x ||
       not (Film.correct black pixels i value) then failwith "bad level";
    incr tested) before

let () =
  if Film.calibrated (-1) [: :] || Film.calibrated 256 [: :] then failwith "black";
  for black = 0 to 255 do
    check black [: :];
    check black [: min_int; max_int; black - 1; black; black + 1;
                   black + 254; black + 255; black + 256 :];
    check black (Iarray.init 1024 (fun i -> i - 256))
  done;
  check 37 (Iarray.init 262_144 (fun i -> ((i * 601) land 1023) - 256));
  Printf.printf "%d checked pixels\n" !tested
