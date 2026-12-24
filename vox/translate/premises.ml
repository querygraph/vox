(* Properties with a condition, such as [if sorted l then sorted (insert x l) else true].

   As one Boolean such a property is hard to use. AnTT gets a function from proofs of the
   conditions to a proof of the conclusion, and [search] can apply it like any other lemma:

     given₀keeps : (p₀ : size) → (p₁ : List size) → if₀keeps p₀ p₁ ≡ true → then₀keeps p₀ p₁ ≡ true *)
open Program

(* A condition with [&&] gives one premise for each part. *)
type shape = One | Both of shape * shape

(* How the author wrote it: [if a then b else true] or [not a || b]. *)
type step = { word : string; shape : shape }

type t = { conditions : func list; conclusion : func; steps : step list }

let read (f : func) =
  let truth (e : expr) = match e.term with Make ({ family = "bool"; tag = "true" }, []) -> true | _ -> false in
  let rec parts (e : expr) = match e.term with
    | Primitive { name = "&&"; args = [ a; b ]; _ } ->
      let first, a = parts a and second, b = parts b in
      Both (first, second), a @ b
    | _ -> One, [ e ] in
  (* The variables bound on the way have to be known in each part. *)
  let rec find around (e : expr) =
    let more word condition rest =
      let shape, conditions = parts condition in
      let steps, others, conclusion = match find around rest with Some found -> found | None -> [], [], around rest in
      Some ({ word; shape } :: steps, List.map around conditions @ others, conclusion) in
    match e.term with
    | Let (p, value, body) -> find (fun inner -> around { inner with term = Let (p, value, inner) }) body
    | If (condition, rest, otherwise) when truth otherwise -> more "when₀" condition rest
    | Primitive { name = "||"; args = [ { term = Primitive { name = "not"; args = [ condition ]; _ }; _ }; rest ]; _ } -> more "unless₀" condition rest
    | _ -> None in
  let part name body = { f with name; body = Expression body; output = bool; public = false; check = None } in
  match f.body with
  | Expression e when f.rules = [] && f.gate = None ->
    let make (steps, conditions, conclusion) =
      { steps; conditions = List.mapi (fun i c -> part (Text.indexed "if" i ^ "₀" ^ f.name) c) conditions;
        conclusion = part ("then₀" ^ f.name) conclusion } in
    Option.map make (find Fun.id e)
  | _ -> None

let given name = "given₀" ^ name

(* The author's property from the function [given], which is applied to the inputs already. *)
let whole t given =
  let rec proofs shape h = match shape with
    | One -> [ h ]
    | Both (a, b) -> proofs a (Printf.sprintf "(left₀ _ _ %s)" h) @ proofs b (Printf.sprintf "(right₀ _ _ %s)" h) in
  let rec go i evidence = function
    | [] -> String.concat " " (given :: evidence)
    | { word; shape } :: rest ->
      let h = Text.indexed "h" i in
      Printf.sprintf "(%s _ _ (λ %s. %s))" word h (go (i + 1) (evidence @ proofs shape h) rest) in
  go 0 [] t.steps

(* And the other way round, from a proof of the property and from those of the conditions. *)
let applied t proof evidence =
  let rec join shape evidence = match shape, evidence with
    | One, h :: rest -> h, rest
    | Both (a, b), evidence ->
      let first, rest = join a evidence in
      let second, rest = join b rest in
      Printf.sprintf "(both₀ _ _ %s %s)" first second, rest
    | One, [] -> invalid_arg "Premises.applied" in
  let use (proof, evidence) { word; shape } =
    let condition, rest = join shape evidence in
    Printf.sprintf "(use₀%s _ _ %s %s)" word proof condition, rest in
  fst (List.fold_left use (proof, evidence) t.steps)

(* {1 What [search] has to know about Booleans} *)

let logic = "logic₀"

let logic_code =
  {|both₀ : (a b : Bool) → a ≡ true → b ≡ true → (a && b) ≡ true
both₀ true b p q = q
both₀ false b p q = p

left₀ : (a b : Bool) → (a && b) ≡ true → a ≡ true
left₀ true b p = refl
left₀ false b p = p

right₀ : (a b : Bool) → (a && b) ≡ true → b ≡ true
right₀ true b p = p
right₀ false true p = refl
right₀ false false p = p

one₀ : (a b : Bool) → a ≡ true → (a || b) ≡ true
one₀ true b p = refl
one₀ false true p = refl
one₀ false false p = p

other₀ : (a b : Bool) → b ≡ true → (a || b) ≡ true
other₀ true b p = refl
other₀ false b p = p

-- The same with [if a then b else false], and with [if a then true else b].
if₀both : (a b : Bool) → a ≡ true → b ≡ true → cond a b false ≡ true
if₀both true b p q = q
if₀both false b p q = p

if₀left : (a b : Bool) → cond a b false ≡ true → a ≡ true
if₀left true b p = refl
if₀left false b p = p

if₀right : (a b : Bool) → cond a b false ≡ true → b ≡ true
if₀right true b p = p
if₀right false true p = refl
if₀right false false p = p

if₀one : (a b : Bool) → a ≡ true → cond a true b ≡ true
if₀one true b p = refl
if₀one false true p = refl
if₀one false false p = p

if₀other : (a b : Bool) → b ≡ true → cond a true b ≡ true
if₀other true b p = refl
if₀other false b p = p

never₀ : (a : Bool) → false ≡ true → a ≡ true
never₀ true p = refl
never₀ false p = p

when₀ : (a b : Bool) → (a ≡ true → b ≡ true) → cond a b true ≡ true
when₀ true b f = f refl
when₀ false b f = refl

unless₀ : (a b : Bool) → (a ≡ true → b ≡ true) → (not a || b) ≡ true
unless₀ true b f = f refl
unless₀ false b f = refl

use₀when₀ : (a b : Bool) → cond a b true ≡ true → a ≡ true → b ≡ true
use₀when₀ true b p q = p
use₀when₀ false true p q = refl
use₀when₀ false false p q = q

use₀unless₀ : (a b : Bool) → (not a || b) ≡ true → a ≡ true → b ≡ true
use₀unless₀ true b p q = p
use₀unless₀ false true p q = refl
use₀unless₀ false false p q = q

ruleset logic₀ = (both₀, left₀, right₀, one₀, other₀, if₀both, if₀left, if₀right, if₀one, if₀other, never₀)|}
