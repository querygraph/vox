(* The types that a value next to machine arithmetic can have. A value is a scalar, or it has a
   constructor with parts. A record or a tuple has only one constructor, so its parts can be
   read at any time. Those of an option, an enumeration or a variant need a match first. *)
open Program

(* The declared types that can be used. Each block has types that need each other, and comes after
   those that it mentions. *)
type t = data list list

let builtin name arity variants record =
  let variant (variant, fields) = { variant; fields; variant_span = Standard.nowhere } in
  { data_name = name; type_name = name; owner = None; data_arity = arity; data_span = Standard.nowhere; data_public = true;
    variants = List.map variant variants; record }

let option = builtin "option" 1 [ "None", []; "Some", [ Param 0 ] ] None

let list = builtin "list" 1 [ "[]", []; "::", [ Param 0; Data ("list", [ Param 0 ]) ] ] None

let widest = 4

let tuple n =
  let part i = { label = string_of_int i; label_uid = "" } in
  builtin (Text.indexed "tuple" n) n [ "", List.init n (fun i -> Param i) ] (Some (List.init n part))

(* The declaration of a type, with its type arguments. *)
let find layouts = function
  | Data ("option", args) -> Some (option, args)
  | Data ("list", args) -> Some (list, args)
  | Tuple parts -> Some (tuple (List.length parts), parts)
  | Data (name, args) -> Option.map (fun d -> d, args) (List.find_map (List.find_opt (fun d -> d.data_name = name)) layouts)
  | _ -> None

let enumeration d =
  d.record = None && d.data_arity = 0 && d.variants <> [] && List.for_all (fun v -> v.fields = []) d.variants

(* The constructors of a type, each with the types of its parts. *)
let constructors layouts ty =
  let of_data (d, args) = List.map (fun v -> v.variant, List.map (Instance.apply args) v.fields) d.variants in
  Option.map of_data (find layouts ty)

(* The parts of a record or a tuple. *)
let fields layouts ty =
  match find layouts ty, constructors layouts ty with
  | Some ({ record = Some _; _ }, _), Some [ (_, fields) ] -> Some fields
  | _ -> None

(* The constructors that a match has to tell apart. *)
let choices layouts ty = if fields layouts ty = None then constructors layouts ty else None

let is_enumeration layouts ty = match find layouts ty with Some (d, _) -> enumeration d | None -> false
let labels layouts ty = match find layouts ty with Some ({ record = Some labels; _ }, _) -> List.map (fun l -> l.label) labels | _ -> []
let tag layouts ty = match constructors layouts ty with Some ((tag, _) :: _) -> tag | _ -> invalid_arg "Layouts.tag"

(* Can a match find such a value without knowing its constructor? An option that is an input or
   an element has a case of its own from the start. *)
let rec unknown ?(top = true) layouts ty =
  match ty, fields layouts ty with
  | Data ("option", [ t ]), _ -> (not top) || unknown ~top:false layouts t
  | _, Some types -> List.exists (unknown ~top:false layouts) types
  | _, None -> choices layouts ty <> None

let rec supported layouts t =
  Fragment.scalar t
  || match t with
  | Tuple parts -> List.length parts <= widest && List.for_all (supported layouts) parts
  | t when Fragment.array t -> supported layouts (Fragment.element t)
  | Data (_, args) -> find layouts t <> None && List.for_all (supported layouts) args
  | _ -> false

(* A function can only be an argument, and the proof knows nothing about it. *)
let is_function = function Arrow _ -> true | _ -> false

(* The type itself, for any types in place of its parameters. *)
let general d = Data (d.data_name, List.init d.data_arity (fun i -> Param i))

let block layouts d = Option.value (List.find_opt (fun block -> List.memq d block) layouts) ~default:[ d ]

(* The type in a [block] that a field has, if a value of the block can contain others this way. *)
let member block field = List.find_opt (fun d -> field = general d) block
let inside_out block = List.exists (fun d -> List.exists (fun v -> List.exists (fun t -> member block t <> None) v.fields) d.variants) block

(* Can a value of this type contain another one? *)
let recursive layouts ty = match find layouts ty with Some (d, _) -> inside_out (block layouts d) | None -> false

