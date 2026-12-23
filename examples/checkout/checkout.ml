let ready balance books pens = 10_000 <= balance && Cart.valid books pens

let covered balance (books : int) (pens : int) left =
  0 <= left && left <= balance

let pay balance books pens = balance - Cart.total books pens
