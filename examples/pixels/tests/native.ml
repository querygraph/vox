open Rgb

let pixels =
  [min_int; -1; 0; 1; 2; 3; 9; 10; 255; 256; 257; 65534; 65535; 65536; max_int]
let lengths = [0; 1; 2; 3; 5; 6; 8; 769; 770; 771; 196607; 196608; 196609]
let settings = [1, 1; 2, 1; 4, 2; 8, 4; 8, 256; max_int, max_int]

let offset i = if i < 0 || i >= 65536 then None else Some (i + i + i + 2)

let test i =
  assert (blue i = offset i);
  assert (exact i)

let check pool n =
  let values = Iarray.init n (fun i -> (i lxor 173) land 255) in
  let source = Iarray.of_list pixels in
  let expected i =
    match offset i with
    | Some j when j < n -> Some (Iarray.get values j)
    | _ -> None in
  let want = Iarray.map expected source in
  Iarray.iter (fun p -> assert (channel values p = expected p)) source;
  List.iter (fun (jobs, grain) ->
    assert (gather pool ~jobs ~grain values source = want);
    assert (gather pool ~jobs ~grain values [: :] = [: :]);
    assert (audit pool ~jobs ~grain source = Iarray.map (fun _ -> true) source))
    settings

let () =
  for i = 0 to 65535 do test i done;
  List.iter test pixels;
  assert (channel [: "red"; "green"; "blue" :] 0 = Some "blue");
  Aurox.Parallel.with_pool (fun pool -> List.iter (check pool) lengths);
  print_endline "65536 pixel offsets, 13 buffer lengths and 78 batch settings passed"
