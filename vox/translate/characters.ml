(* String constants in the model. *)

let codes s = List.map Char.code (List.of_seq (String.to_seq s))
let number n = Digits.literal (Z.of_int n)

let letters s = List.fold_right (fun c rest -> Text.app "Characters.more" [ Term.show (number c); rest ]) (codes s) "Characters.nothing"
let arguments s = [ Term.show (number (String.length s)); letters s ]
let spelled s = Text.app "Characters.text" (arguments s)

let rec pairs = function [] -> invalid_arg "Characters.pairs" | [ last ] -> last | first :: rest -> Text.product [ first; pairs rest ]

(* Its characters fit. The last proof is for a position after the end. *)
let proof s = Text.app "Characters.bytes" (arguments s @ [ pairs (List.map Digits.byte (codes s @ [ 0 ])) ])
