(* Check every result and the exact number of rows read. *)
let require label ok = if not ok then failwith label

let one_case limit xs expected =
  let calls = ref 0 in
  let choose x = incr calls; x in
  let found = Aurox.First.select ~limit choose xs in
  require "wrong prefix" (found = expected);
  let rec consumed k count = function
    | _ when k = 0 -> count
    | [] -> count
    | None :: tail -> consumed k (count + 1) tail
    | Some _ :: tail -> consumed (k - 1) (count + 1) tail
  in
  require "unnecessary or skipped visit" (!calls = consumed limit 0 xs)

let () =
  let bad = function
    | -1 -> failwith "unreachable row"
    | id -> Some id
  in
  require "touched the skipped tail" (Aurox.First.select ~limit:1 bad [7; -1] = [7]);
  require "zero visited a record" (Aurox.First.select ~limit:0 bad [-1] = []);
  require "accepted a negative bound"
    (match Aurox.First.select ~limit:(-1) bad [-1] with
     | _ -> false | exception Invalid_argument _ -> true);
  let long = List.init 250_000 (fun i -> if i = 249_999 then Some i else None) in
  one_case max_int long [249_999];
  let random = Random.State.make [|44; 2|] in
  let count = ref 0 in
  for size = 0 to 128 do
    for _ = 1 to 12 do
      let xs = List.init size (fun _ ->
          if Random.State.int random 3 = 0 then Some (Random.State.int random 7)
          else None) in
      let expected = List.filter_map Fun.id xs in
      List.iter (fun limit -> incr count; one_case limit xs (List.take limit expected))
        [0;1;2;8;size;max_int]
    done
  done;
  Printf.printf "%d prefix and visit counts matched, including repeated results.\n%!" !count
