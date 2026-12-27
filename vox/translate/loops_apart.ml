(* A loop inside another expression becomes a function of its own.

   In [String.length (String.map upper s)] the array that the loop makes is used on the spot. Vox
   proves things about a loop as the whole body of a function, and other functions can use what
   that one makes, see [makes]. So the loop moves to a function next to its own, which takes the
   variables that the loop uses. It runs at the same place and with the same values as before.

   Each element has to be safe for every value of these variables. What a test around the loop
   says about them isn't known there. *)
open Program

(* Only a variable with a value can be passed on. *)
let movable (_, ty) = match ty with Arrow _ | Capability _ -> false | _ -> true

(* The names of the variables in a function, by slot. *)
let names (f : func) =
  let patterns = f.params @ List.map (fun c -> c.pattern) (all_cases f) @ List.concat_map bound (expressions f) in
  List.filter_map (fun p -> match p.shape with Bind { slot; name } -> Some (slot, name) | _ -> None) (List.concat_map inside patterns)

let declarations all =
  let taken = ref (List.map (fun (f : func) -> f.name) (functions all)) in
  let rec fresh base n =
    let name = if n = 1 then base else base ^ string_of_int n in
    if List.mem name !taken then fresh base (n + 1) else (taken := name :: !taken; name) in
  let apart (f : func) =
    let moved = ref [] and names = names f in
    let move (e : expr) outside =
      let outer = Option.value f.inside ~default:f.name in
      let name = fresh (outer ^ "_loop") 1 in
      let param i (slot, ty) = { shape = Bind { slot = i; name = List.assoc slot names }; pattern_type = ty; pattern_span = e.span } in
      let body = Expression (Callbacks.relative (List.map fst outside) e) in
      let own =
        { f with name; body; span = e.span; recursive = false; inputs = List.map snd outside; output = e.ty;
                 params = List.mapi param outside; optional = List.map (fun _ -> None) outside; labels = None; entry = false;
                 check = None; law = None; rules = []; public = false; inside = Some outer; reach = Private; gate = None; sites = [] } in
      moved := Callbacks.renumbered own :: !moved;
      { e with term = Call (name, List.map (fun (slot, ty) -> { e with term = Var slot; ty }) outside) } in
    (* The loops inside of a loop move first, so what moves has only calls inside. *)
    let rec inner (e : expr) =
      let e = map_children inner e in
      let outside = Callbacks.captured e in
      match e.term with
      | Traverse { operation = Tabulate | Fill { ranges = None; _ }; _ } when List.for_all movable outside -> move e outside
      | _ -> e in
    let whole (e : expr) = match e.term with Traverse _ -> map_children inner e | _ -> inner e in
    let body = match f.body with Expression e -> Expression (whole e) | body -> map_body inner body in
    List.rev_map (fun f -> Function_def f) !moved @ [ Function_def { f with body } ] in
  List.concat_map (function Function_def f -> apart f | d -> [ d ]) all
