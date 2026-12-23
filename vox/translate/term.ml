type t = { base : string; steps : string; parts : (op * t * t) option }
and op = Plus | Minus

let origin = "(pos₀ zero₀)"
let one = Text.app "suc_ℤ" [ origin ]
let atom base = { base; steps = ""; parts = None }
let zero = atom origin

let offset t = String.fold_left (fun n step -> if step = '+' then n + 1 else n - 1) 0 t.steps

let steps n = String.make (abs n) (if n >= 0 then '+' else '-')
let extend more t = { t with steps = t.steps ^ more }
let shift n = extend (steps n)
let keep n t = { t with steps = String.sub t.steps 0 n }

let equal a b = String.equal a.steps b.steps && String.equal a.base b.base

let show t =
  let step term c = Text.app (if c = '+' then "suc_ℤ" else "pred_ℤ") [ term ] in
  String.fold_left step t.base t.steps

let combine op a b =
  let name = match op with Plus -> "Machine.plus" | Minus -> "Machine.minus" in
  { (atom (Text.app name [ show a; show b ])) with parts = Some (op, a, b) }

let linear t =
  let rec visit weight t (constant, atoms) =
    let constant = constant + (weight * offset t) in
    match t.parts with
    | Some (op, a, b) ->
      let right = match op with Plus -> weight | Minus -> -weight in
      visit weight a (constant, atoms) |> visit right b
    | None when String.equal t.base origin -> constant, atoms
    | None -> constant, (t.base, weight) :: atoms
  in
  let constant, atoms = visit 1 t (0, []) in
  constant, List.rev atoms
