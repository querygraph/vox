let valid quantity = 0 <= quantity && quantity <= 100

let limit quantity = quantity * 50

let fair quantity total =
  valid quantity && 0 <= total && total <= limit quantity

let line quantity =
  if quantity >= 10 then quantity * 45 else quantity * 50
