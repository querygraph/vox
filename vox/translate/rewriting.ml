(* Equations as rules that put one side for the other, until nothing changes.

   A property such as [append a [] = a] is an equation, and AnTT can use it that way in the proof
   of another one. From right to left it would never end. So each rule needs a direction. *)
open Program

type sides = { left : func; right : func; family : string }  (* Two functions, and what compares their results. *)

(* The two sides of a function that only compares them. *)
let sides f =
  let rec find (e : expr) =
    match e.term with
    | Let (p, value, body) ->
      let around (inner : expr) = { inner with term = Let (p, value, inner) } in
      Option.map (fun (a, b, family) -> around a, around b, family) (find body)
    | Primitive { name = "="; family = Some family; args = [ a; b ]; _ } -> Some (a, b, family)
    | Call (name, [ a; b ]) when String.starts_with ~prefix:Equality.prefix name -> Some (a, b, name)
    | _ -> None in
  let side prefix (e : expr) = { f with name = prefix ^ f.name; body = Expression e; output = e.ty; public = false; check = None } in
  match f.body with
  | Expression e when f.rules = [] && f.gate = None ->
    Option.map (fun (a, b, family) -> { left = side "left₀" a; right = side "right₀" b; family }) (find e)
  | _ -> None

(* {1 The direction} *)

(* What an expression looks like to a rule. *)
type tree = Variable of int | Node of string * tree list

exception Opaque

let tree (f : func) =
  let rec walk env (e : expr) =
    let node name args = Node (name, List.map (walk env) args) in
    match e.term with
    | Var slot -> Option.value (List.assoc_opt slot env) ~default:(Variable slot)
    | Let ({ shape = Bind { slot; _ }; _ }, value, body) -> walk ((slot, walk env value) :: env) body
    | Call (name, args) -> node ("call " ^ name) args
    | Make (constructor, args) -> node constructor.tag args
    | Pair args -> node "," args
    | Primitive { name; args; _ } -> node name args
    | Integer n -> Node (Z.to_string n, [])
    | Not -> Node ("not", [])
    | If (a, b, c) -> node "if" [ a; b; c ]
    | Field { base; label; _ } -> node ("." ^ label) [ base ]
    | _ -> raise Opaque in
  match f.body with
  | Expression e -> (match walk [] e with t -> Some t | exception Opaque -> None)
  | Function_cases _ -> None

let rec within t = t :: (match t with Variable _ -> [] | Node (_, parts) -> List.concat_map within parts)
let variables t = List.filter_map (function Variable slot -> Some slot | Node _ -> None) (within t)

let called t =
  let call = function Node (name, _) when String.starts_with ~prefix:"call " name -> Some (String.sub name 5 (String.length name - 5)) | _ -> None in
  List.filter_map call (within t)

(* Does it end to put [b] for [a]? *)
let ends a b =
  let known = variables a in
  called a <> [] && List.for_all (fun slot -> List.mem slot known) (variables b) && not (List.mem a (within b))

type direction = Forward | Backward

let reversed = "← "  (* What AnTT writes before a rule from right to left. *)

let direction { left; right; _ } =
  match tree left, tree right with
  | Some a, Some b -> if ends a b || not (ends b a) then Forward else Backward
  | _ -> Forward

(* {1 Rules from other properties} *)

type role =
  | Plain
  | Swaps  (* It only changes the order, as [add a b = add b a] does. *)
  | Conditional  (* A function from proofs of conditions. Only [search] uses those. *)
  | Lifts  (* It moves a test out of an argument. *)
  | Turned  (* Another way to write what a plain one says, for an attempt of its own. *)

type t = {
  entry : string;
  from : string list;
  into : string list;
  role : role;
  stated : bool;  (* The author stated it as a property. *)
  fill : ((ty * string) list -> string list) option;
      (* What to write for [entry], given values that the property has, with their types. *)
}

let filled values r =
  match r.fill with
  | None -> [ r ]
  | Some fill -> List.map (fun entry -> { r with entry }) (fill values)

let of_role role = List.filter (fun r -> r.role = role)

(* The rule of a property that is proved as [equation], or as [given] with conditions: its text, the
   functions that it is about, and the ones that it brings. *)
