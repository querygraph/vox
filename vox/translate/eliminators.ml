(* The AnTT definitions that a match on a declared type needs, and those for the fields of a
   record. Options and tuples have theirs in the library. *)
open Program

let option = function Data ("option", _) -> true | _ -> false

(* The constructors of a list need a name that can be a part of another one. *)
let word = function "[]" -> "nil" | "::" -> "cons" | tag -> tag
let construct tag parts = match tag with "[]" | "::" -> Spelling.make tag parts | _ -> Text.app tag parts

let test ty tag = if option ty then "Choice.is" ^ tag else "is₀" ^ word tag
let suffix = function Data ("option", _) -> invalid_arg "Eliminators.suffix" | Data (name, _) -> name | _ -> invalid_arg "Eliminators.suffix"

(* The program that follows the constructor of a value. *)
let branch ~checked = function
  | Data ("option", _) -> if checked then "Checked.optional" else "Choice.branch"
  | ty -> "branch₀" ^ suffix ty

(* The same for a program with fewer and with more steps. *)
let grown = function Data ("option", _) -> "Steps.optional" | ty -> "grown₀" ^ suffix ty

(* A proof by cases on a value. Each case gets the parts, and an equation. *)
let cases = function Data ("option", _) -> "Choice.cases" | ty -> "cases₀" ^ suffix ty

(* Use such an equation to follow a match in a goal. *)
let enter ty tag =
  if not (option ty) then "enter₀" ^ word tag else if tag = "None" then "Choice.missing" else "Choice.present"

let lines = String.concat "\n"
let arrows = String.concat " → "
let names letter items = List.mapi (fun i _ -> Text.indexed letter i) items

(* What to do for each constructor, as a function of its parts. *)
let arms d result = List.map (fun v -> match v.fields with [] -> result | fields -> Printf.sprintf "(%s)" (arrows (List.map Spelling.ty fields @ [ result ]))) d.variants

let general = Layouts.general
let spelled d = Spelling.ty (general d)
let given d = if d.data_arity = 0 then "" else Printf.sprintf "{%s : Type 0} → " (String.concat " " (Spelling.parameters d.data_arity))

