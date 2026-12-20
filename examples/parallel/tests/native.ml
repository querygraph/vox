(* The native reference uses wider arithmetic for the signed step. *)
let at i =
  match i mod 8 with
  | 0 -> min_int
  | 1 -> max_int
  | _ -> i - 128

let check n =
  let left = Iarray.init n at in
  let right = Iarray.init (n / 2) (fun i -> i - 40) in
  let compare what actual oracle =
    if Iarray.length actual <> n then failwith what;
    Iarray.iteri (fun i result ->
      if result <> oracle i then failwith what) actual in
  let step i =
    Int64.(to_int (min (of_int Stdlib.max_int) (succ (of_int (at i))))) in
  compare "step" (Samples.adjust left) step;
  compare "guard" (Samples.monotone left) (fun _ -> true);
  compare "peaks" (Samples.peaks left right)
    (fun i -> if i < n / 2 then max (at i) (i - 40) else at i);
  compare "alias" (Samples.peaks left left) at;
  compare "copy" (Samples.copy left) at;
  compare "strings" (Samples.copy (Iarray.init n string_of_int)) string_of_int;
  compare "accept" (Samples.accept (Iarray.init n Fun.id)) Fun.id

let () =
  List.iter check [0; 1; 63; 64; 65; 127; 128; 129; 513; 65_537];
  for bits = 0 to 3 do
    let flags = Iarray.init 17 (fun i -> bits land (1 lsl i) <> 0) in
    let answers = Pair.covered flags in
    if Iarray.length answers <> 17 || not (Iarray.for_all Fun.id answers)
    then failwith "pair"
  done;
  print_endline "empty, edges, aliases, polymorphism and pairs passed"
