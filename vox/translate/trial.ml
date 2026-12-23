(* Small inputs for the properties of plain data. AnTT decides whether a property holds, but
   only says that a proof doesn't fit. A wrong answer of the compiled program is easier to read. *)
open Program

let most = 64  (* How many calls to try, for a whole module. *)
let deepest = 3

type call = { func : func; test : string; problem : string; at : span }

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
  | "::", [ x; rest ] -> Printf.sprintf "(%s :: %s)" x rest
  | _ ->
    let name = if List.mem tag [ "None"; "Some"; "true"; "false"; "[]" ] then tag else name tag in
    match fields with
    | [] -> name
    | [ x ] -> Printf.sprintf "(%s %s)" name x
    | _ -> Printf.sprintf "(%s (%s))" name (String.concat ", " fields)

let record ~name d labels fields =
  let ty = name d.type_name in
  let ty = match d.data_arity with
    | 0 -> ty | 1 -> "_ " ^ ty
    | n -> Printf.sprintf "(%s) %s" (String.concat ", " (List.init n (fun _ -> "_"))) ty in
  let field l x = Printf.sprintf "%s = %s" (name l.label) x in
  Printf.sprintf "({ %s } : %s)" (String.concat "; " (List.map2 field labels fields)) ty

(* Expressions of a type, up to this many constructors deep. *)
let rec values ~unit_name declarations ty depth =
  let values = values ~unit_name declarations in
  let choices =
    match ty with
    | Data ("int", []) -> List.to_seq [ "0"; "(-1)"; "1"; "min_int"; "max_int" ]
    | Arrow [ a; b ] ->
      let same = if a = b then [ "(fun x -> x)" ] else [] and negated = if a = bool && b = bool then [ "(fun x -> not x)" ] else [] in
      Seq.append (List.to_seq (same @ negated)) (Seq.map (Printf.sprintf "(fun _ -> %s)") (values b depth))
    | Arrow (a :: rest) -> Seq.map (Printf.sprintf "(fun _ -> %s)") (values (if rest = [] then a else Arrow rest) depth)
    | Tuple types when depth > 0 ->
      Seq.map (fun fields -> "(" ^ String.concat ", " fields ^ ")") (product (List.map (fun t -> values t (depth - 1)) types))
    | Data (name, arguments) ->
      let d = List.find_opt (fun d -> d.data_name = name) (data_types declarations) in
      let native = Program.native ~unit_name (Option.bind d (fun (d : data) -> d.owner)) in
      let make tag fields =
        match d with
        | Some ({ record = Some labels; _ } as d) -> record ~name:native d labels fields
        | _ -> construct ~name:native tag fields in
      let one (tag, fields) =
        if fields <> [] && depth = 0 then Seq.empty
        else Seq.map (make tag) (product (List.map (fun t -> values (specialize arguments t) (depth - 1)) fields)) in
      Seq.concat_map one (List.to_seq (Option.value (List.assoc_opt name (Splits.families declarations)) ~default:[]))
    | _ -> Seq.empty in
  Seq.take most choices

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
      [ { func = f; test = admitted test; problem = "The property requires true."; at = f.span } ] in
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
            problem = Printf.sprintf "%s requires %s." site.callee site.needs; at = site.site } ]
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
  List.of_seq (Seq.take most (Seq.concat_map of_function (List.to_seq (List.filter (fun f -> f.public) candidates))))
