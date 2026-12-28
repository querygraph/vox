(* Inputs that are likely to show a difference or a failure: the smallest and largest integers,
   the constants of the program, and short arrays. *)
open Program

(* The strings that a function compares with. The reader has turned each comparison into tests of
   the length and of every character. *)
let texts f =
  let rec tests e =
    match e.term with
    | Primitive { name = "&&"; args = [ a; b ]; _ } -> tests a @ tests b
    | Primitive { name = "="; args = [ { term = Primitive { name = "Iarray.length"; args = [ { term = Var x; _ } ]; _ }; _ }; { term = Integer n; _ } ]; _ } ->
      [ x, `Length n ]
    | Primitive { name = "="; args = [ { term = Primitive { name = "Iarray.get"; args = [ { term = Var x; _ }; { term = Integer i; _ } ]; _ }; _ }; { term = Integer c; ty; _ } ]; _ }
      when ty = char -> [ x, `Character (i, c) ]
    | _ -> [] in
  let text tests = function
    | x, `Length n when Z.sign n >= 0 && Z.lt n (Z.of_int 256) ->
      let at i = List.find_map (function y, `Character (j, c) when y = x && Z.equal j (Z.of_int i) -> Some (Char.chr (Z.to_int c)) | _ -> None) tests in
      let found = List.init (Z.to_int n) at in
      if List.mem None found then None else Some (String.of_seq (List.to_seq (List.filter_map Fun.id found)))
    | _ -> None in
  List.concat_map (fun e -> let tests = tests e in List.filter_map (text tests) tests) (expressions f)

(* The integers that these functions mention. *)
let literals functions =
  let literal e = match e.term with Integer n when e.ty = int -> Some n | _ -> None in
  List.sort_uniq Z.compare (List.concat_map (fun f -> List.filter_map literal (expressions f)) functions)

(* The functions with these names, and all that they call. *)
let reach functions names =
  let find name = List.find_opt (fun (f : func) -> f.name = name) functions in
  let rec grow found = function
    | [] -> List.rev found
    | name :: rest ->
      match find name with
      | Some f when not (List.memq f found) -> grow (f :: found) (calls f @ rest)
      | _ -> grow found rest in
  grow [] names

(* What a proof about [p] can mention: the functions that [p] and its rules use. With [~lemmas], also
   those of each earlier property that shares a function that calls itself with them. *)
let near ?(lemmas = false) functions (p : func) =
  let about (f : func) = reach functions (f.name :: List.map (fun (_, r) -> r.predicate) f.rules) in
  let own = about p in
  let rec earlier = function
    | [] -> []
    | (f : func) :: _ when f.name = p.name -> []
    | f :: rest -> f :: earlier rest in
  let shares (f : func) = f.recursive && List.exists (fun (g : func) -> g.name = f.name) own in
  let help (f : func) =
    let used = if f.check <> None && f.inside = None then about f else [] in
    if List.exists shares used then List.map (fun (f : func) -> f.name) used else [] in
  if not lemmas then own
  else reach functions (List.map (fun (f : func) -> f.name) own @ List.concat_map help (earlier functions))

(* Different steps through the columns, so that equal parts and different ones both occur. *)
let rows columns =
  let columns = List.map Array.of_list columns in
  let height = List.fold_left (fun n column -> max n (Array.length column)) 0 columns in
  let row step i =
    let pick j column = column.((i * (1 + (j * step))) mod Array.length column) in
    List.mapi pick columns in
  if columns = [] then [ [] ] else List.concat_map (fun step -> List.init height (row step)) (if List.length columns = 1 then [ 0 ] else [ 0; 1; 2 ])

(* How often a list or a tree can contain another one. *)
let deepest = 3

(* A sum or a counter needs the same element more than once to get anywhere. *)
let most_repeated = 12
let repeated ?(from = 2) items make =
  List.concat_map (fun n -> List.map (make n) (List.filteri (fun i _ -> i < most_repeated) items)) (List.filter (fun n -> n >= from) [ 1; 2; 3; 4 ])

