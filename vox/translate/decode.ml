open Program
module J = Yojson.Safe.Util

type target = { int_bits : int; array_limit : Z.t }

type signature = { declarations : Program.declaration list; signature_target : target option }

type report = {
  declarations : Program.declaration list;
  signature : signature option;
  selected : bool;
  target : target option;
  libraries : report list;
  compiled : Yojson.Safe.t;
}

let get = J.member
let text name j = J.to_string (get name j)
let number name j = J.to_int (get name j)
let list name f j = match get name j with `Null -> [] | items -> List.map f (J.to_list items)
let maybe name f j = match get name j with `Null -> None | value -> Some (f value)

let span j : span =
  let position j : Issue.position =
    match J.to_list j with
    | [ line; column ] -> { line = J.to_int line; column = J.to_int column }
    | _ -> failwith "expected a position" in
  match J.to_list j with
  | [ first; last ] -> { first = position first; last = position last }
  | _ -> failwith "expected a span"

let at j = span (get "span" j)

let rec ty j =
  match J.to_list j with
  | [ `String "param"; `Int i ] -> Param i
  | `String "data" :: `String name :: args -> Data (name, List.map ty args)
  | `String "arrow" :: parts -> Arrow (List.map ty parts)
  | `String "tuple" :: parts -> Tuple (List.map ty parts)
  | [ `String "capability"; `String name ] -> Capability name
  | _ -> failwith "unexpected type in the typed program"

let whole = function `Int n -> Z.of_int n | `Intlit n -> Z.of_string n | _ -> failwith "expected an integer"

let constructor j = { family = text "family" j; tag = text "name" j }

let rec pattern j =
  let shape =
    match text "op" j with
    | "any" when get "type" j = `Null -> Omitted
    | "any" -> Any
    | "bind" -> Bind { slot = number "slot" j; name = text "name" j }
    | "alias" -> Alias (pattern (get "pattern" j), pattern (get "binder" j))
    | "or" -> Or (pattern (get "left" j), pattern (get "right" j))
    | "tuple" -> Product (list "args" pattern j)
    | "construct" ->
      Case { constructor = constructor j; parts = list "args" pattern j; width = maybe "width" J.to_int j }
    | op -> failwith ("unknown pattern " ^ op) in
  { shape; pattern_type = (if shape = Omitted then Tuple [] else ty (get "type" j)); pattern_span = at j }

let labels j = List.map (J.to_option J.to_string) (J.to_list j)

let rec expr j =
  let args () = list "args" expr j in
  let sub name = expr (get name j) in
  let term =
    match text "op" j with
    | "var" -> Var (number "slot" j)
    | "integer" ->
      Integer (whole (get "value" j))
    | "text" -> Text (String.of_seq (List.to_seq (list "codes" (fun c -> Char.chr (J.to_int c)) j)))
    | "negation" -> Not
    | "reference" -> Function (text "name" j)
    | "lambda" -> Lambda (pattern (get "pattern" j), sub "body")
    | "lambda_cases" -> Cases (list "cases" case j)
    | "let" -> Let (pattern (get "pattern" j), sub "value", sub "body")
    | "match" -> Match (sub "subject", list "cases" case j)
    | "if" -> (match args () with [ a; b; c ] -> If (a, b, c) | _ -> failwith "if")
    | "construct" -> Make (constructor j, args ())
    | "tuple" -> Pair (args ())
    | "record" ->
      let field = function `Null -> None | value -> Some (expr value) in
      Record { base = maybe "base" expr j; fields = list "args" field j; record = constructor j; width = number "width" j }
    | "field" ->
      Field { base = sub "base"; index = number "index" j; label = text "label" j; uid = text "uid" j;
              record = constructor j; width = number "width" j }
    | "call" ->
      (match maybe "scheduleLabels" labels j with
       | None -> Call (text "name" j, args ())
       | Some labels -> Schedule_call { callee = text "name" j; args = args (); labels; settings = [] })
    | "apply" -> Apply (number "slot" j, args ())
    | "import" -> Import { unit_name = text "unit" j; name = text "name" j; uid = text "uid" j; args = args () }
    | "primitive" ->
      let name = text "name" j and args = args () in
      let logical = List.assoc_opt name [ "not", 1; "&&", 2; "||", 2 ] in
      if Option.fold ~none:false ~some:(( <> ) (List.length args)) logical then
        failwith ("wrong number of operands for " ^ name);
      Primitive { name; family = maybe "family" J.to_string j; args; wraps = get "wrap" j <> `Null }
    | "min_int" -> Smallest
    | "max_int" -> Largest
    | "empty_option" -> Empty_option
    | "assert" ->
      (match args () with
       | [ test; body ] -> Assert { test; check = span (get "check" j); callee = maybe "callee" J.to_string j; body }
       | _ -> failwith "assert")
    | "unreachable" -> Unreachable { test = sub "test"; check = span (get "check" j) }
    | "invalid_arg" ->
      let message = String.concat "" (list "bytes" (fun b -> String.make 1 (Char.chr (J.to_int b))) j) in
      Raise { name = "Invalid_argument"; message = Some message }
    | "raise" -> Raise { name = text "name" j; message = None }
    | "init" | "tabulate" | "fold" | "search" as op ->
      Traverse { operation = operation op j; declaration = text "uid" j; length = sub "length";
                 index = pattern (get "index" j); body = sub "body" }
    | op -> failwith ("unknown operation " ^ op) in
  { term; ty = ty (get "type" j); span = at j }

and operation op j =
  let sub name = expr (get name j) in
  let setting name =
    match get name j with
    | `Int _ | `Intlit _ as n -> Fixed (whole n)
    | e -> Given (expr e) in
  let schedule call =
    { jobs = setting "jobs"; grain = setting "grain"; pool = maybe "pool" expr j; scheduler = text "uid" call; place = at call } in
  match op, get "operation" j with
  | "init", _ -> Parallel (schedule j)
  | "fold", _ ->
    Fold { accumulator = pattern (get "accumulator" j); seed = sub "seed"; counter = get "cell" j <> `Null }
  | "search", `String "Iarray.find_index" -> Search First_index
  | "search", `String "Iarray.find_opt" -> Search First_item
  | "search", `String "Iarray.exists" -> Search Any
  | "search", `String "Iarray.for_all" -> Search All
  | "tabulate", `String "Array.set" ->
    Fill { initial = sub "initial"; ranges = maybe "ranges" schedule j }
  | "tabulate", _ -> Tabulate
  | _ -> failwith "unknown array operation"

and case j =
  { pattern = pattern (get "pattern" j); guard = maybe "guard" expr j; admitted = maybe "admitted" expr j;
    body = expr (get "body" j) }

let rule j = { predicate = text "name" j; rule_file = maybe "file" J.to_string j; rule_span = at j; types = None; universal = false }

(* A signature has the types of a function without its body. *)
let func j =
  let rules = List.filter_map (fun (kind, name) -> Option.map (fun r -> kind, r) (maybe name rule j)) rule_kinds in
  let body =
    match get "body" j with
    | `Null -> Function_cases (list "cases" case j)
    | body -> Expression (expr body) in
  { name = text "name" j; owner = None; uid = text "uid" j; span = at j;
    recursive = Option.value (maybe "recursive" J.to_bool j) ~default:false;
    arity = number "arity" j; inputs = list "inputs" ty j; output = ty (get "output" j);
    params = list "params" pattern j; body;
    labels = maybe "scheduleLabels" labels j;
    entry = false;
    optional = Option.value (maybe "optional" labels j) ~default:[];
    check = maybe "check" (fun s -> None, span s) j; law = maybe "law" span j;
    rules; public = get "inside" j = `Null; inside = maybe "inside" Yojson.Safe.Util.to_string j; reach = Reachable; generic = None; gate = None; sites = [] }

let data j =
  let variant j = { variant = text "name" j; fields = list "fields" ty j; variant_span = at j } in
  let label j = { label = text "name" j; label_uid = text "uid" j } in
  { data_name = text "name" j; type_name = text "name" j; owner = None; data_arity = number "arity" j; data_span = at j;
    data_public = true; variants = list "constructors" variant j;
    record = maybe "labels" (fun l -> List.map label (J.to_list l)) j }

let declaration j =
  match text "kind" j with
  | "data" -> Data_type (data j)
  | "function" -> Function_def (func j)
  | kind -> failwith ("unknown declaration " ^ kind)

let target j =
  match get "intBits" j, get "arrayLimit" j with
  | `Int int_bits, limit when limit <> `Null -> Some { int_bits; array_limit = whole limit }
  | _ -> None

(* The reader lists the functions that another file can't call with values of its own. *)
let reached j declaration =
  match declaration with
  | Function_def f ->
    let reach = match get "reach" j with
      | `Null -> Reachable
      | listed ->
        match get f.name listed with
        | `Null -> Reachable
        | `String "abstract" -> Abstract
        | `String "private" -> Private
        | _ -> failwith ("unexpected reach of " ^ f.name) in
    Function_def { f with reach }
  | Data_type _ -> declaration

let rec recorded j =
  let signature j = { declarations = list "declarations" declaration j; signature_target = target j } in
  { declarations = List.map (reached j) (list "declarations" declaration j);
    signature = maybe "signature" signature j;
    selected = get "selection" j <> `Null;
    target = target j;
    libraries = list "libraries" recorded j; compiled = j }

