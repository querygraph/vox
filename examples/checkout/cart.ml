let valid books pens = Price.valid books && Price.valid pens

let fair books pens total =
  valid books pens && 0 <= total
  && total <= Price.limit books + Price.limit pens

let total books pens = Price.line books + Price.line pens
