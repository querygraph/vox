(* What has to be proved about one function, with a name for each premise. *)
open Program

(* A theorem about a whole loop follows from one about its body. *)
type loop = {
  array : Path.buffer;
  callback : string;  (* What has to be proved about the body. *)
  conclude : string;  (* Apply the theorem of the library. *)
  suffix : string;  (* What the theorem asks after the bounds. *)
  bounded : bool;  (* It also asks that the positions fit. *)
  admitted : string option;  (* The function's condition, as a program to run. *)
  point : string option;  (* What holds at one position, when the condition tests each of them. *)
}

(* What gets smaller in every call that a function makes to itself: the difference or the sum of
   two integers, what is left of a sum that grows, or the depth of a value. [floor] is the
   least value that it can have. *)
type measure = { value : Term.t; floor : Term.t }

let difference a b = { value = Term.combine Minus a b; floor = Term.combine Minus Path.low Path.high }
let sum a b = { value = Term.combine Plus a b; floor = Term.combine Plus Path.low Path.low }
let left_of a b =
  let from x y = Term.combine Minus (Term.combine Minus Path.high x) y in
  { value = from a b; floor = from Path.high Path.high }

type t = {
  func : func;
  name : string;
  parameters : string list;
  assumed : int;  (* How many premises come first that are promises of libraries. *)
  arguments : string list;
  inputs : Path.value list;
  options : (string * (int * Path.value * Order.fact list * string option)) list;
      (* The place of each input that is an option, what it holds, and the premise about that. *)
  steps : (measure * string) option;
      (* The theorem is about a recursive function with some number of steps left. The premise says
         that they are enough for this measure. *)
  condition : string option;
  plan : string;  (* What the theorem of a loop or an entry is about. *)
  cell : string;  (* What holds for each result of a loop. *)
  loop : loop option;
  safe : string;  (* That a result fits, and what a check promises. *)
  ensured : string option;  (* The result predicate. *)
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

let literal t n =
  let value = Digits.literal n in
  if Z.gt (Z.abs n) Z.one then anchor t value.base n;
  value

let at_most a b = Printf.sprintf "Machine.Le %s %s" (Term.show a) (Term.show b)

let less t left right : unit =
  let proof = premise t (at_most left right) in
  t.facts <- t.facts @ [ { left; right; proof } ]

(* An input, with a premise for each integer in it. An array inside another value is only
   known to be no longer than an integer can say. *)
let rec input ?(inside = false) t layouts ty x : Path.value =
  match ty with
  | ty when ty = int ->
    let value = Term.atom x in
    less t Path.low value;
    less t value Path.high;
    Int value
  | ty when ty = char ->
    let value = Term.atom x in
    less t Term.zero value;
    less t value Path.byte;
    Int value
  | ty when Fragment.array ty ->
    let element = Fragment.element ty in
    let length = Term.atom (x ^ ".0") in
    less t Term.zero length;
    less t length (if Fragment.limited ty && not inside then Term.atom Target.cap else Path.high);
    let cells condition =
      premise t (Printf.sprintf "((j : ℤ) (w : Machine.Index %s j) → %s %s %s (%s.1 j w))" (Term.show length)
        condition Target.low Target.high x) in
    Buffer { name = x; cells = Option.map cells (Layouts.validity layouts element); element; size = None; made = Given }
  | _ ->
    match Layouts.fields layouts ty with
    | Some types ->
      let part i ty' = input ~inside:true t layouts ty' (Text.app (Layouts.projection ty i) [ x ]) in
      Made (Layouts.tag layouts ty, List.mapi part types)
    | None -> fst (Path.known layouts ?fits:(valid t layouts ty x) ty x)

(* The premise that the integers in [x] fit. *)
and valid t layouts ty x =
  Option.map (fun c -> premise t (Printf.sprintf "%s %s %s %s" c Target.low Target.high x)) (Layouts.validity layouts ty)

let library t = if Option.bind t.loop (fun l -> l.point) = None then "Contract" else "Guard"

let given t proposition =
  match t.condition with
  | None -> proposition
  | Some condition -> Printf.sprintf "%s.given %s (%s)" (library t) condition proposition

(* Enough steps for a measure, given their number. *)
let deeper depths =
  let whole depth = Term.atom (Text.app "pos₀" [ depth ]) in
  { value = List.fold_left (fun sum depth -> Term.combine Plus sum (whole depth)) (whole (List.hd depths)) (List.tl depths); floor = Term.zero }

let enough { value; floor } left proof : Order.fact =
  { left = Term.shift 1 value; right = Term.combine Plus floor left; proof }

let left = Term.atom (Text.app "pos₀" [ Model.left ])

let rec make ?sums ?measure ?(counted = true) ~layouts (target : Target.t) (functions : (string * Resolved.definition) list) (d : Resolved.definition) =
  let f = d.func in
  (* A map never looks inside the elements. *)
  let layouts = match d.body with Map _ -> [] | _ -> layouts in
  let parameters = Spelling.parameters f.arity in
  let arguments = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs in
  let bounds = Target.low :: Target.high :: arguments in
  let predicate ?(checked = false) ?(extra = []) kind =
    let apply r =
      let { Resolved.func = callee; given; _ } = List.assoc r.predicate functions in
      let types = match r.types with Some types -> List.map Spelling.ty types | None -> Spelling.parameters callee.arity in
      let name = if checked then Model.run r.predicate else r.predicate in
      Text.app (Spelling.instance name types) (Promise.values given @ bounds @ extra) in
    Option.map apply (rule kind f) in
  let fits =
    match Layouts.validity layouts (Fragment.result f) with
    | Some condition -> Printf.sprintf "(%s %s %s)" condition Target.low Target.high
    | None -> "(λ _. Unit {0})" in
  let safe = if f.check <> None then "(λ b. b ≡ true)" else fits in
  let each = predicate ~extra:[ Target.position ] Ensures_each in
  let promise =
    match if each = None then predicate Ensures else each with
    | None -> safe
    | Some test -> Printf.sprintf "(Contract.returns %s %s)" safe test in
  let cell =
    Printf.sprintf (if each = None then "(Direct.each %s)" else "(λ i₀. %s)") promise in
  let call =
    let applied name extra = String.concat " " (Spelling.instance name parameters :: Promise.values d.given @ extra @ bounds) in
    if measure = None || not counted then applied f.name [] else "(" ^ applied (Model.steps f.name) [ Model.left ] ^ ").0" in
  let range = Printf.sprintf " %s %s" Target.low Target.high in
  let filled = match traversal f with Some { operation = Fill _; _ } -> true | _ -> false in
  let admitted = predicate ~checked:true Requires in
  let universal = match rule Requires f with Some r -> r.universal | None -> false in
  let loop ?(bounded = false) ?(suffix = "") ?point plan ~callback ~conclude result =
    let make array =
      { array; callback = callback ^ " " ^ plan; conclude; suffix; bounded; admitted; point = (if universal then point else None) } in
    plan, result, Some make in
  let plan, result, loop =
    match d.body with
    | Compute _ -> "", Printf.sprintf "%s %s" call promise, None
    | Entry { worker; _ } ->
      (* Keep all that the worker promises about each result. *)
      let plan = Printf.sprintf "(%s) %s" call (make ~layouts target functions worker).cell in
      plan, (Entry.names worker.func).theorem ^ " " ^ plan, None
    | Each _ | Map _ ->
      let place = if filled then range else "" in
      let dynamic = match schedule f with Some s -> supplied s <> [] | None -> false in
      let direct = match traversal f with Some { operation = Parallel _; _ } -> false | _ -> true in
      let sliced = filled && schedule f <> None in
      let positive = " (suc-le-suc zero-le) (suc-le-suc zero-le)" in
      let suffix = if direct || dynamic then "" else positive in
      let other = predicate Same_as in
      let mapped = match d.body with
        | Map { mapped; _ } when f.check = None -> Some mapped
        | _ -> None in
      let predicate =
        match other, direct with
        | _ when mapped <> None -> Data_map.predicate (Option.get mapped) (List.hd arguments)
        | Some other, _ -> Printf.sprintf "(Reference.%s %s %s)" (if direct then "agrees" else "matches") other promise
        | None, true -> cell
        | None, false when each <> None -> Printf.sprintf "(λ i₀. Parallel.ensures %s ⊥)" promise
        | None, false ->
          (* Without a rule, a callback may also raise an exception. *)
          let error = if Resolved.fails d.body && f.check = None then "(Unit {0})" else "⊥" in
          Printf.sprintf "(Parallel.result %s %s)" promise error in
      let plan = Printf.sprintf "(%s) %s" call predicate in
      let name, method_ =
        match other, sliced, filled, direct with
        | Some _, true, _, _ -> if dynamic then "Reference.AllSlices", "Reference.allSlices" else "Reference.Slices", "Reference.slices"
        | Some _, _, true, _ -> "Reference.Filled", "Reference.fill"
        | Some _, _, _, true -> "Reference.Equivalent", "Reference.replace"
        | Some _, _, _, false -> if dynamic then "Reference.AllSettings", "Reference.everySetting" else "Reference.Verified", "Reference.verify"
        | None, true, _, _ -> if dynamic then "Parallel.AllSlices", "Parallel.allSlices" else "Parallel.Slices", "Parallel.slices"
        | None, _, true, _ -> "Fill.Verified", "Fill.verify"
        | None, _, _, true -> "Direct.Verified", "Direct.verify"
        | None, _, _, false -> if dynamic then "Parallel.AllSettings", "Parallel.everySetting" else "Parallel.Verified", "Parallel.verify" in
      let subject =
        match other with
        | Some other -> Printf.sprintf "(%s) %s%s %s" call other place promise
        | None -> Printf.sprintf "(%s)%s %s" call place predicate in
      let same = if other = None then "" else " refl" in
      let callback = if direct then "Direct.Safe" else if dynamic then "Parallel.Worker" else "Parallel.Safe" in
      loop plan ~bounded:filled ~suffix ~callback
        ~point:(Printf.sprintf "(Guard.at (%s).%d %s)" call (if direct || dynamic then 1 else 3) predicate)
        ~conclude:(method_ ^ " " ^ subject ^ same) (name ^ " " ^ subject)
    | Fold _ ->
      let counter = match traversal f with Some { operation = Fold { counter; _ }; _ } -> counter | _ -> false in
      let invariant = Option.value (predicate ~checked:true Invariant) ~default:"Fold.unrestricted" in
      let plan = Printf.sprintf "%s (%s) %s %s" fits call invariant promise in
      (match predicate Step with
       | Some step ->
         let plan = String.concat " " [ Target.low; Target.high; plan; step ] in
         loop plan ~bounded:true ~callback:"Iteration.Checks" ~conclude:("Iteration.check " ^ plan) ("Iteration.WithSteps " ^ plan)
       | None ->
         let library, range = if counter then "Iteration", Target.low ^ " " ^ Target.high ^ " " else "Fold", "" in
         let whole = range ^ plan in
         loop plan ~bounded:counter ~callback:"Fold.Checks" ~conclude:(library ^ ".verify " ^ whole) (library ^ ".Verified " ^ whole))
    | Search { search; _ } ->
      let library = Search.library search in
      match predicate ~checked:true (Search.criterion search) with
      | Some criterion ->
        let plan = Printf.sprintf "(%s) %s" call criterion in
        loop plan ~callback:(library ^ ".Checks") ~conclude:(library ^ ".verify " ^ plan) (library ^ ".Verified " ^ plan)
      | None ->
        let plan = Printf.sprintf "(%s)" call in
        loop plan ~callback:(library ^ ".Safe") ~conclude:(library ^ ".correct " ^ plan) (library ^ ".Correct " ^ plan) in
  let t =
    { func = f; name = (if measure = None then Model.claim f else "by₀_" ^ f.name); parameters; arguments; inputs = []; options = []; steps = None; assumed = 2 * List.length d.context; safe;
      ensured = predicate Ensures; condition = predicate Requires; plan; cell; loop = None; result; sums;
      range_only = Fragment.result f = int && f.check = None
                   && List.for_all (fun kind -> rule kind f = None) [ Ensures; Ensures_each; Same_as ];
      binders = []; types = List.map (Printf.sprintf "{%s : Type 0}") parameters; facts = [];
      anchors = [ Target.low, target.minimum; Target.high, target.maximum; Term.origin, Z.zero ];
      limits = []; required = [] } in
  List.iter (fun (name, ty) -> parameter t name ty) (Promise.assumptions d.context);
  if measure <> None then parameter t Model.left "ℕ";
  parameter t Target.low "ℤ";
  parameter t Target.high "ℤ";
  less t Path.low (Term.shift (-1) Term.zero);
  less t (Term.shift 1 Term.zero) Path.high;
  if Fragment.mentions Fragment.native f then anchor t Path.byte.base (Z.of_int 255);
  if List.exists Fragment.limited f.inputs then begin
    let cap = Term.atom Target.cap in
    anchor t Target.cap target.array_limit;
    parameter t Target.cap "ℤ";
    less t Term.zero cap;
    less t cap Path.high
  end;
  let options = ref [] in
  let read i ty x =
    parameter t x (Spelling.ty ty);
    match ty with
    (* The proof has a case of its own for each way that such an input can be. *)
    | Data ("option", [ item ]) ->
      let fits = valid t layouts ty x in
      let payload, facts = Path.known layouts ?fits item x in
      options := (x, (i, payload, facts, fits)) :: !options;
      Path.Made ("None", [])
    | _ -> input t layouts ty x in
  let inputs = List.mapi (fun i (ty, x) -> read i ty x) (List.combine f.inputs arguments) in
  let array =
    match d.body with
    | Each { array; _ } | Map { array; _ } | Fold { array; _ } | Search { array; _ } ->
      let place = List.find_index (fun p -> Resolved.slot p = Some array) f.params in
      (match List.nth inputs (Option.get place) with Path.Buffer b -> Some b | _ -> None)
    | Compute _ | Entry _ -> None in
  let loop = match loop, array with Some make, Some array -> Some (make array) | _ -> None in
  let steps =
    let premise measure =
      let { Order.left = a; right = b; _ } = enough measure left "" in
      measure, premise t (at_most a b) in
    Option.map premise measure in
  { t with inputs; options = List.rev !options; steps; loop }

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
  let search limit_ = Certificate.search ~anchors:(fun () -> t.anchors) ~assume:(limit t) ~limit:limit_ in
  Order.make ?search:(Option.map search t.sums) t.facts

(* One case for each that the function has for the arguments that it is defined by cases on. *)
let split layouts { Resolved.places; cases } (patterns, inputs, facts) =
  let case (shapes, _) =
    let next = ref 0 in
    let one (patterns, inputs, facts) (place, shape) =
      match List.nth inputs place with
      | Path.Unknown { ty; text; fits } ->
      let rec known (shape : Resolved.shape) ty fits =
        match shape.made with
        | None ->
          let name = Text.indexed "c" !next in
          incr next;
          let value, facts = Path.known layouts ?fits ty name in
          name, value, facts
        | Some (tag, parts) ->
          let types = List.assoc tag (Option.get (Layouts.choices layouts ty)) in
          let proofs = Option.fold ~none:(List.map (fun _ -> None) types) ~some:(Layouts.parts_fit layouts ty tag) fits in
          let found = List.map2 (fun (shape, ty) fits -> known shape ty fits) (List.combine parts types) proofs in
          Eliminators.construct tag (List.map (fun (name, _, _) -> name) found),
          Path.Made (tag, List.map (fun (_, value, _) -> value) found), List.concat_map (fun (_, _, facts) -> facts) found in
      let pattern, value, more = known shape ty fits in
      (text, pattern) :: patterns, List.mapi (fun i v -> if i = place then value else v) inputs, facts @ more
      | _ -> patterns, inputs, facts in
    List.fold_left one (patterns, inputs, facts) (List.combine places shapes) in
  match List.nth inputs (List.hd places) with Path.Unknown _ -> List.map case cases | _ -> [ patterns, inputs, facts ]

(* One case for each way that the optional inputs can be present or absent. *)
let cases ?(layouts = []) ?structure t =
  let order = order t in
  let choose rest (name, (place, payload, known, _)) =
    let absent (patterns, inputs, facts) = (name, "none₀") :: patterns, inputs, facts in
    let present (patterns, inputs, facts) =
      let inputs = List.mapi (fun i v -> if i = place then Path.Made ("Some", [ payload ]) else v) inputs in
      (name, Printf.sprintf "(some₀ %s)" name) :: patterns, inputs, facts @ known in
    List.concat_map (fun case -> [ absent case; present case ]) rest in
  let all = List.fold_left choose [ [], t.inputs, [] ] t.options in
  let all = match structure with Some structure -> List.concat_map (split layouts structure) all | None -> all in
  List.map (fun (patterns, inputs, facts) -> patterns, inputs, if facts = [] then order else Order.extend order facts) all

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
    let promises = List.map (fun name -> name, name) (List.filteri (fun i _ -> i < t.assumed) t.binders) in
    let terms = promises @ proofs @ limits @ same @ List.combine t.arguments (List.map Term.show values) in
    Some (Text.app t.name (List.map (fun b -> List.assoc b terms) t.binders))

let statement types t = String.concat " →\n  " (types @ [ given t t.result ])

(* With the exact value of every limit as a premise, whether or not its proof needs them. *)
let with_limits t =
  List.iter (fun (name, _) -> if List.mem_assoc name t.anchors then ignore (limit t name)) Digits.limits;
  t

(* What a library promises about one of its functions. *)
let contract (library : Resolved.library) name =
  with_limits (make ~layouts:[] library.target library.definitions (List.assoc name library.definitions))

(* The premises about the inputs, without type parameters and promises. *)
let premises t = List.filteri (fun i _ -> i >= List.length t.parameters + t.assumed) t.types

(* The start of a proof about a whole loop. A proof about its body has to follow. *)
let certify t loop =
  let known a b =
    match Order.prove (order t) a b with Some proof -> proof | None -> failwith "missing bound for a loop" in
  let count = known Term.zero (Path.length loop.array) in
  let proof =
    if not loop.bounded then Printf.sprintf "%s %s%s" loop.conclude count loop.suffix
    else
      let low = known Path.low (Term.shift (-1) Term.zero) in
      let high = known (Path.length loop.array) Path.high in
      String.concat " " [ loop.conclude; low; count; high ] in
  match loop.point, t.condition with
  | Some point, Some condition -> Printf.sprintf "Guard.prove %s.1 %s (%s) (%s) %s" condition point t.result proof count
  | _ -> proof

let theorem ?(unfolding = "") t clauses =
  let head = Spelling.instance t.name t.parameters in
  let clause (patterns, proof) =
    let binder x = Option.value (List.assoc_opt x patterns) ~default:x in
    String.concat " " (head :: List.map binder t.binders) ^ " =\n  " ^ String.trim proof in
  let lines = Printf.sprintf "pub %s : %s%s" t.name (statement t.types t) unfolding :: List.map clause clauses in
  let rstrip line =
    let rec stop i = if i > 0 && line.[i - 1] = ' ' then stop (i - 1) else i in
    String.sub line 0 (stop (String.length line)) in
  String.concat "\n" (List.map rstrip (String.split_on_char '\n' (String.concat "\n" lines)))

(* The statement for the author's own proof. A type synonym cannot have implicit arguments. *)
let manual t =
  let arity = List.length t.parameters in
  let types = List.filteri (fun i _ -> i >= arity) t.types in
  let types = List.map (Printf.sprintf "(%s : Type 0)") t.parameters @ types in
  let name = t.func.name in
  (* It may be about every type, or about every function that keeps a library's rule. *)
  let universe = if arity > 0 || t.assumed > 0 then 1 else 0 in
  let goal =
    Printf.sprintf "abbrev pub Goal_%s : Type %d\nGoal_%s =\n  %s" name universe name (statement types t) in
  let arguments = t.parameters @ t.binders in
  match t.loop with
  | None -> Draft.make ~name ~arguments goal
  | Some loop ->
    (* Apply the theorem about the loop here, and leave only its body to the author. *)
    let head = String.concat " " (("finish_" ^ name) :: arguments) in
    let proof = certify t loop in
    let obligation, proof =
      match loop.point, t.condition, loop.admitted with
      | Some point, Some condition, _ -> Printf.sprintf "Guard.Cases %s.1 %s" condition point, proof
      | None, Some _, Some test ->
        given t loop.callback, Printf.sprintf "Checked.under %s (%s) (%s) (%s)" test loop.callback t.result proof
      | _ -> loop.callback, proof in
    let hole =
      match t.condition, loop.point, traversal t.func with
      | Some _, None, _ -> "?"
      | _, _, Some { operation = Fold _; _ } -> "(?, (λ i live x bounds. ?), (λ x bounds. ?))"
      | _ -> "(λ i live. ?)" in
    Draft.make ~name ~arguments ~proof:(Printf.sprintf "\n  Code.%s %s" head hole)
      (Printf.sprintf "%s\n\npub finish_%s : %s\n%s =\n  %s" goal name (statement (types @ [ obligation ]) t) head proof)
