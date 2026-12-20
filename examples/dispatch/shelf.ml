let within xs i = 0 <= i && i < Iarray.length xs
let take xs i = Iarray.get xs i

let empty stock = stock <= 0
let ready stock = not (empty stock)
let shipped stock left = ready stock && left = stock - 1
let ship stock = stock - 1
