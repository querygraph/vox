(* What [a = b] means for a value with parts: the same constructor, and equal parts. This writes
   it out with matches and fields, which every later step knows already. *)
open Program

type family = { choices : (string * ty list) list; labels : label list option }

type t = {
  file : string;
  families : (string * family) list;
  mutable next : int;  (* A slot that the function doesn't use yet. *)
}

let families declarations =
  let own d =
    d.data_name, { choices = List.map (fun v -> v.variant, v.fields) d.variants; labels = d.record } in
  let list = Data ("list", [ Param 0 ]) in
  [ "option", { choices = [ "None", []; "Some", [ Param 0 ] ]; labels = None };
    "list", { choices = [ "[]", []; "::", [ Param 0; list ] ]; labels = None } ]
  @ List.map own (data_types declarations)

let simple d = d.labels = None && List.for_all (fun (_, fields) -> fields = []) d.choices

let variable t span ty =
  let slot = t.next in
  t.next <- slot + 1;
  { term = Var slot; ty; span }, { shape = Bind { slot; name = "part" }; pattern_type = ty; pattern_span = span }

(* Compare two values of one type. [above] has the types that contain it. *)
let rec same t span ~above (a : expr) (b : expr) =
  let fail format = Issue.unsupported ~file:t.file span format in
  let bool term = { term; ty = bool; span } in
  let truth value = bool (Make ({ family = "bool"; tag = string_of_bool value }, [])) in
  let primitive family args = bool (Primitive { name = "="; family = Some family; args; wraps = false }) in
  let both a b = bool (Primitive { name = "&&"; family = None; args = [ a; b ]; wraps = false }) in
  let every = function [] -> truth true | first :: rest -> List.fold_left both first rest in
  let ty = a.ty in
  let above = ty :: above in
  let parts = List.map2 (same t span ~above) in
  let any = { shape = Any; pattern_type = ty; pattern_span = span } in
  let case shape body = { pattern = { any with shape }; guard = None; admitted = None; body } in
  let fresh types = List.split (List.map (variable t span) types) in
  match ty with
  | Data (("int" | "bool") as family, []) -> primitive family [ a; b ]
  | Data ("char", []) -> primitive "int" [ a; b ]
  | Data ("string", []) -> fail "compare two strings in a loop of your own, or one with a constant"
  | Tuple types ->
    let xs, left = fresh types and ys, right = fresh types in
    bool (Match (a, [ case (Product left) (bool (Match (b, [ case (Product right) (every (parts xs ys)) ]))) ]))
  | Data (name, args) when List.mem_assoc name t.families ->
    let d = List.assoc name t.families in
    if simple d then primitive name [ a; b ]
    else begin
      let constructor (tag, _) = { family = name; tag } in
      let types (_, fields) = List.map (Instance.apply args) fields in
      match d.labels, d.choices with
      | Some labels, [ v ] ->
        let record = constructor v and width = List.length labels in
        let field base index (l : label) ty =
          { term = Field { base; index; label = l.label; uid = l.label_uid; record; width }; ty; span } in
        let fields base = List.mapi (fun i (l, ty) -> field base i l ty) (List.combine labels (types v)) in
        every (parts (fields a) (fields b))
      | _ ->
        (* [b] was built with [v] from these parts. *)
        let built (a : expr) v answer =
          let xs, patterns = fresh (types v) in
          let hit = case (Case { constructor = constructor v; parts = patterns; width = None }) (answer xs) in
          let miss = if List.length d.choices = 1 then [] else [ case Any (truth false) ] in
          bool (Match (a, hit :: miss)) in
        let find tag = List.find (fun (known, _) -> known = tag) d.choices in
        match a.term, b.term with
        | _, Make ({ tag; _ }, []) -> built a (find tag) (fun _ -> truth true)
        | Make ({ tag; _ }, []), _ -> built b (find tag) (fun _ -> truth true)
        | _ ->
          if List.length above > 1 && List.mem ty (List.tl above) then
            fail "%s contains itself. Compare it with a recursive function of your own" name;
          let arm v =
            let xs, patterns = fresh (types v) in
            case (Case { constructor = constructor v; parts = patterns; width = None })
              (built b v (fun ys -> every (parts xs ys))) in
          bool (Match (a, List.map arm d.choices))
    end
  | Param _ -> fail "= needs a known type here, since a type variable can stand for functions"
  | Arrow _ -> fail "= raises an exception for functions"
  | Data ("iarray", _) -> fail "compare arrays with a traversal, such as Iarray.for_all"
  | Data _ -> fail "compare values of another module's type with a function from that module"
  | Capability _ -> fail "= needs plain data"

(* Compute each side once, and first. *)
let compare t span a b =
  let rec named (e : expr) follow =
    match e.term with
    | Var _ | Make (_, []) -> follow e
    | Field { base; index; label; uid; record; width } ->
      named base (fun base -> follow { e with term = Field { base; index; label; uid; record; width } })
    | _ ->
      let x, pattern = variable t span e.ty in
      { term = Let (pattern, e, follow x); ty = bool; span } in
  named a (fun a -> named b (fun b -> same t span ~above:[] a b))

let rec expression t (e : expr) =
  let e = map_children (expression t) e in
  match e.term with
  | Primitive { name = ("=" | "<>") as name; family = None; args = [ a; b ]; _ } ->
    let equal = compare t e.span a b in
    if name = "=" then equal
    else { e with term = Primitive { name = "not"; family = None; args = [ equal ]; wraps = false } }
  | _ -> e

let func ~file families f =
  let patterns = f.params @ List.map (fun c -> c.pattern) (all_cases f) @ List.concat_map bound (expressions f) in
  let slot p = match p.shape with Bind { slot; _ } -> slot | _ -> -1 in
  let next = 1 + List.fold_left (fun n p -> max n (slot p)) (-1) (List.concat_map inside patterns) in
  { f with body = map_body (expression { file; families; next }) f.body }

let prepare ~file declarations =
  let families = families declarations in
  List.map (function Function_def f -> Function_def (func ~file families f) | d -> d) declarations
