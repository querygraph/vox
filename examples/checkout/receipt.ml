let valid books pens = Cart.valid books pens

let nonnegative (_ : int) (_ : int) amount = 0 <= amount

let saving books pens =
  Price.limit books + Price.limit pens - Cart.total books pens
