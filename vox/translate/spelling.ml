(* How OxCaml types, constructors and constants are spelled in AnTT. *)
open Program

let types = [ "int", "ℤ"; "char", "ℤ"; "bool", "Bool"; "list", "List"; "option", "Option" ]

let constructors =
  [ "[]", "[]"; "::", "◌∷◌"; "Some", "some"; "None", "none"; "false", "false"; "true", "true" ]

(* A caller spells a type of its data library with the name of the library in front. *)
let family name =
  match String.index_opt name '.' with
  | Some dot -> "Provider.Code" ^ String.sub name dot (String.length name - dot)
  | None -> Option.value (List.assoc_opt name types) ~default:name

let rec ty = function
  | Param i -> Text.indexed "A" i
  | Arrow parts -> Text.parens " → " (List.map ty parts)
  | Tuple parts -> Text.parens " × " (List.map ty parts)
  | t when t = string -> "(Machine.Buffer ℤ)"
  | Data ("iarray", args) -> Text.app "Machine.Buffer" (List.map ty args)
  | Data (name, args) -> Text.app (family name) (List.map ty args)
  | Capability _ -> invalid_arg "Spelling.ty"

let make tag args =
  match tag, args with
  | "::", [ head; tail ] -> Printf.sprintf "(%s ∷ %s)" head tail
  | "::", _ -> invalid_arg "Spelling.make"
  | _ -> Text.app (Option.value (List.assoc_opt tag constructors) ~default:tag) args

let parameters arity = List.init arity (Text.indexed "A")

(* A function with all of its type arguments. *)
let instance name types =
  String.concat " " (name :: List.mapi (fun i t -> Printf.sprintf "{%s = %s}" (Text.indexed "A" i) t) types)

let generic f = instance f.name (parameters f.arity)

(* A constant of plain data. It is only kept, compared or chosen, so there is no arithmetic. *)
let integer n =
  let digits = Digits.spell ~zero:"zero₀" ~suc:"suc₀" ~twice:"doubleNat₀" in
  if Z.sign n >= 0 then Text.app "pos₀" [ digits n ] else Text.app "negsuc₀" [ digits (Z.pred (Z.neg n)) ]

(* The answers for less, equal and greater. *)
let comparisons =
  [ "<", "true false false"; "<=", "true true false"; "=", "false true false";
    "<>", "true false true"; ">", "false false true"; ">=", "false true true" ]

let comparison_code = {|abbrev orderNat₀ : Bool → Bool → Bool → ℕ → ℕ → Bool
orderNat₀ _ eq₀ _ zero₀ zero₀ = eq₀
orderNat₀ lt₀ _ _ zero₀ (suc₀ _) = lt₀
orderNat₀ _ _ gt₀ (suc₀ _) zero₀ = gt₀
orderNat₀ lt₀ eq₀ gt₀ (suc₀ x₀) (suc₀ y₀) = orderNat₀ lt₀ eq₀ gt₀ x₀ y₀

abbrev orderInt₀ : Bool → Bool → Bool → ℤ → ℤ → Bool
orderInt₀ lt₀ eq₀ gt₀ (pos₀ x₀) (pos₀ y₀) = orderNat₀ lt₀ eq₀ gt₀ x₀ y₀
orderInt₀ _ _ gt₀ (pos₀ _) (negsuc₀ _) = gt₀
orderInt₀ lt₀ _ _ (negsuc₀ _) (pos₀ _) = lt₀
orderInt₀ lt₀ eq₀ gt₀ (negsuc₀ x₀) (negsuc₀ y₀) = orderNat₀ gt₀ eq₀ lt₀ x₀ y₀|}

let doubling_code = {|abbrev doubleNat₀ : ℕ → ℕ
doubleNat₀ n₀ = n₀ + n₀|}

let subject_code = {|pub data Subject₀ (A : Type 0) : Type 0 where
  pack₀ : A → Subject₀ A|}

(* Definitions that go before generated code which uses them. *)
let support body =
  [ "orderInt₀", comparison_code; "doubleNat₀", doubling_code; "pack₀", subject_code ]
  |> List.filter_map (fun (name, code) -> if Text.contains name body then Some code else None)

let library =
  [ "Bool", [ "Bool"; "false"; "true"; "cond"; "not"; "◌&&◌"; "◌||◌" ];
    "Int", [ "ℤ"; "pos₀"; "negsuc₀" ];
    "Nat", [ "ℕ"; "zero₀"; "suc₀"; "◌+◌" ];
    "List", [ "List"; "[]"; "◌∷◌" ];
    "Option", [ "Option"; "none"; "some"; "none₀"; "some₀" ];
    "Path", [ "refl"; "◌≡◌" ] ]

(* Import exactly the names that the code uses. *)
let imports ?(except = []) body =
  let tokens = Text.tokens body in
  let used name =
    Hashtbl.mem tokens name
    || List.exists (fun op -> name = "◌" ^ op ^ "◌" && Hashtbl.mem tokens op) [ "∷"; "≡"; "+"; "&&"; "||" ] in
  let import name =
    let mark = "₀" in
    if String.ends_with ~suffix:mark name then
      String.sub name 0 (String.length name - String.length mark) ^ " as " ^ name
    else name in
  let line (unit_name, names) =
    match List.filter (fun name -> used name && not (List.mem name except)) names with
    | [] -> None
    | names -> Some (Printf.sprintf "from std.%s use %s" unit_name (String.concat ", " (List.map import names))) in
  String.concat "\n" (List.filter_map line library)
