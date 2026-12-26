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

(* Add one signed atom to a normal sum. Cancel it with its opposite if there is one. [merge]
   adds up two constants, so that a multiple of one doesn't repeat it. *)
let collect ?merge ((x, sign) as atom) tail =
  let pass other (rest, proof) = other :: rest, Text.App ("Linear.pass", [ show (signed other); proof ]) in
  let rec cancel = function
    | [] -> None
    | other :: rest when other = (x, -sign) ->
      let rule = if sign = 1 then "Linear.cancel" else "Linear.cancelNeg" in
      Some (rest, Text.App (rule, [ Word x; spell rest ]))
    | other :: rest -> Option.map (pass other) (cancel rest)
  in
  let rec constant merge = function
    | [] -> None
    | ((y, _) as other) :: rest when Digits.is_literal y ->
      let total, proof = merge atom other in
      let given = [ show (signed atom); show (signed other); spell rest; proof ] in
      if Z.sign total = 0 then Some (rest, Text.App ("Linear.vanish", given))
      else Some ((Digits.name (Z.abs total), Z.sign total) :: rest, Text.App ("Linear.merge", given))
    | other :: rest -> Option.map (pass other) (constant merge rest) in
  if x = Term.origin then tail, Text.App ("Linear.skip", [ spell tail ])
  else
    match cancel tail with
    | Some found -> found
    | None ->
      match Option.bind merge (fun merge -> if Digits.is_literal x then constant merge tail else None) with
      | Some found -> found
      | None -> atom :: tail, Text.App ("Linear.keep", [ show (signed atom); spell tail ])

(* Bring a sum to normal form in front of [tail], with a proof that it has the same value. *)
let rec normal ?merge e tail =
  match e with
  | Atom x -> collect ?merge (x, 1) tail
  | Neg (Atom x) -> collect ?merge (x, -1) tail
  | Add (a, b) ->
    let middle, right = normal ?merge b tail in
    let result, left = normal ?merge a middle in
    result, Text.App ("Linear.push", [ right; left ])
  | Neg (Neg e) ->
    let result, proof = normal ?merge e tail in
    result, Text.App ("Linear.twiceNeg", [ proof ])
  | Neg (Add (a, b)) ->
    let result, proof = normal ?merge (Add (Neg a, Neg b)) tail in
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

(* A sum repeats a name that doesn't cancel. This is how often the most frequent one occurs. *)
let copies atoms =
  let rec longest most run = function
    | x :: (y :: _ as rest) when x = y -> longest most (run + 1) rest
    | _ :: rest -> longest (max most run) 1 rest
    | [] -> most in
  longest 0 1 (List.sort compare atoms)

(* Use the two leading bits of each multiplier directly, then double and add one bit at a
   time. Opposite terms cancel before each doubling, and the proof so far gets a name. So a
   multiplier of 2^k needs k sums instead of 2^k copies. *)
let weighted ~merge ~limit weights =
  let bits n = if n = 0 then 0 else Z.numbits (Z.of_int n) in
  let high = max 0 (bits (List.fold_left (fun m (_, n) -> max m n) 0 weights) - 2) in
  let repeated = List.concat_map (fun (f, n) -> List.init (n lsr high) (fun _ -> f)) weights in
  let merge = if high > 0 then Some merge else None in
  let rec doubled bit (total, bound) lets =
    let atoms, proof = normal ?merge total [] in
    let most = copies atoms in
    if most > limit then raise (Large (Z.of_int most));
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

let certificate ~positive ~merge ~limit weights =
  let largest = List.fold_left (fun m (_, n) -> Z.max m n) Z.zero weights in
  if Z.numbits largest > 62 then raise (Large largest);
  (* A small multiplier can't repeat much, and a sum may cancel most of a large one. *)
  let limit = if Z.leq largest (Z.of_int limit) then max_int else limit in
  let lets, bound, proof, atoms = weighted ~merge ~limit (List.map (fun (f, n) -> f, Z.to_int n) weights) in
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

let same (a : Order.fact) (b : Order.fact) =
  Term.equal a.left b.left && Term.equal a.right b.right && a.proof = b.proof

(* The same fact may have been learned twice. *)
let unite facts weights =
  let add merged (i, n) =
    let fact = facts.(i) in
    match List.partition (fun (f, _) -> same f fact) merged with
    | [], _ -> (fact, n) :: merged
    | _ -> List.map (fun (f, m) -> if same f fact then f, Z.add m n else f, m) merged
  in
  List.rev (List.fold_left add [] weights)

let derive ~anchors ~assume ~limit facts goal =
  (* A sum of constants is another one, which a later step can meet again. *)
  let values = ref ((Term.one, Z.one) :: anchors) in
  let positive atoms = Digits.positive ~anchors:!values ~assume atoms in
  let merge x y =
    let total, proof = Digits.sum ~anchors:!values x y in
    values := (Digits.name (Z.abs total), Z.abs total) :: !values;
    total, proof in
  let contra = "contra₀" in
  let facts =
    match goal with
    | None -> facts
    | Some (a, b) -> facts @ [ { Order.left = Term.shift 1 b; right = a; proof = contra } ] in
  let attempt anchors =
    let { System.names; bounds } = System.make anchors facts in
    match Linear.solve ~unknowns:(List.length names) bounds with
    | Ok values -> Error (Witness.make ~anchors names values)
    | Error weights -> Ok (certificate ~positive ~merge ~limit (unite (Array.of_list facts) weights)) in
  (* A proof for every machine is better than one for this machine. *)
  let found = match attempt [] with Ok proof -> Ok proof | Error _ -> attempt anchors in
  match goal with
  | None -> found
  | Some (a, b) ->
    let refute proof =
      Printf.sprintf "(Machine.total %s %s (λ h. h) (λ %s. %s))" (Term.show a) (Term.show b) contra proof in
    Result.map refute found

let search ~anchors ~assume ~limit : Order.search =
  { anchors; solve = (fun facts goal -> derive ~anchors:(anchors ()) ~assume ~limit facts goal) }
