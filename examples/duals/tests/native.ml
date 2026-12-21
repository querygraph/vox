open Duals

(* Enumerate every ordered shape, direction and optional Boolean label
   through four leaves. Compare the labels as well as the shape. *)
let rec cases n =
  if n = 1 then
    List.concat_map (fun x -> [Send x; Receive x]) [None; Some false; Some true]
  else List.init (n - 1) (fun i ->
    let left = cases (i + 1) and right = cases (n - 1 - i) in
    List.concat_map (fun l ->
      List.concat_map (fun r -> [Choose (l, r); Offer (l, r)]) right) left)
    |> List.concat

let rec paired p q =
  match p, q with
  | Send x, Receive y | Receive x, Send y -> x = y
  | Choose (l, r), Offer (a, b) | Offer (l, r), Choose (a, b) ->
      paired l a && paired r b
  | _ -> false

let rec chain acc n =
  if n = 0 then acc else chain (Choose (Send (Some (n mod 2 = 0)), acc)) (n - 1)

let () =
  let small = List.init 4 (fun i -> cases (i + 1)) |> List.concat |> Iarray.of_list in
  let length = Iarray.length small in
  let total = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    let verify input =
      let result = partners pool input in
      let restored = partners pool result in
      let checked = validate pool input in
      assert (Iarray.length result = Iarray.length input);
      assert (restored = input);
      assert (Iarray.length checked = Iarray.length input);
      Iarray.iteri (fun i p ->
        let other = Iarray.get result i in
        assert (paired p other && fits p other);
        assert (Iarray.get checked i);
        incr total) input in
    verify small;
    let deep = chain (Receive None) 1500 in
    verify [: deep; Offer (deep, deep); deep :];
    List.iter (fun n ->
      verify (Iarray.init n (fun i -> Iarray.get small ((i * 37) mod length))))
      [0; 1; 15; 16; 17; 127; 128; 129; 65_536];
    let labels = [: Offer (Send None, Receive (Some min_int)); Send (Some max_int) :] in
    assert (partners pool (partners pool labels) = labels));
  Printf.printf "%d small plans and %d checked positions passed\n" length !total
