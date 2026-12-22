let valid age = 0 <= age

let standard amount = amount = 250

let adult age price =
  if 65 <= age then price = 100 else standard price

let correct age price =
  if age < 12 then price = 0 else adult age price

let ticket age =
  if age < 12 then 0 else if age < 65 then 250 else 100
