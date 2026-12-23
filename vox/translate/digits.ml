let limits = [ "lo₀", "minimum"; "hi₀", "maximum"; "cap₀", "arrayLimit" ]

let half n = Z.shift_right n 1
let odd n = if Z.is_odd n then 1 else 0

let rec spell ~zero ~suc ~twice n =
  if Z.sign n = 0 then zero
  else
    let rest = if Z.equal n Z.one then zero else Text.app twice [ spell ~zero ~suc ~twice (half n) ] in
    if Z.is_odd n then Text.app suc [ rest ] else rest

let numeral = spell ~zero:"zero₀" ~suc:"suc₀" ~twice:"Digits.twice"

let small n = if Z.leq (Z.abs n) Z.one then Some (Term.shift (Z.to_int n) Term.zero) else None

let literal n =
  match small n with
  | Some term -> term
  | None -> Term.atom ("Digits." ^ (if Z.sign n < 0 then "neg" else "n") ^ Z.to_string (Z.abs n))

(* As one name in a sum, where a term may not have steps. *)
let name n = Term.show (literal n)

(* Prove Sum a (b + carry) (a + b + carry). *)
let rec add ?(carry = 0) a b : Text.tree =
  if Z.sign a = 0 && Z.sign b = 0 then
    if carry = 1 then App ("Digits.right", [ Word "(suc₀ zero₀)" ]) else App ("Digits.left", [ Word "zero₀" ])
  else
    let rule =
      match odd a, odd b + carry with
      | 0, 0 -> "even" | 0, 1 -> "oddRight" | 0, _ -> "two"
      | _, 0 -> "oddLeft" | _, 1 -> "both" | _, _ -> "three" in
    let carry = (odd a + odd b + carry) / 2 in
    App ("Digits." ^ rule, [ add ~carry (half a) (half b) ])

let byte code = "Digits.byte" ^ string_of_int code
let byte_proof code = Text.App ("Digits.code", [ add (Z.of_int code) (Z.of_int (255 - code)) ])

(* A signed name as a difference of naturals, with its proof. *)
let difference ~anchors ~assume (x, sign) =
  let n = List.assoc x anchors in
  let size = Z.abs n and limit = List.mem_assoc x limits in
  let magnitude =
    if limit || String.starts_with ~prefix:"Digits." x then "Digits.magnitude" ^ Z.to_string size
    else numeral size in
  let swap (a, b, proof) = b, a, Text.App ("Digits.swap", [ proof ]) in
  let when_ condition f x = if condition then f x else x in
  (size, Z.zero, Text.App ("Digits.natural", [ Word magnitude ]))
  |> when_ (Z.sign n < 0) swap
  |> when_ limit (fun (a, b, proof) -> a, b, Text.App ("Digits.replace", [ Word (assume x); proof ]))
  |> when_ (sign = -1) swap

let join (c, d, part) (a, b, proof) = Z.add c a, Z.add d b, Text.App ("Digits.join", [ part; proof; add c a; add d b ])

let positive ~anchors ~assume atoms =
  let join atom sum = join (difference ~anchors ~assume atom) sum in
  let a, b, proof = List.fold_right join atoms (Z.zero, Z.zero, Text.App ("Digits.natural", [ Word "zero₀" ])) in
  if Z.leq a b then invalid_arg "Digits.positive";
  let gap = Z.pred (Z.sub a b) in
  Text.App ("Digits.positive", [ proof; add ~carry:1 b gap ])

let is_literal x = x = Term.one || String.starts_with ~prefix:"Digits." x

let sum ~anchors x y =
  let difference = difference ~anchors ~assume:(fun _ -> invalid_arg "Digits.sum") in
  let a, b, proof = join (difference x) (difference y) in
  let size = Z.abs (Z.sub a b) in
  Z.sub a b, if Z.geq a b then Text.App ("Digits.above", [ proof; add b size ]) else App ("Digits.under", [ proof; add a size ])
