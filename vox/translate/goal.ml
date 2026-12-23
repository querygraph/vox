(* What has to be proved about one function, with a name for each premise. *)
open Program

type t = {
  func : func;
  name : string;
  parameters : string list;
  arguments : string list;
  inputs : Path.value list;
  options : (string * (int * string option)) list;  (* The place of each input that is an option. *)
  condition : string option;
  result : string;
  range_only : bool;  (* The only claim about the result is that it fits. *)
  sums : int option;  (* How often a sum may repeat an inequality, if the proof needs sums. *)
  mutable binders : string list;
  mutable types : string list;
  mutable facts : Order.fact list;
  mutable anchors : (string * Z.t) list;  (* The names that this machine fixes, with their values. *)
  mutable limits : (string * string) list;  (* The premises that a limit has its exact value. *)
  mutable required : ((Term.t * Term.t) * Order.fact) list;
}

let add_binder t name ty = t.binders <- t.binders @ [ name ]; t.types <- t.types @ [ ty ]
let parameter t name ty = add_binder t name (Printf.sprintf "(%s : %s)" name ty)

(* Later premises can be added while the proof is found, so number them as they come. *)
let premise t ty =
  let name = Text.indexed "h" (List.length t.binders) in
  add_binder t name ty;
  name

let anchor t name value = if not (List.mem_assoc name t.anchors) then t.anchors <- t.anchors @ [ name, value ]
let at_most a b = Printf.sprintf "Machine.Le %s %s" (Term.show a) (Term.show b)

let less t left right : unit =
  let proof = premise t (at_most left right) in
  t.facts <- t.facts @ [ { left; right; proof } ]

(* The condition that every integer in a value fits. *)
let validity records ty =
  if ty = int then Some "Machine.Fits"
  else
    match ty with
    | Data ("option", [ t ]) when t = int -> Some "Choice.valid"
    | _ -> Option.bind (Records.find records ty) Records.validity

let rec input t records ty x : Path.value =
  match ty with
  | ty when ty = int ->
    let value = Term.atom x in
    less t Path.low value;
    less t value Path.high;
    Int value
  | Data ("option", _) -> Optional None
  | Data ("iarray", [ element ]) ->
    let length = Term.atom (x ^ ".0") in
    less t Term.zero length;
    less t length (Term.atom Target.cap);
    let cells condition =
      premise t (Printf.sprintf "((j : ℤ) (w : Machine.Index %s j) → %s %s %s (%s.1 j w))" (Term.show length)
        condition Target.low Target.high x) in
    Buffer { name = x; cells = Option.map cells (validity records element); optional = Fragment.option element;
             record = Records.find records element }
  | _ ->
    match Records.find records ty with
    | Some record -> Path.row record (input t records) x
    | None -> Opaque x

let given condition proposition =
  match condition with
  | None -> proposition
  | Some condition -> Printf.sprintf "Contract.given %s (%s)" condition proposition

let make ?sums ~records (target : Target.t) (functions : (string * Resolved.definition) list) f =
  let parameters = Spelling.parameters f.arity in
  let arguments = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs in
  let bounded = Target.low :: Target.high :: arguments in
  let predicate kind =
    let apply r =
      let callee = (List.assoc r.predicate functions).func in
      let types = match r.types with Some types -> List.map Spelling.ty types | None -> Spelling.parameters callee.arity in
      Text.app (Spelling.instance r.predicate types) bounded in
    Option.map apply (rule kind f) in
  let safe =
    if f.check <> None then "(λ b. b ≡ true)"
    else match validity records f.output with
      | Some condition -> Printf.sprintf "(%s %s %s)" condition Target.low Target.high
      | None -> "(λ _. Unit {0})" in
  let promise =
    match predicate Ensures with None -> safe | Some test -> Printf.sprintf "(Contract.returns %s %s)" safe test in
  let call = String.concat " " (Spelling.instance f.name parameters :: bounded) in
  let t =
    { func = f; name = Model.claim f; parameters; arguments; inputs = []; options = [];
      condition = predicate Requires; result = Printf.sprintf "%s %s" call promise; sums;
      range_only = f.output = int && f.check = None && rule Ensures f = None;
      binders = []; types = List.map (Printf.sprintf "{%s : Type 0}") parameters; facts = [];
      anchors = [ Target.low, target.minimum; Target.high, target.maximum; Term.origin, Z.zero ];
      limits = []; required = [] } in
  parameter t Target.low "ℤ";
  parameter t Target.high "ℤ";
  less t Path.low (Term.shift (-1) Term.zero);
  less t (Term.shift 1 Term.zero) Path.high;
  if List.exists Fragment.array f.inputs then begin
    let cap = Term.atom Target.cap in
    anchor t Target.cap target.array_limit;
    parameter t Target.cap "ℤ";
    less t Term.zero cap;
    less t cap Path.high
  end;
  let options = ref [] in
  let read i ty x =
    parameter t x (Spelling.ty ty);
    if Fragment.option ty then begin
      let valid = Option.map (fun c -> premise t (Printf.sprintf "%s %s %s %s" c Target.low Target.high x)) (validity records ty) in
      options := (x, (i, valid)) :: !options
    end;
    input t records ty x in
  let inputs = List.mapi (fun i (ty, x) -> read i ty x) (List.combine f.inputs arguments) in
  { t with inputs; options = List.rev !options }

