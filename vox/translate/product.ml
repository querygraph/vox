(* A proof that a chain of additions multiplies by a constant. *)
let proof x factor ~swapped =
  let apply rule proof = Text.app ("Product." ^ rule) [ proof ] in
  let negative = Z.sign factor < 0 in
  let size = Z.abs factor in
  let rec go bit proof =
    if bit < 0 then proof
    else
      let doubled = apply "double" proof in
      go (bit - 1) (if Z.testbit size bit then apply "add" doubled else doubled) in
  let exact =
    if Z.sign factor = 0 then "refl"
    else
      let unit_ = if negative then Text.app "Machine.minus" [ Term.origin; x ] else x in
      let sum = go (Z.numbits size - 2) (Text.app "Product.start" [ unit_ ]) in
      if negative then Text.app "Product.negative" [ x; sum ] else apply "finish" sum in
  if swapped then Text.app "Product.flip" [ x; Term.show (Digits.literal factor); exact ] else exact