(* A caller writes a type of a library with the name of its unit in front. *)
let report j =
  let r = recorded j in
  let foreign (library : report) =
    let unit_name = text "unit" library.compiled in
    List.map (fun (a, b) -> unit_name ^ "." ^ a, unit_name ^ "." ^ b) (Type_names.shared library.declarations) in
  let foreign = List.concat_map foreign r.libraries in
  let rename (r : report) =
    let names = Type_names.shared r.declarations @ foreign in
    let all = List.map (Rename.(declaration (types (fun name -> Option.value (List.assoc_opt name names) ~default:name)))) in
    if names = [] then r
    else { r with declarations = all r.declarations;
                  signature = Option.map (fun (s : signature) -> { s with declarations = all s.declarations }) r.signature } in
  let exported r (f : func) =
    f.public
    (* A function that the selection leaves out can call this one too. *)
    && (r.selected || f.reach <> Private)
    && match if r.selected then None else r.signature with
      | None -> true
      | Some s -> List.exists (function Function_def g -> g.name = f.name | Data_type _ -> false) s.declarations in
  (* Memory ends before a count of elements comes near [max_int], if integers have 63 bits: see [Counts]. With
     fewer, a sum of counts stays an addition that can overflow. *)
  let counted (r : report) =
    match r.target with
    | Some { int_bits; _ } when int_bits <> 63 -> r.declarations
    | _ -> Counts.declarations ~exported:(exported r) r.declarations in
  let read r = let r = rename r in { r with declarations = Loops_apart.declarations (List.map Pieces.declaration (counted r)) } in
  { (read r) with libraries = List.map read r.libraries }