(* A string that is longer than this makes an example hard to read. *)
let longest = 16

(* A list that is split in two is only interesting if both halves have a few different elements. *)
let mixed items make =
  let items = Array.of_list (List.filteri (fun i _ -> i < 4) items) in
  let count = Array.length items in
  let one n (start, step) = make (List.init n (fun i -> items.((start + (i * step) + (i * i / 3)) mod count))) in
  if count < 2 then [] else List.concat_map (fun n -> List.map (one n) [ 0, 1; 1, 1; 1, 3; 2, 1; 3, 3 ]) [ 4; 5 ]

(* So many values of one type are enough. A list of pairs with trees would have hundreds of thousands.
   The small ones come first, so keep half from there and spread the others over the rest. *)
let limit = 800
let spread values =
  let count = List.length values and half = limit / 2 in
  if count <= limit then values
  else
    let values = Array.of_list values in
    List.init limit (fun i -> values.(if i < half then i else half + ((i - half) * (count - half) / half)))

(* Values that are likely to tell two programs apart. Types that a function leaves open are Booleans. *)
let rec values ?(depth = deepest) (target : Target.t) ~literals ~texts layouts ty : Native.value list =
  let sub t = values ~depth:(if Layouts.returns layouts ~whole:ty t then depth - 1 else deepest) target ~literals ~texts layouts t in
  spread @@ match ty with
  | Data ("int", []) ->
    let near n = [ Z.pred n; n; Z.succ n ] in
    let edges n = [ n; Z.neg n; Z.sub target.maximum n; Z.add target.minimum n ] in
    let fits n = Z.geq n target.minimum && Z.leq n target.maximum in
    let all = List.concat_map near ([ Z.zero; target.minimum; target.maximum ] @ List.concat_map edges literals) in
    let nearest a b = compare (Z.abs a, Z.sign b) (Z.abs b, Z.sign a) in
    List.map (fun n -> Native.Integer n) (List.sort_uniq nearest (List.filter fits all))
  | Data ("char", []) ->
    let code n = Z.sign n >= 0 && Z.lt n (Z.of_int 256) in
    let codes = [ 0; 32; 97; 255 ] @ List.map Z.to_int (List.filter code literals) in
    List.map (fun c -> Native.Character (Char.chr c)) (List.sort_uniq compare codes)
  | ty when Fragment.array ty ->
    let items = sub (Fragment.element ty) in
    let count = List.length items in
    (* Go through all the items, whatever their number. *)
    let step = if count mod 5 = 0 then 1 else 5 in
    let array n first : Native.value =
      let cell i = Z.of_int i, List.nth items ((first + (i * step)) mod count) in
      Array { length = Z.of_int n; default = List.hd items; cells = List.init n cell } in
    let known = if ty = string then List.map Native.text texts else [] in
    let same n item : Native.value = Array { length = Z.of_int n; default = item; cells = [] } in
    (* A program that mentions 4 may want a string of 4 characters. *)
    let own = List.filter (fun n -> Z.gt n (Z.of_int 3) && Z.leq n (Z.of_int longest)) literals in
    let sizes = [ 1; 2; 3 ] @ List.map Z.to_int (if ty = string then own else []) in
    (array 0 0 :: known) @ List.concat_map (fun n -> List.init (min count 6) (array n)) sizes @ repeated items same
  | Arrow parts ->
    let arity = List.length parts - 1 in
    let results = sub (List.nth parts arity) in
    let a = List.hd results in
    (* A few values of each argument. *)
    let at place = List.map (fun special -> place, special) (List.filteri (fun i _ -> i < 4) (sub (List.nth parts place))) in
    let special = List.concat (List.init arity at) in
    let always usual = Native.Function { usual; except = None; arity } in
    let one (usual, other) = List.map (fun (place, special) -> Native.Function { usual; except = Some { place; special; other }; arity }) special in
    (match List.filter (( <> ) a) results with
     | [] -> [ always a ]
     | b :: _ -> always a :: always b :: List.concat_map one [ a, b; b, a ])
  | ty ->
    match Layouts.fields layouts ty, Layouts.choices layouts ty with
    | Some types, _ ->
      List.map (Native.build layouts ty (Layouts.tag layouts ty)) (rows (List.map sub types))
    | None, Some constructors ->
      let constructors = if depth > 0 then constructors else List.filter (fun (tag, _) -> List.mem tag (Layouts.smallest layouts ty)) constructors in
      let some = List.concat_map (fun (tag, types) -> List.map (Native.build layouts ty tag) (rows (List.map sub types))) constructors in
      (* A list has one constructor without anything and one with an element and a list. *)
      (match constructors with
       | [ (nil, []); (cons, [ item; rest ]) ] when depth = deepest && rest = ty && item <> ty ->
         let link item rest = Native.build layouts ty cons [ item; rest ] in
         let all items = List.fold_right link items (Native.build layouts ty nil []) in
         let items = sub item in
         some @ repeated ~from:1 items (fun n item -> all (List.init n (fun _ -> item))) @ mixed items all
       | _ -> some)
    | None, None -> [ Boolean false; Boolean true ]

