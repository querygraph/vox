(* Proofs by cases. They only split the inputs, and AnTT computes the answers. *)
open Program

(* A case of one argument. Its [children] are smaller, so the proof may use itself on them. *)
type choice = { text : string; children : (ty * string) list }

(* Count before listing, since a type with many finite fields has too many cases to list. *)
type choices = { count : Z.t; items : choice list Lazy.t }

let product options =
  List.fold_right (fun items rest -> List.concat_map (fun x -> List.map (List.cons x) rest) items) options [ [] ]

let count = List.fold_left (fun n c -> Z.mul n c.count) Z.one
let one text = { count = Z.one; items = lazy [ { text; children = [] } ] }
let several texts = { count = Z.of_int (List.length texts); items = lazy (List.map (fun text -> { text; children = [] }) texts) }

let integers name = several [ "(negsuc₀ " ^ name ^ ")"; "(pos₀ zero₀)"; "(pos₀ (suc₀ " ^ name ^ "))" ]

let families declarations =
  let element = Param 0 in
  let own d = d.data_name, List.map (fun v -> v.variant, v.fields) d.variants in
  [ "bool", [ "false", []; "true", [] ];
    "list", [ "[]", []; "::", [ element; Data ("list", [ element ]) ] ];
    "option", [ "None", []; "Some", [ element ] ] ]
  @ List.map own (data_types declarations)

(* Types with constructors that have no fields. *)
let enumerations declarations =
  let generic d = d.data_arity > 0 in
  let generic = List.map (fun d -> d.data_name) (List.filter generic (data_types declarations)) in
  let plain (name, choices) =
    if List.mem name generic || List.exists (fun (_, fields) -> fields <> []) choices then None
    else Some (name, List.map fst choices) in
  List.filter_map plain (families declarations)

let equality family = "equal₀" ^ family

let compare family tags =
  let name = equality family and ty = if family = "bool" then "Bool" else family in
  let same tag = Printf.sprintf "%s %s %s = true" name tag tag in
  let other = if List.length tags > 1 then [ name ^ " _ _ = false" ] else [] in
  String.concat "\n" ((Printf.sprintf "abbrev %s : %s → %s → Bool" name ty ty :: List.map same tags) @ other)

(* What to prove *)

let observed f = f.check <> None || rule Ensures f <> None
(* The claims about a copy are checked with its owner. *)
let requested (f : func) = f.owner = None && (observed f || f.gate <> None)
let marked declarations = List.filter requested (functions declarations)

let claim f =
  if not (observed f) then "calls_" ^ f.name
  else (if rule Ensures f <> None || rule Requires f <> None then "contract_" else "check_") ^ f.name

(* Where to show a problem with the proof of this function. *)
let marker ~file f =
  match rule Ensures f, f.check with
  | Some rule, _ -> Option.value rule.rule_file ~default:file, rule.rule_span
  | None, Some (path, span) -> Option.value path ~default:file, span
  | None, None -> file, (List.hd f.sites).site

(* [head] spells a function with its types. A rule can be more general than its function. *)
let application f ~head args =
  let call ?types name = String.concat " " (head ?types name :: args) in
  let apply (r : rule) = call ?types:r.types r.predicate in
  let value = if observed f then Some (call f.name) else None in
  let value =
    match rule Ensures f, value with
    | Some rule, Some value -> Some (Printf.sprintf "%s (%s)" (apply rule) value)
    | _ -> value in
  let value =
    match f.gate, value with
    | None, Some value -> value
    | Some gate, None -> call gate.name
    | Some gate, Some value -> Printf.sprintf "◌&&◌ (%s) (%s)" (call gate.name) value
    | None, None -> invalid_arg "Splits.application" in
  match rule Requires f with
  | None -> value
  | Some rule -> Printf.sprintf "cond (%s) (%s) true" (apply rule) value

(* Which arguments to use induction on *)

(* The argument that a recursive function takes apart. *)
let structural f =
  let find test = List.find_index (fun p -> test p.shape) f.params in
  match f.body with
  | Function_cases _ -> Some (List.length f.params)
  | Expression { term = Match ({ term = Var subject; _ }, _); _ } -> find (function Bind { slot; _ } -> slot = subject | _ -> false)
  | Expression _ -> find (function Case _ -> true | _ -> false)

let variables e = List.filter_map (fun e -> match e.term with Var slot -> Some slot | _ -> None) (within e)

