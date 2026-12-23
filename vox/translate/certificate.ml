open Vox_solver

exception Large of Z.t

(* A sum as it is spelled. Association and every step stay as they are until a checked
   cancellation or distribution moves them. *)
type sum = Atom of string | Neg of sum | Add of sum * sum

let unit_ = Atom Term.one

let rec sum (t : Term.t) =
  let base =
    match t.parts with
    | None -> Atom t.base
    | Some (Plus, a, b) -> Add (sum a, sum b)
    | Some (Minus, a, b) -> Add (sum a, Neg (sum b))
  in
  String.fold_left (fun e step -> Add (e, if step = '+' then unit_ else Neg unit_)) base t.steps

let rec show = function
  | Atom x -> Text.Word x
  | Neg e -> Text.App ("Machine.negative", [ show e ])
  | Add (a, b) -> Text.App ("Machine.plus", [ show a; show b ])

let signed (x, sign) = if sign = 1 then Atom x else Neg (Atom x)
let spell atoms =
  List.fold_right (fun atom rest -> Text.App ("Machine.plus", [ show (signed atom); rest ])) atoms (Text.Word Term.origin)

(* Add one signed atom to a normal sum. Cancel it with its opposite if there is one. *)
let collect ((x, sign) as atom) tail =
  let rec cancel = function
    | [] -> None
    | other :: rest when other = (x, -sign) ->
      let rule = if sign = 1 then "Linear.cancel" else "Linear.cancelNeg" in
      Some (rest, Text.App (rule, [ Word x; spell rest ]))
    | other :: rest ->
      let pass (rest, proof) = other :: rest, Text.App ("Linear.pass", [ show (signed other); proof ]) in
      Option.map pass (cancel rest)
  in
  if x = Term.origin then tail, Text.App ("Linear.skip", [ spell tail ])
  else
    match cancel tail with
    | Some found -> found
    | None -> atom :: tail, Text.App ("Linear.keep", [ show (signed atom); spell tail ])

(* Bring a sum to normal form in front of [tail], with a proof that it has the same value. *)
let rec normal e tail =
  match e with
  | Atom x -> collect (x, 1) tail
  | Neg (Atom x) -> collect (x, -1) tail
  | Add (a, b) ->
    let middle, right = normal b tail in
    let result, left = normal a middle in
    result, Text.App ("Linear.push", [ right; left ])
  | Neg (Neg e) ->
    let result, proof = normal e tail in
    result, Text.App ("Linear.twiceNeg", [ proof ])
  | Neg (Add (a, b)) ->
    let result, proof = normal (Add (Neg a, Neg b)) tail in
    result, Text.App ("Linear.distribute", [ show a; show b; proof ])

(* Add up facts, halving the list so that the proof stays shallow. *)
let rec combine (facts : Order.fact array) =
  match facts with
  | [| f |] ->
    Add (sum f.left, Neg (sum f.right)), Text.Line (App ("Linear.difference", [ Word f.proof ]))
  | _ ->
    let middle = Array.length facts / 2 in
    let a, p = combine (Array.sub facts 0 middle) in
    let b, q = combine (Array.sub facts middle (Array.length facts - middle)) in
    Add (a, b), Text.App ("Linear.sum", [ p; q ])

(* Use the two leading bits of each multiplier directly, then double and add one bit at a
   time. Opposite terms cancel before each doubling, and the proof so far gets a name. So a
   multiplier of 2^k needs k sums instead of 2^k copies. *)
let weighted weights =
  let bits n = if n = 0 then 0 else Z.numbits (Z.of_int n) in
  let high = max 0 (bits (List.fold_left (fun m (_, n) -> max m n) 0 weights) - 2) in
  let repeated = List.concat_map (fun (f, n) -> List.init (n lsr high) (fun _ -> f)) weights in
  let rec doubled bit (total, bound) lets =
    let atoms, proof = normal total [] in
    if bit < 0 then List.rev lets, bound, proof, atoms
    else begin
      let name = Text.indexed "carry" bit in
      let carry = List.fold_right (fun atom rest -> Add (signed atom, rest)) atoms (Atom Term.origin) in
      let line = Printf.sprintf "(let %s = Linear.reduce %s %s in " name (Text.write bound) (Text.write proof) in
      let twice = Add (carry, carry), Text.App ("Linear.sum", [ Word name; Word name ]) in
      let next =
        match List.filter_map (fun (f, n) -> if (n lsr bit) land 1 = 1 then Some f else None) weights with
        | [] -> twice
        | facts ->
          let extra, part = combine (Array.of_list facts) in
          Add (fst twice, extra), Text.App ("Linear.sum", [ snd twice; part ])
      in
      doubled (bit - 1) next (line :: lets)
    end
  in
  doubled (high - 1) (combine (Array.of_list repeated)) []

