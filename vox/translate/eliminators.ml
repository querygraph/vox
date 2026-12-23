(* The AnTT definitions that a match on a declared type needs, and those for the fields of a
   record. Options and tuples have theirs in the library. *)
open Program

let option = function Data ("option", _) -> true | _ -> false

let test ty tag = if option ty then "Choice.is" ^ tag else "is₀" ^ tag
let suffix = function Data ("option", _) -> invalid_arg "Eliminators.suffix" | Data (name, _) -> name | _ -> invalid_arg "Eliminators.suffix"

(* The program that follows the constructor of a value. *)
let branch ~checked = function
  | Data ("option", _) -> if checked then "Checked.optional" else "Choice.branch"
  | ty -> "branch₀" ^ suffix ty

(* A proof by cases on a value. Each case gets the parts, and an equation. *)
let cases = function Data ("option", _) -> "Choice.cases" | ty -> "cases₀" ^ suffix ty

(* Use such an equation to follow a match in a goal. *)
let enter ty tag =
  if not (option ty) then "enter₀" ^ tag else if tag = "None" then "Choice.missing" else "Choice.present"

let lines = String.concat "\n"
let arrows = String.concat " → "
let names letter items = List.mapi (fun i _ -> Text.indexed letter i) items

(* What to do for each constructor, as a function of its parts. *)
let arms d result = List.map (fun v -> match v.fields with [] -> result | fields -> Printf.sprintf "(%s)" (arrows (List.map Spelling.ty fields @ [ result ]))) d.variants
let applied name fields = String.concat " " (name :: names "x" fields)

let tests d =
  let test tag = test (Data (d.data_name, [])) tag in
  let test v =
    let row other =
      let pattern = Text.app other.variant (List.map (fun _ -> "_") other.fields) in
      Printf.sprintf "%s %s = %b" (test v.variant) pattern (v == other) in
    lines (Printf.sprintf "abbrev pub %s : %s → Bool" (test v.variant) d.data_name :: List.map row d.variants) in
  List.map test d.variants

(* One equation for each constructor. *)
let rows d head result =
  let row i v =
    let used j _ = if i = j then Text.indexed "p" i else "_" in
    let pattern = Text.app v.variant (names "x" v.fields) in
    Printf.sprintf "%s %s %s = %s" head pattern (String.concat " " (List.mapi used d.variants)) (result i v) in
  List.mapi row d.variants

let split d =
  let premise v =
    let binders = List.map2 (fun x ty -> Printf.sprintf "(%s : %s) → " x (Spelling.ty ty)) (names "y" v.fields) v.fields in
    Printf.sprintf "(%sx₀ ≡ %s → A)" (String.concat "" binders) (Text.app v.variant (names "y" v.fields)) in
  let name = "cases₀" ^ d.data_name in
  let head = Printf.sprintf "pub %s : {A : Type 0} → (x₀ : %s) → %s → A" name d.data_name (arrows (List.map premise d.variants)) in
  lines (head :: rows d name (fun i v -> applied (Text.indexed "p" i) v.fields ^ " refl"))

let eliminate d =
  let name = "match₀" ^ d.data_name in
  let head = Printf.sprintf "abbrev pub %s : {A : Type 1} → %s → A" name (arrows (d.data_name :: arms d "A")) in
  lines (head :: rows d name (fun i v -> applied (Text.indexed "p" i) v.fields))

(* Match on [x₀] after the rest of the program is known. *)
let postponed d ~run =
  let arm i v =
    let call = Text.app (Text.indexed "p" i) (names "y" v.fields) in
    match v.fields with [] -> run call | fields -> Printf.sprintf "(λ %s. %s)" (String.concat " " (names "y" fields)) (run call) in
  String.concat " " (("match₀" ^ d.data_name) :: "x₀" :: List.mapi arm d.variants)