(* Can [part] have the type [whole] inside, where a value of [whole] has such a part? *)
let returns layouts ~whole part =
  match find layouts whole, find layouts part with
  | Some (d, args), Some (other, args') -> args = args' && List.memq other (block layouts d) && inside_out (block layouts d)
  | _ -> false

(* The types of a block, each after one whose value can start its own: some constructor only needs
   those before it. A type that is missing has no values. *)
let grounded block =
  let rec grow known =
    let has t = match member block t with Some d -> List.memq d known | None -> true in
    let ready d = (not (List.memq d known)) && List.exists (fun v -> List.for_all has v.fields) d.variants in
    match List.find_opt ready block with Some d -> grow (known @ [ d ]) | None -> known in
  grow []

let inhabited block = List.length (grounded block) = List.length block

(* The constructors that lead to a smallest value. *)
let smallest layouts ty =
  match find layouts ty with
  | None -> []
  | Some (d, _) ->
    let block = block layouts d in
    let rec before = function other :: rest when other != d -> other :: before rest | _ -> [] in
    let known = before (grounded block) in
    let has t = match member block t with Some d -> List.memq d known | None -> true in
    List.filter_map (fun v -> if List.for_all has v.fields then Some v.variant else None) d.variants

(* A block can mention those before it, and itself if it has values. *)
let make declarations =
  let needs d = List.concat_map (fun v -> List.concat_map mentioned v.fields) d.variants in
  let add layouts block =
    let field t = member block t <> None || supported layouts t in
    let plain d = d.record = None && d.data_arity = (List.hd block).data_arity in
    let fields = List.for_all (fun d -> List.for_all (fun v -> List.for_all field v.fields) d.variants) block in
    if fields && ((not (inside_out block)) || (List.for_all plain block && inhabited block)) then layouts @ [ block ] else layouts in
  List.fold_left add [] (Blocks.sort ~name:(fun d -> d.data_name) ~needs (data_types declarations))

(* The blocks of declared types that a function uses, each after those that it mentions. *)
let used layouts f =
  let rec add found t =
    let found = match t with Data (_, args) | Tuple args | Arrow args -> List.fold_left add found args | _ -> found in
    match find layouts t with
    | Some (d, _) when (List.exists (fun block -> List.memq d block) layouts || d == list) && not (List.exists (fun block -> List.memq d block) found) ->
      let block = block layouts d in
      let fields = List.concat_map (fun d -> List.concat_map (fun v -> v.fields) d.variants) block in
      List.fold_left add found (List.filter (fun t -> member block t = None) fields) @ [ block ]
    | _ -> found in
  List.fold_left add [] (List.map Fragment.element (Fragment.types f))

(* Does a function use a declared type with such a type inside? *)
let inside layouts test f =
  List.exists (fun d -> List.exists (fun v -> List.exists (Fragment.exists_type test) v.fields) d.variants) (List.concat (used layouts f))

let mentions layouts test f = Fragment.mentions test f || inside layouts test f

let characters layouts = mentions layouts (fun t -> t = char || t = string)

(* How AnTT reads a part of a record or a tuple. *)
let projection ty i =
  match ty with
  | Tuple parts -> Text.indexed (Text.indexed "Tuple.part" (List.length parts)) i
  | Data (name, _) -> Text.indexed "field" i ^ name
  | _ -> invalid_arg "Layouts.projection"

(* The condition that every integer in a value fits, as a function of the two limits and the
   value. There is none if the value has no integers. A type with parameters takes a condition
   for each of them. *)
type condition = Named of string | Applied of { name : string; types : ty list; conditions : condition option list }

let parameter = Text.indexed "P"

(* In a declaration, [generic], a parameter has the condition that the type is given for it. *)
(* A value can contain others of its block, and those decide nothing new. *)
let rec condition ?(generic = false) layouts ty =
  let condition = condition ~generic layouts in
  let limited (d, args) =
    let block = block layouts d in
    let field t = member block t = None && condition (Instance.apply args t) <> None in
    List.exists (fun d -> List.exists (fun v -> List.exists field v.fields) d.variants) block in
  if ty = int then Some (Named "Machine.Fits")
  else if ty = char then Some (Named "Characters.Fits")
  else if ty = Data ("option", [ int ]) then Some (Named "Choice.valid")
  else
    match ty, find layouts ty with
    | Param i, _ when generic -> Some (Named (parameter i))
    | t, _ when Fragment.array t ->
      let element = Fragment.element t in
      Some (Applied { name = "Machine.Cells"; types = [ element ]; conditions = [ condition element ] })
    | _, Some (_, args as found) when limited found ->
      let name = match ty with
        | Data ("option", _) -> "Choice.holds"
        | Tuple parts -> Text.indexed "Tuple.fits" (List.length parts)
        | Data (name, _) -> "fits₀" ^ name
        | _ -> assert false in
      Some (if args = [] then Named name else Applied { name; types = args; conditions = List.map condition args })
    | _ -> None

let rec spell = function
  | None -> "Machine.free"
  | Some (Named name) -> name
  | Some (Applied { name; conditions; _ }) -> Text.app name (List.map spell conditions)

let validity ?generic layouts ty = Option.map (fun c -> spell (Some c)) (condition ?generic layouts ty)

(* What a parameter can be: such a value, or a function whose results have no integers. Those of a
   function could be too large, and nothing would say so. *)
let parameter_type layouts ty =
  supported layouts ty
  || match ty with
     | Arrow parts -> List.for_all (supported layouts) parts && condition layouts (List.nth parts (List.length parts - 1)) = None
     | _ -> false

(* The parts of a constructor as the declaration has them, for a type that is written as [field] there. *)
let declared layouts field ty tag =
  let d, _ = Option.get (find layouts ty) in
  let fields = (List.find (fun v -> v.variant = tag) d.variants).fields in
  match Option.map (find layouts) field with
  | Some (Some (_, args)) -> List.map (Instance.apply args) fields
  | _ -> fields

(* Does the condition on a value say something about such a part? *)
let covered layouts field = condition ~generic:true layouts field <> None

(* That condition is a product, unless it covers one part only. Take a proof apart. *)
let parts_fit layouts ty tag proof =
  let covered = List.map (covered layouts) (declared layouts None ty tag) in
  let several = List.length (List.filter Fun.id covered) > 1 in
  let rec go i = function
    | [] -> []
    | false :: rest -> None :: go i rest
    | true :: rest -> Some (if several then Printf.sprintf "%s.%d" proof i else proof) :: go (i + 1) rest in
  go 0 covered

(* A proof for every value of a type without integers, from the same for its parameters. *)
let always_from inside = function
  | Data ("option", args) -> Text.app "Choice.always" (List.map inside args)
  | Tuple parts -> Text.app (Text.indexed "Tuple.always" (List.length parts)) (List.map inside parts)
  | Data (name, (_ :: _ as args)) -> Text.app ("always₀" ^ name) (List.map inside args)
  | _ -> "Machine.unlimited"

let rec always field = always_from always field