(* The parts don't always say what the types are, so a constructor is given them. *)
let make tag = "make₀" ^ word tag

let makers d =
  let types = Spelling.parameters d.data_arity in
  let maker v =
    let blank = List.map (fun _ -> "_") types and parts = names "x" v.fields in
    Printf.sprintf "abbrev pub %s : (%s : Type 0) → %s\n%s = %s" (make v.variant) (String.concat " " types)
      (arrows (List.map Spelling.ty v.fields @ [ spelled d ])) (String.concat " " (make v.variant :: blank @ parts))
      (construct v.variant parts) in
  if types = [] then [] else List.map maker d.variants

let applied name fields = String.concat " " (name :: names "x" fields)

let tests d =
  let test tag = test (general d) tag in
  let test v =
    let row other =
      let pattern = construct other.variant (List.map (fun _ -> "_") other.fields) in
      Printf.sprintf "%s %s = %b" (test v.variant) pattern (v == other) in
    lines (Printf.sprintf "abbrev pub %s : %s%s → Bool" (test v.variant) (given d) (spelled d) :: List.map row d.variants) in
  List.map test d.variants

(* One equation for each constructor. *)
let rows d head result =
  let row i v =
    let used j _ = if i = j then Text.indexed "p" i else "_" in
    let pattern = construct v.variant (names "x" v.fields) in
    Printf.sprintf "%s %s %s = %s" head pattern (String.concat " " (List.mapi used d.variants)) (result i v) in
  List.mapi row d.variants

let split d =
  let premise v =
    let binders = List.map2 (fun x ty -> Printf.sprintf "(%s : %s) → " x (Spelling.ty ty)) (names "y" v.fields) v.fields in
    Printf.sprintf "(%sx₀ ≡ %s → R₀)" (String.concat "" binders) (construct v.variant (names "y" v.fields)) in
  let name = "cases₀" ^ d.data_name in
  let head = Printf.sprintf "pub %s : %s{R₀ : Type 0} → (x₀ : %s) → %s → R₀" name (given d) (spelled d) (arrows (List.map premise d.variants)) in
  lines (head :: rows d name (fun i v -> applied (Text.indexed "p" i) v.fields ^ " refl"))

let eliminate d =
  let name = "match₀" ^ d.data_name in
  let head = Printf.sprintf "abbrev pub %s : %s{R₀ : Type 1} → %s → R₀" name (given d) (arrows (spelled d :: arms d "R₀")) in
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
  let ty result = Printf.sprintf "%s{R₀ : Type 0} → %s → %s" (given d) (arrows (spelled d :: arms d result)) result in
  if not checked then
    [ Printf.sprintf "abbrev pub %s : %s\n%s k₀ = %s" name (ty "Machine.Calc R₀") head (postponed d ~run:(fun call -> Printf.sprintf "(%s k₀)" call)) ]
  else begin
    let body = Printf.sprintf "(λ k₀. %s)" (postponed d ~run:(fun call -> Printf.sprintf "(%s.0 k₀)" call)) in
    let real = "real₀" ^ d.data_name in
    let premises = List.map2 (Printf.sprintf "(%s : %s)") (names "p" d.variants) (arms d "Checked.Program R₀") in
    let law = Printf.sprintf "pub %s : %s{R₀ : Type 0} → (x₀ : %s) → %s → Checked.Real %s" real (given d) (spelled d) (arrows premises) body in
    [ lines (law :: rows d real (fun i v -> Text.app (Text.indexed "p" i) (names "x" v.fields) ^ ".1"));
      Printf.sprintf "abbrev pub %s : %s\n%s = (%s, %s)" name (ty "Checked.Program R₀") head body
        (String.concat " " (real :: "x₀" :: names "p" d.variants)) ]
  end

(* A match in a function that counts its steps. *)
let growing d =
  let name = "grown₀" ^ d.data_name and under = "under₀" ^ d.data_name and branch = "branch₀" ^ d.data_name in
  let results = names "p" d.variants in
  let one part v p =
    match v.fields with
    | [] -> p ^ part
    | fields -> let ys = String.concat " " (names "y" fields) in Printf.sprintf "(λ %s. (%s %s)%s)" ys p ys part in
  let run part = String.concat " " (branch :: "x₀" :: List.map2 (one part) d.variants results) in
  let premises = List.map2 (Printf.sprintf "(%s : %s)") results (arms d "Steps.Grown R₀") in
  let head = String.concat " " (name :: "x₀" :: results) in
  [ lines (Printf.sprintf "pub %s : %s{R₀ : Type 0} → (x₀ : %s) → %s → Steps.Under (%s) (%s)" under (given d) (spelled d) (arrows premises) (run ".0") (run ".1.0")
           :: rows d under (fun i v -> Text.app (Text.indexed "p" i) (names "x" v.fields) ^ ".1.1"));
    Printf.sprintf "abbrev pub %s : %s{R₀ : Type 0} → %s → Steps.Grown R₀\n%s = (%s, (%s, %s))" name (given d) (arrows (spelled d :: arms d "Steps.Grown R₀")) head
      (run ".0") (run ".1.0") (String.concat " " (under :: "x₀" :: results)) ]

let entries d =  let results = names "p" d.variants in
  let implicit name ty = Printf.sprintf "{%s : %s} → " name ty in
  let motive = Printf.sprintf "(λ x₀. match₀%s x₀ %s)" d.data_name (String.concat " " results) in
  let entry i v =
    let name = "enter₀" ^ word v.variant and result = List.nth results i in
    let parts = String.concat "" (List.map2 implicit (names "y" v.fields) (List.map Spelling.ty v.fields)) in
    let arms = String.concat "" (List.map2 implicit results (arms d "Type 0")) in
    let value = construct v.variant (names "y" v.fields) in
    let head = Printf.sprintf "pub %s : %s%s%s%sx₀ ≡ %s → %s → match₀%s x₀ %s" name (given d) (implicit "x₀" (spelled d)) parts arms value
        (String.concat " " (result :: names "y" v.fields)) d.data_name (String.concat " " results) in
    let bound = String.concat " " (List.map (fun x -> Printf.sprintf "{%s = %s}" x x) results) in
    lines [ head; Printf.sprintf "%s %s e₀ h₀ = Machine.along %s e₀ h₀" name bound motive ] in
  List.mapi entry d.variants

(* The condition on a value takes one for each parameter. *)
let condition d =
  let name = "fits₀" ^ d.data_name and conditions = List.init d.data_arity Layouts.parameter in
  let given_for i _ = Printf.sprintf "(ℤ → ℤ → %s → Type 0) → " (Spelling.ty (Param i)) in
  let premises = String.concat "" (List.mapi given_for conditions) in
  Printf.sprintf "pub %s : %s%sℤ → ℤ → %s → Type 0" name (given d) premises (spelled d),
  String.concat " " ((name :: conditions) @ [ "low₀"; "high₀" ])

let part_fits layouts field x =
  Option.map (fun c -> String.concat " " [ c; "low₀"; "high₀"; x ]) (Layouts.validity ~generic:true layouts field)

let fits layouts d =
  let signature, left = condition d in
  let row v =
    let parts = List.filter_map Fun.id (List.map2 (part_fits layouts) v.fields (names "x" v.fields)) in
    let pattern = construct v.variant (names "x" v.fields) in
    Printf.sprintf "%s %s = %s" left pattern (if parts = [] then "Unit {0}" else String.concat " × " parts) in
  lines (signature :: List.map row d.variants)

(* A value that contains others of its type has a depth, and they have a smaller one. *)
let depth d = "depth₀" ^ d.data_name
let closer tag i = Text.indexed ("closer₀" ^ word tag) i

let depths block =
  let inner v x =
    let part i t = Option.map (fun d -> i, Text.app (depth d) [ Text.indexed x i ]) (Layouts.member block t) in
    List.filter_map Fun.id (List.mapi part v.fields) in
  let rec both = function [] -> "zero₀" | [ (_, n) ] -> n | (_, n) :: rest -> Printf.sprintf "(Recursion.both %s %s)" n (both rest) in
  let row d v =
    let depths = inner v "x" in
    Printf.sprintf "%s %s = %s" (depth d) (construct v.variant (names "x" v.fields))
      (if depths = [] then "zero₀" else Text.app "suc₀" [ both depths ]) in
  let define d = lines (Printf.sprintf "pub %s : %s%s → ℕ" (depth d) (given d) (spelled d) :: List.map (row d) d.variants) in
  let rule d v (i, _) =
    let number d text = Printf.sprintf "(pos₀ (%s %s))" (depth d) text in
    let part = Option.get (Layouts.member block (List.nth v.fields i)) in
    let implicit x t = Printf.sprintf "{%s : %s} → " x (Spelling.ty t) in
    let rec path = function
      | [ _ ] | [] -> None
      | (j, n) :: rest when i = j -> Some (Printf.sprintf "(Recursion.first %s %s)" n (both rest))
      | (_, n) :: rest ->
        let second = Printf.sprintf "(Recursion.second %s %s)" n (both rest) in
        Some (match path rest with None -> second | Some inner -> Text.app "Machine.before" [ inner; second ]) in
    let head =
      Printf.sprintf "pub %s : %s%s%sx₀ ≡ %s → Machine.Le (suc_ℤ %s) %s" (closer v.variant i) (given d) (implicit "x₀" (general d))
        (String.concat "" (List.map2 implicit (names "y" v.fields) v.fields)) (construct v.variant (names "y" v.fields))
        (number part (Text.indexed "y" i)) (number d "x₀") in
    let whole = Printf.sprintf "(Machine.reverse (ap₀ (λ v₀. %s) e₀))" (number d "v₀") in
    let known = String.concat "" (List.map (fun (j, _) -> let y = Text.indexed "y" j in Printf.sprintf " {%s = %s}" y y) (inner v "y")) in
    match path (inner v "y") with
    | None -> Printf.sprintf "%s\n%s e₀ = %s" head (closer v.variant i) whole
    | Some path -> Printf.sprintf "%s\n%s%s e₀ = Machine.before (Machine.raise %s) %s" head (closer v.variant i) known path whole in
  Blocks.write ~abbreviated:true (List.map define block)
  :: List.concat_map (fun d -> List.concat_map (fun v -> List.map (rule d v) (inner v "y")) d.variants) block

let getters d =
  let getter fields tag i field =
    let name = Layouts.projection (general d) i in
    let parameters = List.mapi (fun j _ -> if i = j then "v₀" else "_") fields in
    Printf.sprintf "abbrev pub %s : %s%s → %s\n%s (%s) = v₀" name (given d) (spelled d) (Spelling.ty field) name (String.concat " " (tag :: parameters)) in
  List.concat_map (fun v -> List.mapi (getter v.fields v.variant) v.fields) d.variants

let record_fits layouts d =
  let signature, left = condition d in
  let part i field = part_fits layouts field (Printf.sprintf "(%s row₀)" (Layouts.projection (general d) i)) in
  let parts = List.concat_map (fun v -> List.filter_map Fun.id (List.mapi part v.fields)) d.variants in
  Printf.sprintf "%s\n%s row₀ = %s" signature left (String.concat " × " parts)

(* Every value satisfies the condition if it has no integers, because then the parameters have none. *)
let always layouts d =
  let conditions = List.init d.data_arity Layouts.parameter and proofs = List.init d.data_arity (Text.indexed "h") in
  let implicit i p = Printf.sprintf "{%s : ℤ → ℤ → %s → Type 0} → " p (Spelling.ty (Param i)) in
  let premise i p = Printf.sprintf "((lo₀ hi₀ : ℤ) (x₀ : %s) → %s lo₀ hi₀ x₀) → " (Spelling.ty (Param i)) p in
  let name = "always₀" ^ d.data_name in
  let condition = String.concat " " (("fits₀" ^ d.data_name) :: conditions) in
  let signature =
    Printf.sprintf "pub %s : %s%s%s(lo₀ hi₀ : ℤ) (x₀ : %s) → %s lo₀ hi₀ x₀" name (given d)
      (String.concat "" (List.mapi implicit conditions)) (String.concat "" (List.mapi premise conditions)) (spelled d) condition in
  let rec proof field x =
    match field with
    | Param i -> Text.app (List.nth proofs i) [ "low₀"; "high₀"; x ]
    | field -> Text.app (inside field) [ "low₀"; "high₀"; x ]
  and inside = function Param i -> List.nth proofs i | field -> Layouts.always_from inside field in
  let row v =
    let part field x = if Layouts.covered layouts field then Some (proof field x) else None in
    let parts = List.filter_map Fun.id (List.map2 part v.fields (names "x" v.fields)) in
    let result = match parts with [] -> "tt" | [ part ] -> part | parts -> Text.product parts in
    Printf.sprintf "%s %s low₀ high₀ %s = %s" name (String.concat " " proofs) (construct v.variant (names "x" v.fields)) result in
  lines (signature :: List.map row d.variants)

let blocks layouts functions =
  let add found block = if List.memq (List.hd block) (List.concat found) then found else found @ [ block ] in
  List.fold_left add [] (List.concat_map (Layouts.used layouts) functions)

(* What [Grown] needs to follow a match. *)
let growth layouts functions =
  List.concat_map growing (List.filter (fun d -> d.record = None) (List.concat (blocks layouts functions)))

let definitions ~checked ~recursive layouts functions =
  let define block =
    let first = general (List.hd block) in
    let covered = Layouts.covered layouts first in
    let free = Layouts.condition layouts first = None in
    let condition d = if d.record = None then fits layouts d else record_fits layouts d in
    let each d =
      makers d @ if d.record <> None then getters d else tests d @ [ split d; eliminate d ] @ program ~checked d @ entries d in
    List.concat_map each block
    @ (if covered then [ Blocks.write ~abbreviated:true (List.map condition block) ] else [])
    @ (if recursive && Layouts.recursive layouts first then depths block else [])
    @ if covered && free then [ Blocks.write (List.map (always layouts) block) ] else [] in
  List.concat_map define (blocks layouts functions)
