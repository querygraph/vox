let () =
  Printf.printf "%d cents left, %d saved\n"
    (Checkout.pay 12_000 12 3) (Receipt.saving 12 3)