let program ~checked d =
  let name = "branch₀" ^ d.data_name in
  let head = String.concat " " (name :: "x₀" :: names "p" d.variants) in
  let ty result = Printf.sprintf "{A : Type 0} → %s → %s" (arrows (d.data_name :: arms d result)) result in
  if not checked then
    [ Printf.sprintf "abbrev pub %s : %s\n%s k₀ = %s" name (ty "Machine.Calc A") head (postponed d ~run:(fun call -> Printf.sprintf "(%s k₀)" call)) ]
  else begin
    let body = Printf.sprintf "(λ k₀. %s)" (postponed d ~run:(fun call -> Printf.sprintf "(%s.0 k₀)" call)) in
    let real = "real₀" ^ d.data_name in
    let premises = List.map2 (Printf.sprintf "(%s : %s)") (names "p" d.variants) (arms d "Checked.Program A") in
    let law = Printf.sprintf "pub %s : {A : Type 0} → (x₀ : %s) → %s → Checked.Real %s" real d.data_name (arrows premises) body in
    [ lines (law :: rows d real (fun i v -> Text.app (Text.indexed "p" i) (names "x" v.fields) ^ ".1"));
      Printf.sprintf "abbrev pub %s : %s\n%s = (%s, %s)" name (ty "Checked.Program A") head body
        (String.concat " " (real :: "x₀" :: names "p" d.variants)) ]
  end

let entries d =
  let results = names "p" d.variants in
  let implicit name ty = Printf.sprintf "{%s : %s} → " name ty in
  let motive = Printf.sprintf "(λ x₀. match₀%s x₀ %s)" d.data_name (String.concat " " results) in
  let entry i v =
    let name = "enter₀" ^ v.variant and result = List.nth results i in
    let parts = String.concat "" (List.map2 implicit (names "y" v.fields) (List.map Spelling.ty v.fields)) in
    let given = String.concat "" (List.map2 implicit results (arms d "Type 0")) in
    let value = Text.app v.variant (names "y" v.fields) in
    let head = Printf.sprintf "pub %s : %s%s%sx₀ ≡ %s → %s → match₀%s x₀ %s" name (implicit "x₀" d.data_name) parts given value
        (String.concat " " (result :: names "y" v.fields)) d.data_name (String.concat " " results) in
    let bound = String.concat " " (List.map (fun x -> Printf.sprintf "{%s = %s}" x x) results) in
    lines [ head; Printf.sprintf "%s %s e₀ h₀ = Machine.along %s e₀ h₀" name bound motive ] in
  List.mapi entry d.variants

let fits layouts d =
  let name = "fits₀" ^ d.data_name in
  let row v =
    let part x ty = Option.map (fun c -> String.concat " " [ c; "low₀"; "high₀"; x ]) (Layouts.validity layouts ty) in
    let parts = List.filter_map Fun.id (List.map2 part (names "x" v.fields) v.fields) in
    let pattern = Text.app v.variant (names "x" v.fields) in
    Printf.sprintf "%s low₀ high₀ %s = %s" name pattern (if parts = [] then "Unit {0}" else String.concat " × " parts) in
  lines (Printf.sprintf "abbrev pub %s : ℤ → ℤ → %s → Type 0" name d.data_name :: List.map row d.variants)

let getters d =
  let ty = Data (d.data_name, []) in
  let getter fields tag i field =
    let name = Layouts.projection ty i in
    let parameters = List.mapi (fun j _ -> if i = j then "v₀" else "_") fields in
    Printf.sprintf "abbrev pub %s : %s → %s\n%s (%s) = v₀" name d.data_name (Spelling.ty field) name (String.concat " " (tag :: parameters)) in
  List.concat_map (fun v -> List.mapi (getter v.fields v.variant) v.fields) d.variants

let record_fits layouts d =
  let name = "fits₀" ^ d.data_name and ty = Data (d.data_name, []) in
  let part i field = Option.map (fun c -> Printf.sprintf "%s low₀ high₀ (%s row₀)" c (Layouts.projection ty i)) (Layouts.validity layouts field) in
  let parts = List.concat_map (fun v -> List.filter_map Fun.id (List.mapi part v.fields)) d.variants in
  Printf.sprintf "abbrev pub %s : ℤ → ℤ → %s → Type 0\n%s low₀ high₀ row₀ = %s" name d.data_name name (String.concat " × " parts)

let definitions ~checked layouts functions =
  let add found d = if List.memq d found then found else found @ [ d ] in
  let used = List.fold_left add [] (List.concat_map (Layouts.used layouts) functions) in
  let define d =
    let bounded = Layouts.condition layouts (Data (d.data_name, [])) <> None in
    if d.record <> None then getters d @ if bounded then [ record_fits layouts d ] else []
    else
      tests d @ [ split d; eliminate d ] @ program ~checked d @ entries d
      @ if bounded then [ fits layouts d ] else [] in
  List.concat_map define used
