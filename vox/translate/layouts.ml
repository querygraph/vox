(* The types that a value next to machine arithmetic can have. A value is a scalar, or it has a
   constructor with parts. A record or a tuple has only one constructor, so its parts can be
   read at any time. Those of an option, an enumeration or a variant need a match first. *)
open Program

type t = data list  (* The declared types that can be used, in the order of their declaration. *)

let nowhere : span = { first = { line = 0; column = 0 }; last = { line = 0; column = 0 } }

let builtin name arity variants record =
  let variant (variant, fields) = { variant; fields; variant_span = nowhere } in
  { data_name = name; type_name = name; owner = None; data_arity = arity; data_span = nowhere; data_public = true;
    variants = List.map variant variants; record }

let option = builtin "option" 1 [ "None", []; "Some", [ Param 0 ] ] None

let widest = 4

let tuple n =
  let part i = { label = string_of_int i; label_uid = "" } in
  builtin (Text.indexed "tuple" n) n [ "", List.init n (fun i -> Param i) ] (Some (List.init n part))

(* The declaration of a type, with its type arguments. *)
let find layouts = function
  | Data ("option", args) -> Some (option, args)
  | Tuple parts -> Some (tuple (List.length parts), parts)
  | Data (name, args) -> Option.map (fun d -> d, args) (List.find_opt (fun d -> d.data_name = name) layouts)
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
  | Data ("iarray", _) -> false
  | Data (_, args) -> find layouts t <> None && List.for_all (supported layouts) args
  | _ -> false

(* A type can mention only those before it, so none of these contains itself. *)
let make declarations =
  let add layouts d = if d.data_arity = 0 && List.for_all (fun v -> List.for_all (supported layouts) v.fields) d.variants then layouts @ [ d ] else layouts in
  List.fold_left add [] (data_types declarations)

(* The declared types that a function uses, each after those that it mentions. *)
let used layouts f =
  let rec add found t =
    let found = match t with Data (_, args) | Tuple args -> List.fold_left add found args | _ -> found in
    match find layouts t with
    | Some (d, _) when List.memq d layouts && not (List.memq d found) ->
      List.fold_left (fun found v -> List.fold_left add found v.fields) found d.variants @ [ d ]
    | _ -> found in
  List.fold_left add [] (List.map Fragment.element (Fragment.types f))

(* How AnTT reads a part of a record or a tuple. *)
let projection ty i =
  match ty with
  | Tuple parts -> Text.indexed (Text.indexed "Tuple.part" (List.length parts)) i
  | Data (name, _) -> Text.indexed "field" i ^ name
  | _ -> invalid_arg "Layouts.projection"

(* The condition that every integer in a value fits, as a function of the two limits and the
   value. There is none if the value has no integers. That of an option or a tuple takes the
   conditions of its parts. *)
type condition = Named of string | Applied of { name : string; types : ty list; conditions : condition option list }

let rec condition layouts ty =
  if ty = int then Some (Named "Machine.Fits")
  else if ty = char then Some (Named "Characters.Fits")
  else if ty = Data ("option", [ int ]) then Some (Named "Choice.valid")
  else
    match ty, constructors layouts ty, find layouts ty with
    | _, Some constructors, Some (_, args) when List.exists (fun (_, parts) -> List.exists (fun t -> condition layouts t <> None) parts) constructors ->
      let name = match ty with
        | Data ("option", _) -> "Choice.holds"
        | Tuple parts -> Text.indexed "Tuple.fits" (List.length parts)
        | Data (name, _) -> "fits₀" ^ name
        | _ -> assert false in
      Some (if args = [] then Named name else Applied { name; types = args; conditions = List.map (condition layouts) args })
    | _ -> None

let rec spell = function
  | None -> "Machine.free"
  | Some (Named name) -> name
  | Some (Applied { name; conditions; _ }) -> Text.app name (List.map spell conditions)

let validity layouts ty = Option.map (fun c -> spell (Some c)) (condition layouts ty)

(* Which parts a proof of the condition on a value covers. *)
let covered layouts ty types =
  match ty with
  | Tuple _ | Data ("option", _) -> List.map (fun _ -> true) types
  | _ -> List.map (fun t -> condition layouts t <> None) types

(* That proof is a product, unless it covers one part only. Take it apart, or put it together. *)
let parts_fit layouts ty types proof =
  let covered = covered layouts ty types in
  let several = List.length (List.filter Fun.id covered) > 1 in
  let rec go i = function
    | [] -> []
    | false :: rest -> None :: go i rest
    | true :: rest -> Some (if several then Printf.sprintf "%s.%d" proof i else proof) :: go (i + 1) rest in
  go 0 covered

let all_fit layouts ty types proofs =
  match List.concat (List.map2 (fun covered proof -> if covered then [ proof ] else []) (covered layouts ty types) proofs) with
  | [] -> "tt"
  | [ proof ] -> proof
  | proofs -> Text.product proofs