(* The premise that a limit is the number captured for this machine. *)
let limit t name =
  match List.assoc_opt name t.limits with
  | Some proof -> proof
  | None ->
    let proof = premise t (Printf.sprintf "%s ≡ Digits.%s" name (List.assoc name Digits.limits)) in
    t.limits <- t.limits @ [ name, proof ];
    proof

(* What holds at the start. Sums are searched for only if the function computes any. *)
let order t =
  let search limit_ facts goal =
    let positive = Digits.positive ~anchors:((Term.one, Z.one) :: t.anchors) ~assume:(limit t) in
    Certificate.derive ~anchors:t.anchors ~positive ~limit:limit_ facts goal in
  Order.make ?search:(Option.map search t.sums) t.facts

(* One case for each way that the optional inputs can be present or absent. *)
let cases t =
  let order = order t in
  let choose rest (name, (place, valid)) =
    let absent (patterns, inputs, facts) = (name, "none₀") :: patterns, inputs, facts in
    let present (patterns, inputs, facts) =
      let payload : Path.value = if valid = None then Opaque name else Int (Term.atom name) in
      let inputs = List.mapi (fun i v -> if i = place then Path.Optional (Some payload) else v) inputs in
      let bounds = Option.fold ~none:[] ~some:(Path.within Path.low (Term.atom name) Path.high) valid in
      (name, Printf.sprintf "(some₀ %s)" name) :: patterns, inputs, facts @ bounds in
    List.concat_map (fun case -> [ absent case; present case ]) rest in
  List.fold_left choose [ [], t.inputs, [] ] t.options
  |> List.map (fun (patterns, inputs, facts) ->
    patterns, inputs, if t.options = [] then order else Order.extend order facts)

(* A relation between limits becomes a premise. It must hold on this machine. *)
let refine t order missing =
  if t.sums <> None then order
  else
    match Limits.refine order t.anchors missing with
    | None -> order
    | Some ((a, b) as relation) ->
      let value (term : Term.t) = Z.add (List.assoc term.base t.anchors) (Z.of_int (Term.offset term)) in
      if Z.gt (value a) (value b) then failwith "unjustified machine limit hypothesis";
      let same ((x, y), _) = Term.equal x a && Term.equal y b in
      let fact =
        match List.find_opt same t.required with
        | Some (_, fact) -> fact
        | None ->
          let fact : Order.fact = { left = a; right = b; proof = premise t (at_most a b) } in
          t.required <- (relation, fact) :: t.required;
          fact in
      Order.extend order [ fact ]

let prove t order a b =
  match Order.prove order a b with
  | None when t.sums = None -> Order.prove (refine t order (Some (a, b))) a b
  | found -> found

(* Use the theorem about a function's range for a call with integer arguments. *)
let at_integers t ~caller values order =
  let actual (term : Term.t) =
    let matches name = Term.equal term (Term.atom name) in
    match List.find_opt (fun (name, _) -> matches name) (List.combine t.arguments values) with
    | Some (_, value) -> value
    | None -> term in
  let prove known (f : Order.fact) =
    match known with
    | None -> None
    | Some known -> Option.map (fun p -> (f.proof, p) :: known) (Order.prove order (actual f.left) (actual f.right)) in
  match List.fold_left prove (Some []) t.facts with
  | None -> None
  | Some proofs ->
    let limits = List.map (fun (name, proof) -> proof, limit caller name) t.limits in
    let same = [ Target.low, Target.low; Target.high, Target.high ] in
    let terms = proofs @ limits @ same @ List.combine t.arguments (List.map Term.show values) in
    Some (Text.app t.name (List.map (fun b -> List.assoc b terms) t.binders))

let statement types t = String.concat " →\n  " (types @ [ given t.condition t.result ])

let theorem t clauses =
  let head = Spelling.instance t.name t.parameters in
  let clause (patterns, proof) =
    let binder x = Option.value (List.assoc_opt x patterns) ~default:x in
    String.concat " " (head :: List.map binder t.binders) ^ " =\n  " ^ String.trim proof in
  let lines = Printf.sprintf "pub %s : %s" t.name (statement t.types t) :: List.map clause clauses in
  let rstrip line =
    let rec stop i = if i > 0 && line.[i - 1] = ' ' then stop (i - 1) else i in
    String.sub line 0 (stop (String.length line)) in
  String.concat "\n" (List.map rstrip (String.split_on_char '\n' (String.concat "\n" lines)))

(* The statement for the author's own proof. A type synonym cannot have implicit arguments. *)
let manual t =
  let arity = List.length t.parameters in
  let types = List.filteri (fun i _ -> i >= arity) t.types in
  let types = List.map (Printf.sprintf "(%s : Type 0)") t.parameters @ types in
  Printf.sprintf "abbrev pub Goal_%s : Type %d\nGoal_%s =\n  %s" t.func.name (min arity 1) t.func.name (statement types t)
