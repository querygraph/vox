(* Small inputs for the properties of plain data. AnTT decides whether a property holds, but
   only says that a proof doesn't fit. A wrong answer of the compiled program is easier to read. *)
open Program

let most = 64  (* How many of the smallest calls to try, for a whole module. *)
let deepest = 3

(* Then larger ones at random, because a mistake can need a list in a list. *)
let attempts = 2000
let larger = 200
let largest = 10
let longest = 400  (* Characters in the text of a value. *)

type call = { func : func; test : string; problem : string; at : span; smaller : unit -> call list }

let size texts = List.fold_left (fun n text -> n + String.length text) 0 texts
let smallest_first rows = List.sort_uniq (fun a b -> compare (size a, a) (size b, b)) rows

let rec specialize arguments = function
  | Param i -> List.nth arguments i
  | Data (name, args) -> Data (name, List.map (specialize arguments) args)
  | Arrow types -> Arrow (List.map (specialize arguments) types)
  | Tuple types -> Tuple (List.map (specialize arguments) types)
  | Capability _ as t -> t

(* Every choice of one item from each list, with the last one changing fastest. *)
let rec product : 'a list Seq.t -> 'a Seq.t list -> 'a list Seq.t = fun nothing -> function
  | [] -> nothing
  | items :: rest -> Seq.concat_map (fun x -> Seq.map (List.cons x) (product nothing rest)) items
let product lists = product (Seq.return []) lists

let construct ~name tag fields =
  match tag, fields with
  | "::", [ x; "[]" ] -> Printf.sprintf "[%s]" x
  | "::", [ x; rest ] when rest.[0] = '[' -> Printf.sprintf "[%s; %s" x (String.sub rest 1 (String.length rest - 1))
  | "::", [ x; rest ] -> Printf.sprintf "(%s :: %s)" x rest
  | _ ->
    let name = if List.mem tag [ "None"; "Some"; "true"; "false"; "[]" ] then tag else name tag in
    match fields with
    | [] -> name
    | [ x ] -> Printf.sprintf "(%s %s)" name x
    | _ -> Printf.sprintf "(%s (%s))" name (String.concat ", " fields)

let record ~name d labels fields =
  let field l x = Printf.sprintf "%s = %s" (name l.label) x in
  Printf.sprintf "({ %s } : %s)" (String.concat "; " (List.map2 field labels fields)) (annotation ~name d)

(* The constructors of a type, and how to write one of its values. *)
let constructors ~unit_name declarations name arguments =
  let d = List.find_opt (fun d -> d.data_name = name) (data_types declarations) in
  let native = Program.native ~unit_name (Option.bind d (fun (d : data) -> d.owner)) in
  let make tag fields =
    match d with
    | Some ({ record = Some labels; _ } as d) -> record ~name:native d labels fields
    | _ -> construct ~name:native tag fields in
  let choices = Option.value (List.assoc_opt name (Splits.families declarations)) ~default:[] in
  List.map (fun (tag, fields) -> tag, List.map (specialize arguments) fields) choices, make

(* Expressions of a type, up to this many constructors deep. *)
let rec values ~unit_name declarations ty depth =
  let values = values ~unit_name declarations in
  let choices =
    match ty with
    | Data ("int", []) -> List.to_seq [ "0"; "(-1)"; "1"; "min_int"; "max_int" ]
    | Arrow [ a; b ] ->
      let same = if a = b then [ "(fun x -> x)" ] else [] and negated = if a = bool && b = bool then [ "(fun x -> not x)" ] else [] in
      Seq.append (List.to_seq (same @ negated)) (Seq.map (Printf.sprintf "(fun _ -> %s)") (values b depth))
    (* [fun _ x -> x], if the function without its first argument is [fun x -> x]. *)
    | Arrow (_ :: rest) ->
      let start = String.length "(fun" in
      Seq.map (fun f -> "(fun _" ^ String.sub f start (String.length f - start)) (values (Arrow rest) depth)
    | Tuple types when depth > 0 ->
      Seq.map (fun fields -> "(" ^ String.concat ", " fields ^ ")") (product (List.map (fun t -> values t (depth - 1)) types))
    | Data (name, arguments) ->
      let choices, make = constructors ~unit_name declarations name arguments in
      let one (tag, fields) =
        if fields <> [] && depth = 0 then Seq.empty
        else Seq.map (make tag) (product (List.map (fun t -> values t (depth - 1)) fields)) in
      Seq.concat_map one (List.to_seq choices)
    | _ -> Seq.empty in
  Seq.take most choices

(* The same numbers in every run. *)
let generator () =
  let state = ref 1 in
  fun n -> state := (!state * 48271) mod 0x7fffffff; !state mod n

exception Nothing

(* A value with its parts, so that one can take a part of it. [write] puts them together. *)
type value = { ty : ty; text : string; parts : value list; write : string list -> string }

let written ty parts write = { ty; parts; write; text = write (List.map (fun v -> v.text) parts) }

let rec below v = List.concat_map (fun part -> part :: below part) v.parts

(* Values that miss something of this one. *)
let rec smaller v =
  let same = List.filter (fun part -> part.ty = v.ty) (below v) in
  let inside i part =
    List.map (fun other -> written v.ty (List.mapi (fun j p -> if i = j then other else p) v.parts) v.write) (smaller part) in
  same @ List.concat (List.mapi inside v.parts)

(* A value of a type at random. The [integers] include those of the program. Most have a part of a
   [large] type while there is room for it. *)
let rec value next ~unit_name ~integers ~large declarations ty depth =
  let below = List.map (fun ty -> value next ~unit_name ~integers ~large declarations ty (depth - 1)) in
  let pick items = if items = [] then raise Nothing else List.nth items (next (List.length items)) in
  match ty with
  | Data ("int", []) -> let n = pick integers in written ty [] (fun _ -> n)
  | Tuple types -> written ty (below types) (fun fields -> "(" ^ String.concat ", " fields ^ ")")
  | Data (name, arguments) ->
    let choices, make = constructors ~unit_name declarations name arguments in
    let small = List.filter (fun (_, fields) -> fields = []) choices in
    let deep = List.filter (fun (_, fields) -> List.exists large fields) choices in
    let tag, fields =
      pick (if depth <= 0 && small <> [] then small else if depth < -largest then [] else if depth > 1 && deep <> [] && next 4 > 0 then deep else choices) in
    written ty (below fields) (make tag)
  | _ -> raise Nothing

(* What has to be true of one call. *)
let tests ~unit_name declarations f inputs =
  let find name = List.find_opt (fun (f : func) -> f.name = name) (functions declarations) in
  let public name = match find name with Some f -> f.public | None -> false in
  let apply name arguments = String.concat " " (native ~unit_name (Option.bind (find name) (fun (f : func) -> f.owner)) name :: arguments) in
  let admitted test =
    match rule Requires f with
    | Some r -> Printf.sprintf "not (%s) || (%s)" (apply r.predicate inputs) test
    | None -> test in
  let usable kind = match rule kind f with Some r -> public r.predicate | None -> true in
  let property =
    if f.check = None && rule Ensures f = None then []
    else
      let result = apply f.name inputs in
      let test = match rule Ensures f with Some r -> Printf.sprintf "%s (%s)" (apply r.predicate inputs) result | None -> result in
      [ { func = f; test = admitted test; problem = "The property requires true."; at = f.span; smaller = (fun () -> []) } ] in
  (* When the function starts with a test of a callee's condition, every call reaches it. A longer
     path needs a proof, and no example should be invented for it. *)
  let condition =
    match f.gate, f.sites with
    | Some { body = Expression { term = Call (name, args); _ }; _ }, [ site ] when public name ->
      let given = List.map2 (fun p x -> match p.shape with Bind b -> Some (b.slot, x) | _ -> None) f.params inputs in
      let actual (e : expr) = match e.term with Var slot -> List.assoc_opt slot (List.filter_map Fun.id given) | _ -> None in
      let actuals = List.map actual args in
      if List.mem None actuals then []
      else
        let test = apply name (List.map Option.get actuals) in
        [ { func = f; test = admitted (Printf.sprintf "(let _ = %s in %s)" (apply f.name inputs) test);
            problem = Printf.sprintf "%s requires %s." site.callee site.needs; at = site.site; smaller = (fun () -> []) } ]
    | _ -> [] in
  if usable Requires && usable Ensures then condition @ property else []

(* Smaller inputs come first. A free type is [bool]. *)
let calls ~unit_name declarations candidates =
  let of_function f =
    let inputs = List.map (specialize (List.init f.arity (fun _ -> bool))) f.inputs in
    let at depth = product (List.map (fun t -> values ~unit_name declarations t depth) inputs) in
    let rows = Seq.concat_map at (Seq.init (deepest + 1) Fun.id) in
    let seen = Hashtbl.create 64 in
    let fresh row = if Hashtbl.mem seen row then false else (Hashtbl.add seen row (); true) in
    Seq.concat_map (fun row -> List.to_seq (tests ~unit_name declarations f row)) (Seq.filter fresh rows) in
  let candidates = List.filter (fun f -> f.public) candidates in
  let integers =
    let literal n = if Z.sign n < 0 then "(" ^ Z.to_string n ^ ")" else Z.to_string n in
    List.sort_uniq compare ([ "0"; "(-1)"; "1"; "2"; "min_int"; "max_int" ] @ List.map literal (Samples.literals (functions declarations))) in
  let next = generator () in
  let kin = Splits.kin declarations in
  let large = Fragment.exists_type (function Data (name, _) -> List.mem_assoc name kin | _ -> false) in
  let at_random f =
    if not (List.exists large f.inputs) then []
    else begin
      let inputs = List.map (specialize (List.init f.arity (fun _ -> bool))) f.inputs in
      let row i =
        match List.map (fun ty -> value next ~unit_name ~integers ~large declarations ty (2 + (i mod largest))) inputs with
        | row -> Some row
        | exception Nothing -> None in
      let texts = List.map (fun v -> v.text) in
      let known = Hashtbl.create attempts in
      let add row = if size (texts row) <= longest then Hashtbl.replace known (texts row) row in
      List.iter add (List.filter_map row (List.init attempts Fun.id));
      let rows = smallest_first (List.of_seq (Hashtbl.to_seq_keys known)) in
      let rec tried row =
        let without i v = List.map (fun other -> List.mapi (fun j v -> if i = j then other else v) row) (smaller v) in
        let next () =
          let found = Hashtbl.create 64 in
          List.iter (fun row -> Hashtbl.replace found (texts row) row) (List.concat (List.mapi without row));
          let rows = smallest_first (List.of_seq (Hashtbl.to_seq_keys found)) in
          List.concat_map (fun key -> tried (Hashtbl.find found key)) (List.filteri (fun i _ -> i < larger) rows) in
        List.map (fun call -> { call with smaller = next }) (tests ~unit_name declarations f (texts row)) in
      (* Some of every size, and the smallest first. *)
      let step = 1 + (List.length rows * List.length candidates / larger) in
      List.concat_map (fun key -> tried (Hashtbl.find known key)) (List.filteri (fun i _ -> i mod step = 0) rows)
    end in
  List.of_seq (Seq.take most (Seq.concat_map of_function (List.to_seq candidates))) @ List.concat_map at_random candidates
