(* Repeat a counterexample in native code. The compiled program has to print exactly what
   [Native] computes, so a mistake in the model cannot go unnoticed. *)
open Program

type context = {
  target : Target.t;
  layouts : Layouts.t;
  functions : (string * Resolved.definition) list;
  libraries : Resolved.library list;
  unit_name : string;
}

let native t record name =
  (* The compiler has no module path for this type or its value. *)
  if record.type_name = "unit" && record.owner = Some Standard.owner then Standard.written name
  else Program.native ~unit_name:t.unit_name record.owner name

(* A field is in the same module as its type. *)
let field_name t d label = native t d (Text.beside d.data_name label)

(* The declaration of a value. A general rule doesn't say it, so then go by the names inside. *)
let declared t ty (value : Native.value) =
  let known = List.concat t.layouts in
  match ty, value with
  | Data (name, _), _ when List.exists (fun d -> d.data_name = name) known -> List.find (fun d -> d.data_name = name) known
  | _, Record fields ->
    List.find (fun d -> match d.record with Some labels -> List.map (fun l -> l.label) labels = List.map fst fields | None -> false) (List.rev known)
  | _, Constructor (tag, _) -> List.find (fun d -> List.exists (fun v -> v.variant = tag) d.variants) known
  | _ -> invalid_arg "Replay.declared"

let tuple = String.concat ", "

(* The types of the parts. Without the type arguments, a part keeps its parameter. *)
let types ty d tag =
  let fields = (List.find (fun v -> v.variant = tag) d.variants).fields in
  match ty with Data (_, args) when List.length args = d.data_arity -> List.map (Instance.apply args) fields | _ -> fields

let rec literal t ty : Native.value -> string = function
  | Integer n -> Printf.sprintf "(%s)" (Z.to_string n)
  | Boolean b -> string_of_bool b
  | Character c -> Printf.sprintf "%C" c
  | Constructor (("[]" | "::"), _) as list ->
    let item = match ty with Data (_, [ item ]) -> item | _ -> ty in
    Printf.sprintf "[ %s ]" (String.concat "; " (List.map (literal t item) (Native.elements list)))
  | Constructor (tag, parts) as value ->
    let d = declared t ty value in
    let given = if parts = [] then "" else Printf.sprintf " (%s)" (tuple (List.map2 (literal t) (types ty d tag) parts)) in
    Printf.sprintf "(%s%s : %s)" (native t d tag) given (annotation ~name:(native t d) d)
  | Optional None -> "None"
  | Optional (Some v) -> Printf.sprintf "(Some %s)" (literal t (match ty with Data (_, [ payload ]) -> payload | _ -> ty) v)
  | Together parts ->
    let types = match ty with Tuple types -> types | _ -> List.map (fun _ -> ty) parts in
    Printf.sprintf "(%s)" (tuple (List.map2 (literal t) types parts))
  | Record fields as value ->
    let d = declared t ty value in
    let field ty (label, v) = Printf.sprintf "%s = %s" (field_name t d label) (literal t ty v) in
    Printf.sprintf "({ %s } : %s)" (String.concat "; " (List.map2 field (types ty d (List.hd d.variants).variant) fields)) (annotation ~name:(native t d) d)
  | Function { usual; except; arity } ->
    let first, result = match ty with Arrow (a :: rest) -> a, List.nth rest (List.length rest - 1) | _ -> ty, ty in
    let except = Option.map (fun (a, b) -> (first, a), (result, b)) except in
    let show (ty, v) = literal t ty v in
    let rest = String.concat "" (List.init (arity - 1) (fun _ -> " _")) in
    (match except with
     | None -> Printf.sprintf "(fun _%s -> %s)" rest (literal t result usual)
     | Some (a, b) -> Printf.sprintf "(fun x%s -> if x = %s then %s else %s)" rest (show a) (show b) (literal t result usual))
  | Array { length; default; cells } ->
    let literal = literal t (Fragment.element ty) in
    let cell (i, v) rest = Printf.sprintf "if i = %s then %s else %s" (Z.to_string i) (literal v) rest in
    Printf.sprintf "(%s.init %s (fun i -> %s))" (if ty = string then "String" else "Iarray") (Z.to_string length) (List.fold_right cell cells (literal default))

(* [Text.argument] for the program that runs the native code. *)
let argument =
  {|(fun s -> if s.[0] = '-' || (String.contains s ' ' && not (String.contains "({[\"'" s.[0])) then "(" ^ s ^ ")" else s)|}

(* Only the length of a long string or array is compared. *)
let longest = 64

let array_printer ~text item =
  let module_ = if text then "String" else "Iarray" in
  let all =
    if text then "Printf.sprintf \"%S\" a"
    else Printf.sprintf "\"[: \" ^ String.concat \"; \" (List.map %s (Iarray.to_list a)) ^ \" :]\"" item in
  Printf.sprintf "(fun a -> let n = %s.length a in if n > %d then \"length \" ^ string_of_int n else if n = 0 then %S else %s)"
    module_ longest (if text then {|""|} else "[: :]") all

(* A function that prints a value, and the same for a value of the model. A free type is [bool]. The
   types in [around] have a printer with a name, which prints the values of the same type inside. *)
let rec printer ?(around = []) t ty =
  let inside = printer ~around t in
  let names = List.mapi (fun i _ -> "x" ^ string_of_int i) in
  let several ?(printer = inside) types =
    let part x ty = Printf.sprintf "%s %s" (printer ty) x in
    Printf.sprintf "\"(\" ^ %s ^ \")\"" (String.concat " ^ \", \" ^ " (List.map2 part (names types) types)) in
  match ty with
  | ty when List.mem_assoc ty around -> List.assoc ty around
  | Data ("int", []) -> "string_of_int"
  | Data ("char", []) -> "(Printf.sprintf \"%C\")"
  | Data ("option", [ payload ]) ->
    Printf.sprintf "(function None -> \"None\" | Some v -> \"Some \" ^ %s (%s v))" argument (inside payload)
  | Data ("list", [ item ]) -> Printf.sprintf "(fun items -> \"[\" ^ String.concat \"; \" (List.map %s items) ^ \"]\")" (inside item)
  | Tuple types -> Printf.sprintf "(fun (%s) -> %s)" (tuple (names types)) (several types)
  | ty when Fragment.array ty -> array_printer ~text:(ty = string) (inside (Fragment.element ty))
  | ty ->
    match Layouts.find t.layouts ty with
    | None -> "string_of_bool"
    | Some (d, _) ->
      let own =
        let name = "print_" ^ String.concat "_" (Text.path d.data_name) in
        if List.exists (fun (_, other) -> other = name) around then name ^ string_of_int (List.length around) else name in
      let printer = printer ~around:((ty, own) :: around) t in
      let annotation = annotation ~name:(native t d) d in
      match d.record with
      | None ->
        let case v =
          match types ty d v.variant with
          | [] -> Printf.sprintf "| %s -> %S" (native t d v.variant) (Text.dotted (Standard.written v.variant))
          | [ field ] -> Printf.sprintf "| %s x -> %S ^ %s (%s x)" (native t d v.variant) (Text.dotted v.variant ^ " ") argument (printer field)
          | fields ->
            Printf.sprintf "| %s (%s) -> %S ^ %s" (native t d v.variant) (tuple (names fields)) (Text.dotted v.variant ^ " ") (several ~printer fields) in
        let cases = String.concat " " (List.map case d.variants) in
        if Text.contains (own ^ " ") cases then Printf.sprintf "(let rec %s (x : %s) = match x with %s in %s)" own annotation cases own
        else Printf.sprintf "(fun (x : %s) -> match x with %s)" annotation cases
      | Some _ ->
        let field ty label = Printf.sprintf "\"%s = \" ^ %s r.%s" label (printer ty) (field_name t d label) in
        let fields = String.concat " ^ \"; \" ^ " (List.map2 field (types ty d (List.hd d.variants).variant) (Layouts.labels t.layouts ty)) in
        if Text.contains (own ^ " ") fields then Printf.sprintf "(let rec %s (r : %s) = \"{ \" ^ %s ^ \" }\" in %s)" own annotation fields own
        else Printf.sprintf "(fun (r : %s) -> \"{ \" ^ %s ^ \" }\")" annotation fields

let rec printed : Native.value -> string = function
  | Constructor (("[]" | "::"), _) as list -> Printf.sprintf "[%s]" (String.concat "; " (List.map printed (Native.elements list)))
  | Integer n -> Z.to_string n
  | Boolean b -> string_of_bool b
  | Character c -> Printf.sprintf "%C" c
  | Constructor (tag, []) -> Standard.written tag
  | Constructor (tag, [ v ]) -> tag ^ " " ^ Text.argument (printed v)
  | Constructor (tag, parts) -> tag ^ " " ^ printed (Together parts)
  | Together parts -> Printf.sprintf "(%s)" (tuple (List.map printed parts))
  | Optional None -> "None"
  | Optional (Some v) -> "Some " ^ Text.argument (printed v)
  | Record fields -> Printf.sprintf "{ %s }" (String.concat "; " (List.map (fun (label, v) -> label ^ " = " ^ printed v) fields))
  | Function { usual; except; arity } -> Native.lambda ~show:printed ~usual ~except arity
  | Array { length; _ } when Z.gt length (Z.of_int longest) -> "length " ^ Z.to_string length
  | Array { length; default = Character _; _ } as text -> Printf.sprintf "%S" (String.init (Z.to_int length) (Native.byte text))
  | Array { length; _ } when Z.sign length = 0 -> "[: :]"
  | Array { length; _ } as array ->
    Printf.sprintf "[: %s :]" (String.concat "; " (List.init (Z.to_int length) (fun i -> printed (Native.cell (Z.of_int i) array))))

let answer : _ -> string = function
  | Ok value -> printed value
  | Error Native.Assert_failure -> "Assert_failure"
  | Error Division -> "Division_by_zero"
  | Error (Other name) -> name
  | Error (Invalid_argument message) -> Printf.sprintf "Invalid_argument %S" message

let guarded print =
  Printf.sprintf
    "(try %s with Assert_failure _ -> \"Assert_failure\" | Division_by_zero -> \"Division_by_zero\" \
     | Invalid_argument m -> Printf.sprintf \"Invalid_argument %%S\" m \
     | e -> List.hd (List.rev (String.split_on_char '.' (Printexc.exn_slot_name e))))" print


let callable (f : func) = f.public && f.reach = Reachable

let make t (f : func) inputs (settings : string list) position (fault : Native.fault) : Issue.replay =
  let names = List.mapi (fun i _ -> Printf.sprintf "x%d" i) inputs in
  let length_of slot =
    let own p v = match p.shape, v with Bind b, Native.Array { length; _ } when b.slot = slot -> Some length | _ -> None in
    Option.get (List.find_map Fun.id (List.map2 own f.params inputs)) in
  let loop =
    match traversal f with
    | Some { operation = Tabulate | Fill _ | Parallel _ as operation; length = { term = Primitive { args = { term = Var slot; _ } :: _; _ }; _ }; _ } ->
      Some (operation, length_of slot)
    | _ -> None in
  let elements =
    let sum = List.fold_left Z.add Z.zero in
    let rec size : Native.value -> _ = function
      | Array { length; default; cells } -> Z.add (Z.mul length (Z.succ (size default))) (sum (List.map (fun (_, v) -> size v) cells))
      | Constructor (_, parts) | Together parts -> sum (List.map size parts)
      | Record fields -> sum (List.map (fun (_, v) -> size v) fields)
      | Optional v -> sum (List.map size (Option.to_list v))
      | Integer _ | Boolean _ | Character _ | Function _ -> Z.zero in
    let results = match loop with None -> Z.zero | Some (_, n) -> Z.mul (Z.of_int 3) n in
    List.fold_left Z.add results (List.map size inputs) in
  let observations () =
    let observe prints expected note : Issue.observation = { prints; expected; note } in
    let quiet prints expected = observe prints expected "" in
    let public name =
      match String.split_on_char '.' name with
      | [ name ] -> let d = List.assoc name t.functions in if callable d.func then Some (Program.native ~unit_name:t.unit_name d.func.owner name, d.func) else None
      | [ unit_name; own ] ->
        let library = List.find (fun (l : Resolved.library) -> l.library = unit_name) t.libraries in
        let d = List.assoc own library.definitions in
        if callable d.func then Some (name, d.func) else None
      | _ -> None in
    let apply ?(extra = []) name (func : func) arguments =
      let argument i x = match List.nth_opt func.optional i with Some (Some label) -> Printf.sprintf "?%s:%s" label x | _ -> x in
      String.concat " " ((name :: extra) @ List.mapi argument arguments) in
    let worker =
      let name = t.unit_name ^ "." ^ f.name in
      match schedule f with
      | Some { pool = Some _; _ } ->
        Printf.sprintf "(Aurox.Parallel.with_pool (fun pool -> %s))" (apply name f ~extra:("pool" :: settings) names)
      | _ -> Printf.sprintf "(%s)" (apply name f ~extra:settings names) in
    let outcome ?(func = f) position =
      Native.outcome ~libraries:t.libraries ~layouts:t.layouts ?position:(Option.map Z.of_int position) t.target t.functions func inputs in
    let limits =
      let bits = Z.numbits t.target.maximum + 1 in
      quiet "Printf.sprintf \"%d %d\" Sys.int_size Sys.max_array_length" (Printf.sprintf "%d %s" bits (Z.to_string t.target.array_limit)) in
    let accepted =
      match rule Requires f with
      | Some { universal = true; predicate; _ } ->
        (match public predicate with
         | Some (name, tested) -> [ observe (Printf.sprintf "string_of_bool (%s)" (apply name tested names)) "true" (Printf.sprintf " Native %s accepted the entire input." predicate) ]
         | None -> [])
      | _ -> [] in
    let test predicate arguments =
      match public predicate with
      | None -> []
      | Some (name, tested) ->
        let argument ty v =
          let same = List.find_map Fun.id (List.map2 (fun name input -> if input == v then Some name else None) names inputs) in
          match same, v with Some name, Native.Array _ -> name | _ -> literal t ty v in
        let types = List.find_map (fun (_, r) -> if r.predicate = predicate then r.types else None) f.rules in
        let expected = match types with Some types -> List.map (Instance.apply types) tested.inputs | None -> tested.inputs in
        let call = apply name tested (List.map2 argument expected arguments) in
        [ observe (Printf.sprintf "string_of_bool (%s)" call) "false" (Printf.sprintf " Native test %s returned false." predicate) ] in
    let evidence =
      match fault with
      | Broken_requirement { predicate; arguments; _ } | Broken_promise { predicate; arguments } | Broken_invariant { predicate; arguments; _ }
      | Broken_step { predicate; arguments; _ } -> test predicate arguments
      | Overflow { operator; operands; wrapped } ->
        (* The optimizer can drop an operation whose result nobody uses, so repeat it alone. *)
        let hide n = Printf.sprintf "(Sys.opaque_identity (%s))" (Z.to_string n) in
        let term = match operands with
          | [ a ] -> "- " ^ hide a
          | a :: b :: _ -> Printf.sprintf "%s %s %s" (hide a) operator (hide b)
          | [] -> invalid_arg "Replay.make" in
        [ quiet (Printf.sprintf "string_of_int (%s)" term) (Z.to_string wrapped) ]
      | _ -> [] in
    let result () =
      match loop with
      | None ->
        (match answer (outcome None) with
         | answer -> [ observe (guarded (Printf.sprintf "%s %s" (printer t f.output) worker)) answer (Printf.sprintf " Native call produced %s." answer) ]
         (* Don't run what may never return. *)
         | exception Native.Endless -> [])
      | Some (operation, length) ->
        (* One failing position suppresses all the results. *)
        let failing = List.find_opt (fun i -> Result.is_error (outcome (Some i))) (List.init (Z.to_int length) Fun.id) in
        let at = Option.value failing ~default:(Option.value position ~default:0) in
        let answer = answer (outcome (Some at)) in
        let publication = match failing, operation with
          | None, _ -> ""
          | Some i, Fill { ranges = Some _; _ } -> Printf.sprintf " The first failing range contains slot %d. No copy is returned." i
          | Some i, Fill _ -> Printf.sprintf " The loop stops at slot %d before copying the array." i
          | Some i, _ -> Printf.sprintf " Sequential publication stops at position %d." i in
        let item = Printf.sprintf "%s (Iarray.get %s %d)" (printer t (Fragment.element f.output)) worker at in
        [ observe (guarded item) answer (Printf.sprintf "%s Native call produced %s." publication answer) ] in
    let search criterion expected =
      let kind, array = match traversal f with
        | Some { operation = Search kind; length = { term = Primitive { args = { term = Var slot; _ } :: _; _ }; _ }; _ } ->
          let own p name = match p.shape with Bind b when b.slot = slot -> Some name | _ -> None in
          kind, Option.get (List.find_map Fun.id (List.map2 own f.params names))
        | _ -> invalid_arg "Replay.search" in
      let stop = Search.stops_at kind in
      let size =
        let text = List.assoc array (List.combine names f.inputs) = string in
        Printf.sprintf "%s.length %s" (if text then "String" else "Iarray") array in
      let hit, miss = match kind with
        | Any | All -> string_of_bool stop, string_of_bool (not stop)
        | First_index -> "Some i", "None"
        | First_item -> Printf.sprintf "Some (Iarray.get %s i)" array, "None" in
      let show = printer t f.output and wanted = printed expected in
      let scan =
        Printf.sprintf "(let rec first i = if i = %s then %s else if %s = %b then %s else first (i + 1) in %s (first 0))" size miss
          (apply (t.unit_name ^ "." ^ criterion) (List.assoc criterion t.functions).func (names @ [ "i" ])) stop hit show in
      let answer = answer (outcome None) in
      [ quiet scan wanted;
        observe (Printf.sprintf "%s %s" show worker) answer
          (Printf.sprintf " Native search returned %s. Scanning with %s gave %s." answer criterion wanted) ] in
    let difference reference =
      let direct = (List.assoc reference t.functions).func in
      let length = match loop with Some (_, n) -> Z.to_int n | None -> invalid_arg "Replay.difference" in
      let both i = outcome ~func:direct (Some i), outcome (Some i) in
      if List.exists (fun i -> Result.is_error (snd (both i))) (List.init length Fun.id) then result ()
      else begin
        let first = List.find (fun i -> let a, b = both i in a <> b) (List.init length Fun.id) in
        let a, b = both first in
        let show = printer t (Fragment.element f.output) in
        let expected = Printf.sprintf "%d %d %d %s %s" length length first (answer a) (answer b) in
        let scan =
          Printf.sprintf
            "(let direct = %s and actual = %s in let show = %s in let rec scan i = let x, y = Iarray.get direct i, Iarray.get actual i in \
             if x <> y then Printf.sprintf \"%%d %%d %%d %%s %%s\" (Iarray.length direct) (Iarray.length actual) i (show x) (show y) \
             else scan (i + 1) in scan 0)" (apply (t.unit_name ^ "." ^ reference) direct names) worker show in
        let range =
          match schedule f with
          | Some s when (match loop with Some (Fill _, _) -> true | _ -> false) ->
            let grain = match s.grain with Fixed n -> Z.to_int n | Given _ -> 1 in
            let start = first / grain * grain in
            Printf.sprintf " in range [%d, %d)" start (min length (start + grain))
          | _ -> "" in
        let note =
          if position = Some first then Printf.sprintf " Native replay confirmed the first difference at position %d." first
          else
            Printf.sprintf " Native outputs first differ at position %d%s. %s returned %s and %s returned %s." first range reference (answer a) f.name (answer b) in
        [ observe scan expected note ]
      end in
    (limits :: accepted)
    @ match fault with
      | Wrong_search { predicate; expected; _ } -> search predicate expected
      | Difference { reference; _ } -> difference reference
      | _ -> evidence @ result () in
  { inputs = List.map2 (literal t) f.inputs inputs; elements; observations }