(* At most [limit] combinations, spread over all of them. *)
let choose columns limit =
  let total = List.fold_left (fun n column -> min 1_000_000 (n * List.length column)) 1 columns in
  let arrays = List.map Array.of_list columns in
  let nth k =
    let pick (k, row) column = k / Array.length column, column.(k mod Array.length column) :: row in
    List.rev (snd (List.fold_left pick (k, []) arrays)) in
  List.init (min total limit) (fun i -> nth (if total <= limit then i else i * 7919 mod total))

(* All combinations if there are few of them. Otherwise half of the choice is among the first
   samples of each type, where a small integer is often a position in a small array. *)
let combinations columns =
  if List.fold_left (fun n column -> min (limit + 1) (n * List.length column)) 1 columns <= limit then choose columns limit
  else choose (List.map (List.filteri (fun i _ -> i < 5)) columns) (limit / 2) @ choose columns (limit / 2)

let rec occurs part (value : Native.value) =
  let within = List.exists (fun value -> occurs part value) in
  value = part
  || match value with
     | Integer _ | Boolean _ | Character _ | Function _ | Optional None -> false
     | Constructor (_, values) | Together values -> within values
     | Optional (Some value) -> occurs part value
     | Record fields -> within (List.map snd fields)
     | Array { default; cells; length } -> within (List.map snd cells) || (Z.gt length (Z.of_int (List.length cells)) && occurs part default)

(* Combinations in which one input is a part of another. A search for a ticket is only interesting if
   the ticket is in the list, and that is rare by chance. *)
let meetings columns =
  let first n = List.filteri (fun i _ -> i < n) in
  let columns = List.map (first 60) columns in
  let meet i j =
    let parts = first 12 (List.nth columns i) in
    let pairs = List.concat_map (fun whole -> List.filter_map (fun part -> if part <> whole && occurs part whole then Some (part, whole) else None) parts) (List.nth columns j) in
    let others = List.mapi (fun k column -> if k = i || k = j then [ List.hd column ] else first 5 column) columns in
    let place (part, whole) = List.mapi (fun k value -> if k = i then part else if k = j then whole else value) in
    let rows = choose others 10 in
    List.concat_map (fun pair -> List.map (place pair) rows) pairs in
  let positions = List.mapi (fun i _ -> i) columns in
  if List.exists (( = ) []) columns then []
  else List.concat_map (fun i -> List.concat_map (fun j -> if i = j then [] else first (limit / 2) (meet i j)) positions) positions

(* Combinations in which only one input is unusual. *)
let single columns =
  let vary i column = List.map (fun value -> List.mapi (fun j other -> if i = j then value else List.hd other) columns) column in
  if List.exists (( = ) []) columns then [] else List.concat (List.mapi vary columns)

let inputs target ~literals layouts f =
  let texts = List.sort_uniq compare (List.filter (( <> ) "") (texts f)) in
  let columns = List.map (values target ~literals ~texts layouts) f.inputs in
  combinations columns @ meetings columns @ if List.length columns < 2 then [] else single columns
