let postage subtotal =
  if Rate.valid subtotal then Some (Rate.quote subtotal) else None

let handles subtotal =
  match postage subtotal with
  | None -> subtotal < 0
  | Some _ -> 0 <= subtotal
[@@vox.check]
