open Receipt

let show { price; discount; gift } =
  let paid, saved = bill { price; discount; gift } in
  Printf.printf "%d becomes %d and saves %d\n" price paid saved

let () =
  let coffee = { price = 450; discount = None; gift = false } in
  let book = { coffee with price = 1999; discount = Some Half } in
  let card = { coffee with price = 300; gift = true } in
  Iarray.iter show (offer_all [: coffee; book; card :] (Off 500))