let rule ~equation ~given (f : func) =
  let rec outline = function Variable _ -> Variable 0 | Node (name, parts) -> Node (name, List.map outline parts) in
  let make entry a b =
    if ends a b then Some { entry; from = called a; into = called b; role = (if outline a = outline b then Swaps else Plain); stated = true; fill = None } else None in
  match Premises.read f, sides f with
  | Some p, _ ->
    let calls = function Some t -> called t | None -> [] in
    let from = calls (tree p.conclusion) in
    if from = [] then None
    else Some { entry = given; from; into = List.concat_map (fun c -> calls (tree c)) p.conditions; role = Conditional; stated = true; fill = None }
  | None, Some s ->
    (match tree s.left, tree s.right, direction s with
     | Some a, Some b, Forward -> make equation a b
     | Some a, Some b, Backward -> make (reversed ^ equation) b a
     | _ -> None)
  | None, None -> Option.bind (tree f) (fun a -> make equation a (Node ("true", [])))

(* The [rules] that can say something about [f], and about what they bring into it. *)
let relevant ~functions rules (f : func) =
  let calls (f : func) = List.filter_map (fun e -> match e.term with Call (name, _) | Function name -> Some name | _ -> None) (expressions f) in
  let rec reach found = function
    | [] -> found
    | name :: rest when List.mem name found -> reach found rest
    | name :: rest ->
      let more = match List.find_opt (fun (g : func) -> g.name = name) functions with Some g -> calls g | None -> [] in
      reach (name :: found) (more @ rest) in
  let rec grow found =
    let fits, _ = List.partition (fun r -> List.for_all (fun name -> List.mem name found) r.from) rules in
    let more = reach found (List.concat_map (fun r -> r.into) fits) in
    if List.compare_lengths more found = 0 then fits else grow more in
  grow (reach [] (calls f))

(* {1 Rules that nobody has to write} *)

(* Does [f] put two lists together? The answer is the position of the first list. *)
let appends (f : func) =
  let slots = List.map (fun p -> match p.shape with Bind { slot; _ } -> slot | _ -> -1) f.params in
  let var slot (e : expr) = e.term = Var slot in
  let follows first last (cases : case list) =
    match cases with
    | [ { pattern = { shape = Case { constructor = { tag = "[]"; _ }; _ }; _ }; body = nothing; guard = None; _ };
        { pattern = { shape = Case { parts = [ { shape = Bind x; _ }; { shape = Bind rest; _ } ]; _ }; _ }; guard = None;
          body = { term = Make ({ tag = "::"; _ }, [ item; { term = Call (name, args); _ } ]); _ }; _ } ] ->
      let expected = List.map (fun slot -> if slot = first then rest.slot else slot) slots in
      var last nothing && var x.slot item && name = f.name && List.for_all2 var expected args
    | _ -> false in
  match slots, f.inputs, f.body with
  | [ a; b ], [ (Data ("list", _) as one); other ], Expression { term = Match ({ term = Var subject; _ }, cases); _ } when one = other ->
    if subject = a && follows a b cases then Some 0 else if subject = b && follows b a cases then Some 1 else None
  | _ -> None

(* That [l @ [] = l] and [(a @ b) @ c = a @ (b @ c)], for such a function, with their proofs. *)
let append_rules (f : func) =
  let write position =
    let types = Spelling.parameters f.arity in
    let head name = Spelling.instance name types in
    let join a b = Text.app (head f.name) (if position = 0 then [ a; b ] else [ b; a ]) in
    let binder x = Printf.sprintf "(%s : %s)" x (Spelling.ty (List.hd f.inputs)) in
    let implicit = List.map (Printf.sprintf "{%s : Type 0}") types in
    let law name others left right =
      let line first proof = String.concat " " (head name :: first :: others) ^ " = " ^ proof in
      let again = String.concat " " (head name :: "l₀" :: others) in
      String.concat "\n"
        [ Printf.sprintf "%s : %s" name (String.concat " → " (implicit @ List.map binder ("a₀" :: others) @ [ left ^ " ≡ " ^ right ]));
          line "[]" "refl"; line "(x₀ ∷ l₀)" (Printf.sprintf "Prim.simp (%s)" again) ] in
    let nil = "nil₀" ^ f.name and assoc = "assoc₀" ^ f.name in
    let rule entry = { entry; from = [ f.name ]; into = [ f.name ]; role = Plain; stated = false; fill = None } in
    [ rule nil, law nil [] (join "a₀" "[]") "a₀";
      rule assoc, law assoc [ "b₀"; "c₀" ] (join (join "a₀" "b₀") "c₀") (join "a₀" (join "b₀" "c₀")) ] in
  Option.fold ~none:[] ~some:write (appends f)
