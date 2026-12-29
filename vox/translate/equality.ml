(* What [a = b] means for a value with parts: the same constructor, and equal parts. This writes
   it out with matches and fields, which every later step knows already. A type that contains
   itself gets a recursive function, such as [equal·list·int]. Two strings are equal if they have
   the same length and the same bytes. *)
open Program

type family = { choices : (string * ty list) list; labels : label list option }

type t = {
  file : string;
  families : (string * family) list;
  mutable next : int;  (* A slot that the function doesn't use yet. *)
  made : (ty * func) list ref;  (* The recursive functions, and those that they call. *)
  whole : func;  (* The function with the comparison. *)
  apart : bool;  (* Compare every type with parts in a function of its own. *)
}

let prefix = "equal" ^ Text.inner_dot
let own (f : func) = String.starts_with ~prefix f.name

let families declarations =
  let own d =
    d.data_name, { choices = List.map (fun v -> v.variant, v.fields) d.variants; labels = d.record } in
  let list = Data ("list", [ Param 0 ]) in
  [ "option", { choices = [ "None", []; "Some", [ Param 0 ] ]; labels = None };
    "list", { choices = [ "[]", []; "::", [ Param 0; list ] ]; labels = None } ]
  @ List.map own (data_types declarations)

let simple d = d.labels = None && List.for_all (fun (_, fields) -> fields = []) d.choices

(* Does a type contain itself? *)
let recursive families name =
  let next name = match List.assoc_opt name families with
    | Some d -> List.concat_map (fun (_, fields) -> List.concat_map mentioned fields) d.choices
    | None -> [] in
  let rec reach found = function
    | [] -> found
    | name :: rest when List.mem name found -> reach found rest
    | name :: rest -> reach (name :: found) (next name @ rest) in
  List.mem name (reach [] (next name))

let rec spelled = function
  | Data (name, args) -> String.concat Text.inner_dot (name :: List.map spelled args)
  | Tuple parts -> String.concat Text.inner_dot ("tuple" :: List.map spelled parts)
  | Param _ | Arrow _ | Capability _ -> "other"

(* The name of the function that compares two values of this type. *)
let for_type ty = prefix ^ spelled ty

(* The function that compares two strings from a position on. *)
let bytes = "bytes" ^ Text.inner_dot ^ "string"
let strings_name = prefix ^ "string"

(* Does [f] only say what [=] means? The author didn't write it. *)
let meaning (f : func) = own f || f.name = bytes

let variable t span ty =
  let slot = t.next in
  t.next <- slot + 1;
  { term = Var slot; ty; span }, { shape = Bind { slot; name = "part" }; pattern_type = ty; pattern_span = span }

(* Compare two values of one type. *)
let rec same t span (a : expr) (b : expr) =
  let fail format = Issue.unsupported ~file:t.file span format in
  let bool term = { term; ty = bool; span } in
  let truth value = bool (Make ({ family = "bool"; tag = string_of_bool value }, [])) in
  let primitive family args = bool (Primitive { name = "="; family = Some family; args; wraps = false }) in
  let both a b = bool (Primitive { name = "&&"; family = None; args = [ a; b ]; wraps = false }) in
  let every = function [] -> truth true | first :: rest -> List.fold_left both first rest in
  let ty = a.ty in
  let parts = List.map2 (same t span) in
  let any = { shape = Any; pattern_type = ty; pattern_span = span } in
  let case shape body = { pattern = { any with shape }; guard = None; admitted = None; body } in
  let fresh types = List.split (List.map (variable t span) types) in
  let call () = bool (Call ((func_for t span ty).name, [ a; b ])) in
  match ty with
  | Data (("int" | "bool") as family, []) -> primitive family [ a; b ]
  | Data ("char", []) -> primitive "int" [ a; b ]
  | Data ("string", []) -> call ()
  | Tuple _ when t.apart -> call ()
  | Tuple types ->
    let xs, left = fresh types and ys, right = fresh types in
    bool (Match (a, [ case (Product left) (bool (Match (b, [ case (Product right) (every (parts xs ys)) ]))) ]))
  | Data (name, args) when List.mem_assoc name t.families ->
    let d = List.assoc name t.families in
    if simple d then primitive name [ a; b ]
    else if t.apart then call ()
    else begin
      let constructor (tag, _) = { family = name; tag } in
      let types (_, fields) = List.map (Instance.apply args) fields in
      match d.labels, d.choices with
      | Some _, _ when recursive t.families name -> call ()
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
          if recursive t.families name then call () else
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

(* The function that compares two values of this type, with a case for each constructor. *)
and func_for t span ty =
  match List.assoc_opt ty !(t.made) with
  | Some f -> f
  | None ->
    let any = { shape = Any; pattern_type = ty; pattern_span = span } in
    let slot i = { term = Var i; ty; span }, { any with shape = Bind { slot = i; name = (if i = 0 then "a" else "b") } } in
    let (a, first), (b, second) = slot 0, slot 1 in
    let name = for_type ty in
    let f =
      { t.whole with name; uid = name; span; recursive = true; arity = 0; inputs = [ ty; ty ]; output = bool; params = [ first; second ];
                     body = Expression a; labels = None; entry = false; optional = []; check = None; law = None; rules = []; public = false;
                     inside = Some (Option.value t.whole.inside ~default:t.whole.name); reach = Private; generic = None; gate = None; sites = [] } in
    t.made := (ty, f) :: !(t.made);
    if ty = string then begin
      let f, scan = strings f a b in
      (* No program can compare two values of this type, so nothing else goes by it. *)
      t.made := (ty, f) :: (Arrow [ string; string; int; bool ], scan) :: List.remove_assoc ty !(t.made);
      f
    end
    else
    let t = { t with next = 2; apart = true } in
    let expr term = { term; ty = bool; span } in
    let truth value = expr (Make ({ family = "bool"; tag = string_of_bool value }, [])) in
    let case shape body = { pattern = { any with shape }; guard = None; admitted = None; body } in
    let fresh types = List.split (List.map (variable t span) types) in
    let arm several (shape, types) =
      let xs, left = fresh types and ys, right = fresh types in
      let answer = match List.map2 (same t span) xs ys with
        | [] -> truth true
        | first :: rest ->
          List.fold_left (fun a b -> expr (Primitive { name = "&&"; family = None; args = [ a; b ]; wraps = false })) first rest in
      let miss = if several then [ case Any (truth false) ] else [] in
      case (shape left) (expr (Match (b, case (shape right) answer :: miss))) in
    let arms = match ty with
      | Tuple types -> [ arm false ((fun parts -> Product parts), types) ]
      | Data (name, args) ->
        let d = List.assoc name t.families in
        let choice (tag, fields) =
          let width = Option.map List.length d.labels in
          (fun parts -> Case { constructor = { family = name; tag }; parts; width }), List.map (Instance.apply args) fields in
        List.map (fun v -> arm (List.length d.choices > 1) (choice v)) d.choices
      | _ -> invalid_arg "Equality.func_for" in
    let f = { f with body = Expression (expr (Match (a, arms))) } in
    (* It is finished after those that it calls. *)
    t.made := (ty, f) :: List.remove_assoc ty !(t.made);
    f

(* The function [f] for two strings [a] and [b], and the one that goes through the bytes. That one
   tests its position against both strings, so it needs no rule about where it is. *)
and strings f a b =
  let make ty term = { a with term; ty } in
  let number n = make int (Integer (Z.of_int n)) and position = make int (Var 2) in
  let primitive ?family ty name args = make ty (Primitive { name; family; args; wraps = false }) in
  let compare_ name x y = primitive ~family:"int" bool name [ x; y ] in
  let both x y = primitive bool "&&" [ x; y ] in
  let length s = primitive int "Iarray.length" [ s ] and byte s = primitive char "Iarray.get" [ s; position ] in
  let inside = both (compare_ "<=" (number 0) position) (both (compare_ "<" position (length a)) (compare_ "<" position (length b))) in
  let scan from = make bool (Call (bytes, [ a; b; from ])) in
  let next = both (compare_ "=" (byte a) (byte b)) (scan (primitive int "+" [ position; number 1 ])) in
  let truth = make bool (Make ({ family = "bool"; tag = "true" }, [])) in
  let third = { shape = Bind { slot = 2; name = "position" }; pattern_type = int; pattern_span = a.span } in
  { f with recursive = false; body = Expression (both (compare_ "=" (length a) (length b)) (scan (number 0))) },
  { f with name = bytes; uid = bytes; inputs = f.inputs @ [ int ]; params = f.params @ [ third ];
           body = Expression (make bool (If (inside, next, truth))) }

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
  named a (fun a -> named b (fun b -> same t span a b))

let rec expression t (e : expr) =
  let e = map_children (expression t) e in
  match e.term with
  | Primitive { name = ("=" | "<>") as name; family = None; args = [ a; b ]; _ } ->
    let equal = compare t e.span a b in
    if name = "=" then equal
    else { e with term = Primitive { name = "not"; family = None; args = [ equal ]; wraps = false } }
  | _ -> e

(* A function and those that it needs, unless [made] has them. *)
let func ~file families made f =
  let known = !made in
  let t = { file; families; next = unused_slot f; made; whole = f; apart = false } in
  let f = { f with body = map_body (expression t) f.body } in
  List.rev_map snd (List.filter (fun (ty, _) -> not (List.mem_assoc ty known)) !made) @ [ f ]

let prepare ~file declarations =
  let families = families declarations and made = ref [] in
  let one = function Function_def f -> List.map (fun f -> Function_def f) (func ~file families made f) | d -> [ d ] in
  List.concat_map one declarations
