(* The integers and arrays of the machine that the code was compiled for. *)
type t = { minimum : Z.t; maximum : Z.t; array_limit : Z.t }

let of_report (report : Decode.report) =
  match report.target with
  | None -> failwith "the captured program does not name its machine"
  | Some { int_bits; array_limit } ->
    if int_bits <> 31 && int_bits <> 63 then failwith "invalid target integer width";
    let half = Z.shift_left Z.one (int_bits - 1) in
    let maximum = Z.pred half in
    if Z.sign array_limit <= 0 || Z.gt array_limit maximum then failwith "invalid target array bound";
    (match report.signature with
     | Some { signature_target; _ } when signature_target <> report.target ->
       failwith "different signature and implementation target"
     | _ -> ());
    { minimum = Z.neg half; maximum; array_limit }

(* The longest string. It takes as many words as the largest array, and its last byte is padding. *)
let string_limit t =
  let word = if Z.numbits t.maximum = 30 then 4 else 8 in
  Z.pred (Z.mul (Z.of_int word) t.array_limit)

(* These names stand for the limits in generated code, so a proof holds on other machines. *)
let low = "lo₀"
let high = "hi₀"
let cap = "cap₀"

(* The position in an array that a proof is about. *)
let position = "i₀"

let value t name =
  if name = low then t.minimum else if name = high then t.maximum
  else if name = cap then t.array_limit else invalid_arg "Target.value"
