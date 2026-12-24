(* A copy of a function for each test that the module passes to it.

   [hits test l] counts what passes any test. In [hits (fun x -> x > limit) l] the test is known,
   and the prover for arithmetic can only read it at the place where it is used. So such a call
   goes to a copy of [hits] that has the test inside, and gets [limit] as an argument instead.
   The author's function stays, with its own proof for every test. *)
open Program

type copy = { of_ : string; types : ty list; place : int; given : expr; name : string }

let is_known (e : expr) =
  match e.term, e.ty with
  | (Lambda _ | Cases _ | Function _ | Not), _ -> true
  | Call _, Arrow _ -> true  (* Some arguments are still missing. *)
  | _ -> false

(* The variables that a function value has from outside, in the order of their first use. *)
let captured (e : expr) =
  let inner = List.concat_map (fun e -> List.concat_map inside (bound e)) (within e) in
  let inner = List.filter_map (fun p -> match p.shape with Bind { slot; _ } -> Some slot | _ -> None) inner in
  let use found (e : expr) =
    let add slot ty = if List.mem slot inner || List.mem_assoc slot found then found else found @ [ slot, ty ] in
    match e.term with
    | Var slot -> add slot e.ty
    | Apply (slot, args) -> add slot (Arrow (List.map (fun (a : expr) -> a.ty) args @ [ e.ty ]))
    | _ -> found in
  List.fold_left use [] (within e)

(* The same function value with variables that are numbered from zero, those from outside first.
   Two that differ only in the names and places of the source are equal then. *)
let numbered ?(place = fun _ -> Standard.nowhere) slots e =
  let known = Hashtbl.create 8 in
  List.iteri (fun i slot -> Hashtbl.replace known slot i) slots;
  let variable (b : binder) =
    if not (Hashtbl.mem known b.slot) then Hashtbl.replace known b.slot (Hashtbl.length known);
    { slot = Hashtbl.find known b.slot; name = "x" } in
  Rename.expression { Rename.nothing with variable; place } e

(* The same with variables that are numbered, but at its own place in the source. *)
let relative slots e = numbered ~place:Fun.id slots e

(* What a known function returns for these arguments. *)
let rec apply (f : expr) args (e : expr) =
  match f.term, args with
  | _, [] -> Some { f with ty = e.ty }
  | Lambda (p, body), a :: rest -> Option.map (fun body -> { e with term = Let (p, a, body) }) (apply body rest e)
  | Cases cases, [ a ] -> Some { e with term = Match (a, cases) }
  | Function name, _ -> Some { e with term = Call (name, args) }
  | Call (name, first), _ -> Some { e with term = Call (name, first @ args) }
  | Not, [ _ ] -> Some { e with term = Primitive { name = "not"; family = None; args; wraps = false } }
  | _ -> None

exception Other_use

(* The parameters in the types of a function, numbered from zero. They have to occur in its
   arguments or its result, where a call can see them. *)
let renumbered (f : func) =
  let rec inside found = function
    | Param i -> if List.mem i found then found else found @ [ i ]
    | Data (_, parts) | Tuple parts | Arrow parts -> List.fold_left inside found parts
    | Capability _ -> found in
  let seen = List.fold_left inside [] (f.inputs @ [ f.output ]) in
  if List.exists (fun i -> not (List.mem i seen)) (List.fold_left inside [] (Fragment.types f)) then raise Other_use;
  let number i = Option.fold ~none:(Param i) ~some:(fun n -> Param n) (List.find_index (( = ) i) seen) in
  let types = List.init (1 + List.fold_left max (-1) seen) number in
  { (Rename.func { Rename.nothing with ty = Instance.apply types } f) with arity = List.length seen }

(* [f] with [given] in place of its argument at [place]. The new arguments are what that
   needs. A problem with this test is a problem of its first [user]. *)
let instance ~user (f : func) { place; name; types = own; _ } given types =
  let f = Rename.func { Rename.nothing with ty = Instance.apply own } f in
  let own = match (List.nth f.params place).shape with Bind { slot; _ } -> slot | _ -> raise Other_use in
  let first = unused_slot f in
  let shift (b : binder) = { b with slot = b.slot + first } in
  let given = Rename.expression { Rename.nothing with variable = shift } given in
  let binds = List.mapi (fun i ty -> { shape = Bind { slot = first + i; name = Printf.sprintf "given%d" i }; pattern_type = ty; pattern_span = f.span }) types in
  let values = List.mapi (fun i ty -> { term = Var (first + i); ty; span = f.span }) types in
  let replace with_ list = List.concat (List.mapi (fun i x -> if i = place then with_ else [ x ]) list) in
  let is_own (e : expr) = e.term = Var own in
  let rec go (e : expr) =
    match e.term with
    | Call (other, args) when other = f.name ->
      if not (is_own (List.nth args place)) then raise Other_use;
      { e with term = Call (name, List.map go (replace values args)) }
    | Apply (slot, args) when slot = own -> (match apply given (List.map go args) e with Some e -> e | None -> raise Other_use)
    | Var slot when slot = own -> given
    | _ -> map_children go e in
  let body = map_body go f.body in
  renumbered
  { f with name; body; inputs = replace types f.inputs; params = replace binds f.params; optional = replace (List.map (fun _ -> None) types) f.optional;
           public = false; inside = Some user; generic = Some (Option.value f.generic ~default:f.name); reach = Private; sites = [] }

let plain (f : func) =
  f.check = None && f.law = None && f.rules = [] && f.gate = None && f.labels = None && f.owner = None && schedule f = None

(* [wanted] says for which callers. *)
let declarations ~wanted all =
  let copies = ref [] in
  let step before d =
    match d with
    | Function_def f when wanted f ->
      let made = ref [] in
      let known name = List.find_opt (fun (g : func) -> g.name = name) (functions (before @ !made)) in
      let rec redirect (e : expr) =
        let e = map_children redirect e in
        match e.term with
        | Call (name, args) ->
          (match known name, List.find_index is_known args with
           | Some g, Some place when plain g -> Option.fold ~none:e ~some:redirect (copy e g place args)
           | _ -> e)
        | _ -> e
      and copy (e : expr) g place args =
        let given = List.nth args place in
        let outer = captured given in
        let there name = known name <> None || List.exists (fun c -> c.name = name) !copies in
        let mentions (e : expr) = match e.term with Call (name, _) | Function name -> there name | _ -> true in
        match Instance.arguments g (List.map (fun (a : expr) -> a.ty) args) e.ty with
        | Some types when List.for_all mentions (within given) ->
          let canonical = numbered (List.map fst outer) given in
          let name = match List.find_opt (fun c -> c.of_ = g.name && c.types = types && c.place = place && c.given = canonical) !copies with
            | Some c -> Some c.name
            | None ->
              let number = 1 + List.length (List.filter (fun c -> c.of_ = g.name) !copies) in
              let c = { of_ = g.name; types; place; given = canonical; name = Printf.sprintf "%s%swith%d" g.name Text.inner_dot number } in
              match instance ~user:(Option.value f.inside ~default:f.name) g c (relative (List.map fst outer) given) (List.map snd outer) with
              | exception Other_use -> None
              | own ->
                copies := c :: !copies;
                let own = { own with body = map_body redirect own.body } in
                made := !made @ [ Function_def own ];
                Some c.name in
          let values = List.map (fun (slot, ty) -> { given with term = Var slot; ty }) outer in
          Option.map (fun name -> { e with term = Call (name, List.concat (List.mapi (fun i a -> if i = place then values else [ a ]) args)) }) name
        | _ -> None in
      let f = { f with body = map_body redirect f.body } in
      before @ !made @ [ Function_def f ]
    | d -> before @ [ d ] in
  List.fold_left step [] all
