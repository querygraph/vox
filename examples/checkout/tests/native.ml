(* Every order, at the smallest balance and at a large one. *)
let () =
  let orders = ref 0 in
  for books = 0 to 100 do
    for pens = 0 to 100 do
      let saved = Receipt.saving books pens in
      if saved < 0 then failwith "a discount raised the price";
      List.iter (fun balance ->
        let left = Checkout.pay balance books pens in
        if left < 0 || left > balance then failwith "wrong balance";
        incr orders) [10_000; max_int]
    done
  done;
  Printf.printf "%d orders checked\n" !orders
