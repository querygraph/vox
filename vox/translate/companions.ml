(* A property of a tree needs an induction about its list of trees too:

     let same t = all (copy t) = all t

   Here [all] and [copy] go through the list with [all_for_all] and [copy_map]. So the property
   of a list says the same with those instead. That is only a guess, and the two proofs fail
   together if it is wrong. *)
open Program

(* [f] for another type of the block. *)
type t = { ty : ty; func : func }

exception Different

let replace positions x = List.mapi (fun i y -> if List.mem i positions then x else y)

let other_type other = function Data (_, args) -> Data (fst other, args) | ty -> ty

(* The function that does the work of [g] for the type [other] at these [positions], in the block of [g]. *)
let partner block (g : func) positions other =
  let whole = match List.nth g.inputs (List.hd positions) with Data (name, _) -> name | _ -> raise Different in
  let own ty = match ty with Data (name, _) when name = whole -> other_type other ty | ty -> ty in
  let same (h : func) =
    h.arity = g.arity && Splits.structural h = Splits.structural g && h.output = own g.output
    && h.inputs = List.mapi (fun i ty -> if List.mem i positions then own ty else ty) g.inputs in
  match List.find_opt same (block g.name) with Some h -> h | None -> raise Different

(* [f] for the type [other] instead of [whole], its argument at the position [index]. *)
let change ~block ~functions (f : func) index whole other =
  let ty = Data (fst other, snd other) in
  let changed (e : expr) (old : expr) = e.ty <> old.ty in
  let rec expression slots (old : expr) =
    match old.term with
    | Var slot when List.mem slot slots -> { old with ty }
    | Call (name, args) ->
      let now = List.map (expression slots) args in
      (match List.filter (fun i -> changed (List.nth now i) (List.nth args i)) (List.init (List.length args) Fun.id) with
       | [] -> { old with term = Call (name, now) }
       | positions ->
         let g : func = List.find (fun (g : func) -> g.name = name) functions in
         if not (List.mem (Option.value (Splits.structural g) ~default:(-1)) positions) then raise Different;
         let h = partner block g positions other in
         { old with term = Call (h.name, now); ty = (if h.output = g.output then old.ty else other_type other old.ty) })
    | Let (({ shape = Bind { slot; _ }; _ } as p), value, body) ->
      let now = expression slots value in
      if changed now value then
        let body' = expression (slot :: slots) body in
        { old with term = Let ({ p with pattern_type = ty }, now, body'); ty = body'.ty }
      else { old with term = Let (p, now, expression slots body) }
    | _ ->
      let step child =
        let now = expression slots child in
        if changed now child then raise Different else now in
      map_children step old in
  match f.body, List.nth_opt f.params index with
  | Expression e, Some ({ shape = Bind { slot; _ }; _ } as p) ->
    let body = expression [ slot ] e in
    if body.ty <> bool then raise Different;
    { ty; func = { f with name = String.concat Text.inner_dot [ f.name; fst other ]; body = Expression body;
                          inputs = replace [ index ] ty f.inputs; params = replace [ index ] { p with pattern_type = ty } f.params } }
  | _ -> raise Different

(* One for each other type that needs [whole], where there is one. *)
let find ~types ~block ~functions f index =
  match List.nth f.inputs index with
  | Data (name, args) as whole ->
    let other (d : data) = d.data_name <> name && d.data_arity = List.length args in
    let try_ (d : data) = match change ~block ~functions f index whole (d.data_name, args) with c -> Some c | exception Different -> None in
    List.filter_map try_ (List.filter other (types name))
  | _ -> []