(* A recursive function gets smaller on the argument that it matches. A caller may pass it
   something else, so follow the variables back to the caller's own arguments. *)
let induction_inputs f earlier =
  let slot p = match p.shape with Bind { slot; _ } -> Some slot | _ -> None in
  let positions test = List.filteri (fun i _ -> test (slot (List.nth f.params i))) (List.mapi (fun i _ -> i) f.params) in
  match f.recursive with
  | true -> Option.to_list (structural f)
  | false when earlier = [] -> []
  | false ->
    let all = expressions f in
    let alias e =
      match e.term with Let ({ shape = Bind { slot; _ }; _ }, value, _) -> Some (slot, value) | _ -> None in
    let aliases = List.filter_map alias all in
    let passed e =
      match e.term with
      | Call (name, args) ->
        let inputs = Option.value (List.assoc_opt name earlier) ~default:[] in
        List.concat_map (fun i -> variables (List.nth args i)) inputs
      | _ -> [] in
    let rec follow used = function
      | [] -> used
      | slot :: rest when List.mem slot used -> follow used rest
      | slot :: rest ->
        let more = Option.fold ~none:[] ~some:variables (List.assoc_opt slot aliases) in
        follow (slot :: used) (more @ rest) in
    let used = follow [] (List.concat_map passed all) in
    positions (function Some slot -> List.mem slot used | None -> false)

(* The arguments of a property, those first that most recursive functions take apart as they are. An
   induction over one of these lets each of the calls compute. *)
let preferred ~functions f =
  let matched e =
    match e.term with
    | Call (name, args) ->
      (match List.find_opt (fun (g : func) -> g.name = name && g.recursive) functions with
       | Some g -> (match Option.map (List.nth args) (structural g) with Some { term = Var slot; _ } -> [ slot ] | _ -> [])
       | None -> [])
    | _ -> [] in
  let slots = List.concat_map matched (expressions f) in
  let count i = match List.nth_opt f.params i with
    | Some { shape = Bind { slot; _ }; _ } -> List.length (List.filter (( = ) slot) slots)
    | _ -> 0 in
  List.stable_sort (fun a b -> Int.compare (count b) (count a)) (List.mapi (fun i _ -> i) f.inputs)

(* Functions that call each other, in one block. *)
let blocks (functions : func list) =
  let calls f = List.filter_map (fun e -> match e.term with Call (name, _) | Function name -> Some name | _ -> None) (expressions f) in
  Blocks.sort ~name:(fun (f : func) -> f.name) ~needs:calls functions

(* The types that need each other and this one, by their names. A list of trees is one, if a tree has it inside. *)
let kin declarations =
  let types = Layouts.list :: data_types declarations in
  let needs d = List.concat_map (fun v -> List.concat_map mentioned v.fields) d.variants in
  let block ds =
    let names = List.map (fun d -> d.data_name) ds in
    if List.exists (fun d -> List.exists (fun name -> List.mem name names) (needs d)) ds then List.map (fun name -> name, names) names else [] in
  List.concat_map block (Blocks.sort ~name:(fun d -> d.data_name) ~needs types)

(* One structural argument for each property. *)
let inductions declarations kin =
  let functions_ = functions declarations in
  let step (earlier, found) f =
    match induction_inputs f earlier with
    | [] -> earlier, found
    | used ->
      let structural i =
        match List.nth f.inputs i with Data (name, _) -> List.mem_assoc name kin | _ -> false in
      let found =
        if not (requested f) then found
        else
          match List.find_opt (fun i -> List.mem i used && structural i) (preferred ~functions:functions_ f) with
          | Some i -> (f.name, i) :: found
          | None -> found in
      (f.name, used) :: earlier, found in
  snd (List.fold_left step ([], []) functions_)

(* The fields, by constructor and position, that a property's code looks at. Splitting the
   others would only add cases. A tuple has no constructor. *)
let product_tag = ""

(* The variables that an expression can return as they are. *)
let rec returned (e : expr) =
  match e.term with
  | Var slot -> [ slot ]
  | Let (_, _, body) -> returned body
  | If (_, a, b) -> returned a @ returned b
  | Match (_, cases) | Cases cases -> List.concat_map (fun (c : case) -> returned c.body) cases
  | _ -> []

let tested_fields declarations =
  (* [match a.priority, b.priority with] looks at both. *)
  let rec together e = match e.term with Pair parts -> List.concat_map together parts | _ -> [ e ] in
  let step seen f =
    let examined e =
      match e.term with
      | Match (subject, _) -> List.filter_map (fun e -> match e.term with Var slot -> Some slot | _ -> None) (together subject)
      | Primitive { name = "=" | "&&" | "||" | "not"; args; _ } -> List.concat_map variables args
      | If (test, _, _) -> variables test
      | _ -> [] in
    let guards = List.filter_map (fun c -> c.guard) (all_cases f) in
    (* The caller tests a Boolean answer. *)
    let answers = if f.output <> bool then [] else match f.body with
      | Expression e -> returned e
      | Function_cases cases -> List.concat_map (fun (c : case) -> returned c.body) cases in
    let examined = answers @ List.concat_map variables guards @ List.concat_map examined (expressions f) in
    let looks p =
      match p.shape with
      | Case _ -> true
      | Bind { slot; _ } -> List.mem slot examined
      | _ -> false in
    let aliased p = match p.shape with Alias (inner, _) -> Some inner | _ -> None in
    let patterns =
      List.filter_map aliased (List.concat_map inside f.params)
      @ List.map (fun c -> c.pattern) (all_cases f)
      @ List.concat_map bound (expressions f) in
    let fields p =
      let tested tag parts =
        let test i part = if List.exists looks (inside part) then Some (tag, i) else None in
        List.filter_map Fun.id (List.mapi test parts) in
      match p.shape with
      | Case { constructor; parts; _ } -> tested constructor.tag parts
      | Product parts -> tested product_tag parts
      | _ -> [] in
    let read e =
      let field e = match e.term with Field { index; record; _ } -> Some (record.tag, index) | _ -> None in
      match e.term with
      | Match (subject, _) -> List.filter_map field (together subject)
      | Primitive { name = "="; args; _ } -> List.filter_map field args
      | _ -> [] in
    let own = List.concat_map fields (List.concat_map inside patterns) @ List.concat_map read (expressions f) in
    let calls e = match e.term with Call (name, _) | Function name -> Some name | _ -> None in
    let contract kind = Option.map (fun r -> r.predicate) (rule kind f) in
    let used = List.filter_map calls (expressions f) @ List.filter_map contract [ Requires; Ensures ] in
    let theirs = List.concat_map (fun name -> Option.value (List.assoc_opt name seen) ~default:[]) used in
    (f.name, List.sort_uniq Stdlib.compare (own @ theirs)) :: seen in
  List.fold_left step [] (functions declarations)

(* The patterns that look into a smaller part as well, as [Not (Not e)] does. The proof needs those
   cases too. This gives the fields, and how many levels there are. *)
type deep = { fields : (string * int) list; levels : int }

let deep_patterns declarations kin =
  let part p = match (leading p).shape with Case { constructor; _ } when List.mem_assoc constructor.family kin -> true | _ -> false in
  let rec levels p = match p.shape with
    | Case { parts; _ } -> List.fold_left (fun n q -> max n (levels q + if part p && part q then 1 else 0)) 0 parts
    | Product parts -> List.fold_left (fun n q -> max n (levels q)) 0 parts
    | Alias (q, _) -> levels q
    | Or (q, r) -> max (levels q) (levels r)
    | _ -> 0 in
  let step seen (f : func) =
    let patterns = f.params @ List.map (fun (c : case) -> c.pattern) (all_cases f) in
    let fields p = match p.shape with
      | Case { constructor; parts; _ } when part p -> List.filter_map Fun.id (List.mapi (fun i q -> if part q then Some (constructor.tag, i) else None) parts)
      | _ -> [] in
    let own = { fields = List.concat_map fields (List.concat_map inside patterns); levels = List.fold_left (fun n p -> max n (levels p)) 0 patterns } in
    let used = List.filter_map (fun e -> match e.term with Call (name, _) | Function name -> List.assoc_opt name seen | _ -> None) (expressions f) in
    let add a b = { fields = List.sort_uniq Stdlib.compare (a.fields @ b.fields); levels = max a.levels b.levels } in
    (f.name, List.fold_left add own used) :: seen in
  List.fold_left step [] (functions declarations)

type splitter = {
  domains : (string * string list) list;
  families : (string * (string * ty list) list) list;
  records : (string * data) list;
  kin : (string * string list) list;
  induct : (string * int) list;
  tested : (string * (string * int) list) list;
  deep : (string * deep) list;
}

let splitter declarations =
  let domains = enumerations declarations and families = families declarations and kin = kin declarations in
  let record d = if d.record = None then None else Some (d.data_name, d) in
  { domains; families; kin; records = List.filter_map record (data_types declarations);
    induct = inductions declarations kin; tested = tested_fields declarations; deep = deep_patterns declarations kin }

(* All the ways to fill the fields of a constructor. *)
let combine make parts =
  { count = count parts;
    items = lazy (product (List.map (fun p -> Lazy.force p.items) parts)
                  |> List.map (fun row -> { text = make (List.map (fun c -> c.text) row); children = List.concat_map (fun c -> c.children) row })) }

let fill tag = combine (Spelling.make tag)

let together groups =
  { count = List.fold_left (fun n g -> Z.add n g.count) Z.zero groups;
    items = lazy (List.concat_map (fun g -> Lazy.force g.items) groups) }

let field_name prefix i = prefix ^ Text.indexed "x" i

let enumeration s ty =
  match ty with
  | Data (name, []) -> Option.map several (List.assoc_opt name s.domains)
  | _ -> None

(* Split by constructor, and split a field only if the code looks at it. [above] has the types
   around this one, since a type that contains itself has no last level. *)
let rec outer ?(above = []) s ty prefix tested =
  let above = ty :: above in
  let part tag i ty =
    let name = field_name prefix i in
    if List.mem (tag, i) tested && not (List.mem ty above) then inner ~above s ty name tested else one name in
  match ty with
  | Data ("int", []) -> integers prefix
  | Param _ | Arrow _ | Capability _ -> one prefix
  | Tuple types -> combine Text.product (List.mapi (part product_tag) types)
  | Data (name, args) ->
    let arm (tag, fields) = fill tag (List.mapi (part tag) (List.map (Instance.apply args) fields)) in
    together (List.map arm (List.assoc name s.families))

(* The cases for a field. AnTT compares integers without splitting them. *)
and inner ~above s ty name tested =
  match enumeration s ty, ty with
  | Some all, _ -> all
  | None, Data (family, _) when List.mem_assoc family s.families -> outer ~above s ty name tested
  | None, Tuple _ -> outer ~above s ty name tested
  | None, _ -> one name

(* The same, but the proof can use itself for the fields of these types, the [claimed] ones. So split
   what is between them and this type, and keep them. *)
let rec step ?(above = []) s ~claimed ~deep ty prefix tested =
  let above = ty :: above in
  let name, args = match ty with Data (name, args) -> name, args | _ -> invalid_arg "Splits.step" in
  let choices ty = match ty with
    | Data (name, args) -> List.concat_map (fun (_, fields) -> List.map (Instance.apply args) fields) (List.assoc name s.families)
    | _ -> [] in
  let near = function Data (other, _) -> List.mem other (Option.value (List.assoc_opt name s.kin) ~default:[]) | _ -> false in
  (* Do all ways down from here end at a claim? *)
  let rec ends above ty =
    List.mem ty claimed || not (near ty) || (not (List.mem ty above) && List.for_all (ends (ty :: above)) (choices ty)) in
  let arm (tag, fields) =
    let part i field =
      let name = field_name prefix i and ty = Instance.apply args field in
      if List.mem ty claimed then
        if deep.levels > 0 && List.mem (tag, i) deep.fields then
          let within = step s ~claimed ~deep:{ deep with levels = deep.levels - 1 } ty name tested in
          { within with items = lazy (List.map (fun c -> { c with children = (ty, c.text) :: c.children }) (Lazy.force within.items)) }
        else { count = Z.one; items = lazy [ { text = name; children = [ ty, name ] } ] }
      else if near ty then if ends above ty then step ~above s ~claimed ~deep ty name tested else one name
      else outer s ty name tested in
    fill tag (List.mapi part fields) in
  together (List.map arm (List.assoc name s.families))

let whole_record s d args prefix tested =
  let v = List.hd d.variants in
  let part i field =
    let name = field_name prefix i and ty = Instance.apply args field in
    if ty = int then integers name
    else if List.mem (v.variant, i) tested then inner ~above:[] s ty name tested
    else Option.value (enumeration s ty) ~default:(one name) in
  fill v.variant (List.mapi part v.fields)

let split s ~claimed f index ty =
  let prefix = Text.indexed "v" index in
  let tested = List.assoc f.name s.tested in
  match ty with
  | Data _ when List.assoc_opt f.name s.induct = Some index ->
    step s ~claimed:(ty :: claimed) ~deep:(List.assoc f.name s.deep) ty prefix tested
  | Data (name, args) when List.mem_assoc name s.records ->
    whole_record s (List.assoc name s.records) args prefix tested
  | Param _ -> outer s ty (field_name prefix 0) tested
  | _ -> outer s ty prefix tested

(* The rows of cases that prove a marked function, or [None] if the author proves it. They are
   taken from [budget]. Without [symbolic] every input needs a type with a few known values. The
   proof can also use itself for the types in [claimed]. *)
let prover ?(symbolic = true) ~file ~budget ~manual declarations =
  let s = splitter declarations in
  let prove ?(claimed = []) f =
    let path, span = marker ~file f in
    if f.check <> None && f.output <> bool then
      Issue.unsupported ~file:path span "[@@vox.check] requires a Boolean property";
    if List.mem f.name manual then None
    else begin
      let input i ty =
        match enumeration s ty with
        | Some all -> all
        | None when symbolic -> split s ~claimed f i ty
        | None ->
          Issue.unsupported ~file:path span
            "automatic cases need bool or enumerations without fields, use an AnTT law here" in
      let inputs = List.mapi input f.inputs in
      let count = count inputs in
      if Z.gt count (Z.of_int !budget) then
        Issue.resource ~file:path span "%s needs %s %s with %d remaining. Raise --cases or write a proof."
          f.name (Z.to_string count) (if Z.equal count Z.one then "case" else "cases") !budget;
      budget := !budget - Z.to_int count;
      Some (product (List.map (fun c -> Lazy.force c.items) inputs))
    end in
  prove