let certificate ~positive ~limit weights =
  let largest = List.fold_left (fun m (_, n) -> Z.max m n) Z.zero weights in
  if Z.gt largest (Z.of_int limit) then raise (Large largest);
  let lets, bound, proof, atoms = weighted (List.map (fun (f, n) -> f, Z.to_int n) weights) in
  let above_zero =
    if atoms <> [] && List.for_all (( = ) (Term.one, 1)) atoms then
      let step i = Text.app "Machine.step" [ Term.show (Term.shift (i + 1) Term.zero) ] in
      Text.Word (Option.value (Order.compose (List.init (List.length atoms - 1) step))
        ~default:(Text.app "Machine.same" [ Term.one ]))
    else positive atoms
  in
  String.concat "" lets
  ^ Text.write (App ("Linear.finish", [ bound; proof; above_zero ]))
  ^ String.make (List.length lets) ')'

(* Each fact says that right - left is at least zero. Unknowns are numbered as they appear. *)
let bounds anchors (facts : Order.fact list) =
  let numbers = Hashtbl.create 16 in
  let number x =
    match Hashtbl.find_opt numbers x with
    | Some i -> i
    | None -> let i = Hashtbl.length numbers in Hashtbl.add numbers x i; i
  in
  let bound ({ left; right; _ } : Order.fact) : Linear.bound =
    let side sign term (constant, terms) =
      let k, atoms = Term.linear term in
      let add (constant, terms) (x, weight) =
        let weight = sign * weight in
        match List.assoc_opt x anchors with
        | Some value -> Z.add constant (Z.mul (Z.of_int weight) value), terms
        | None ->
          let already = Option.value (List.assoc_opt (number x) terms) ~default:0 in
          constant, (number x, already + weight) :: List.remove_assoc (number x) terms
      in
      List.fold_left add (Z.add constant (Z.of_int (sign * k)), terms) atoms
    in
    let constant, terms = side 1 right (Z.zero, []) |> side (-1) left in
    { constant; terms = List.map (fun (x, k) -> x, Z.of_int k) terms }
  in
  let bounds = Array.of_list (List.map bound facts) in
  Hashtbl.length numbers, bounds

let same (a : Order.fact) (b : Order.fact) =
  Term.equal a.left b.left && Term.equal a.right b.right && a.proof = b.proof

(* The same fact may have been learned twice. *)
let merge facts weights =
  let add merged (i, n) =
    let fact = facts.(i) in
    match List.partition (fun (f, _) -> same f fact) merged with
    | [], _ -> (fact, n) :: merged
    | _ -> List.map (fun (f, m) -> if same f fact then f, Z.add m n else f, m) merged
  in
  List.rev (List.fold_left add [] weights)

let derive ~anchors ~positive ~limit facts goal =
  let contra = "contra₀" in
  let facts =
    match goal with
    | None -> facts
    | Some (a, b) -> facts @ [ { Order.left = Term.shift 1 b; right = a; proof = contra } ] in
  let attempt anchors =
    let unknowns, system = bounds anchors facts in
    match Linear.search ~unknowns system with
    | Point _ | Unknown -> None
    | Contradiction weights ->
      Some (certificate ~positive ~limit (merge (Array.of_list facts) weights)) in
  (* A proof for every machine is better than one for this machine. *)
  let found = match attempt [] with Some proof -> Some proof | None -> attempt anchors in
  match goal with
  | None -> found
  | Some (a, b) ->
    let refute proof =
      Printf.sprintf "(Machine.total %s %s (λ h. h) (λ %s. %s))" (Term.show a) (Term.show b) contra proof in
    Option.map refute found
