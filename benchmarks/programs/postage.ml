(* Build the basket and expected prices outside the timed batch. *)
let size = 262_144

let () =
  let task = int_of_string Sys.argv.(3) in
  let amounts = Iarray.init size (fun i ->
    if task = 0 then i mod 10_000
    else match i land 7 with
      | 0 -> 4999
      | 1 -> 5000
      | 2 -> max_int
      | 3 -> i
      | 4 -> min_int
      | _ -> -i) in
  let expected = Iarray.map (fun subtotal ->
    if subtotal < 0 then None
    else Some (if subtotal <= 4999 then 499 else 0)) amounts in
  let check i =
    let fee = Cart.postage (Iarray.get amounts i) in
    Option.equal Int.equal fee (Iarray.get expected i) in
  Runner.run ~size ~depth:task ~grain:256 ~failure:"postage" check
