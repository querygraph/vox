(* A module can have plain data next to machine arithmetic. Functions that are connected by a
   call or a contract belong together, and one that needs machine integers brings its whole
   group along. The rest keeps its simpler translation. *)
open Program

type t = {
  machine : func list;
  data : declaration list;
  maps : (string * Data_map.t) list;  (* The machine functions that apply a data function. *)
}

(* Functions that are connected with these by a call or a contract, on either side. *)
let connected ~links functions names =
  let linked = List.map (fun f -> f.name, links f) functions in
  let neighbors name =
    List.assoc name linked @ List.filter_map (fun (f, links) -> if List.mem name links then Some f else None) linked in
  let rec reach found = function
    | [] -> found
    | name :: rest when List.mem name found -> reach found rest
    | name :: rest -> reach (name :: found) (neighbors name @ rest) in
  reach [] names

let links f =
  let callee e = match e.term with Call (name, _) | Function name -> Some name | _ -> None in
  List.filter_map callee (expressions f) @ List.map (fun (_, r) -> r.predicate) f.rules

(* Comparing the integers in records needs no safety proof, but the prover for arithmetic is
   the one that knows about their order. It takes a contract or a property if it can read all that belongs
   with it: records of scalars, options of scalars, and no other data. A comparison with a
   constant stays, because splitting the integer into cases can settle it. *)
let compares_records declarations =
  let layouts = Records.layouts declarations and functions = functions declarations in
  let constant e = match e.term with Integer _ -> true | _ -> false in
  let compares e = match e.term with Primitive { family = Some "int"; args; _ } -> not (List.exists constant args) | _ -> false in
  let simple p = match p.shape with Bind _ | Any -> true | _ -> false in
  let readable f =
    let expression e =
      match e.term with
      | Match (subject, _) -> Fragment.option subject.ty
      | Lambda _ | Cases _ | Function _ | Not | Apply _ | Import _ -> false
      | Let (p, _, _) -> simple p
      | _ -> true in
    let body = match f.body with Expression _ -> true | Function_cases _ -> false in
    body && (not f.recursive) && List.for_all simple f.params
    && List.for_all (Records.supported layouts) (Fragment.types f)
    && List.for_all expression (expressions f) in
  let eligible f =
    Records.used layouts f <> [] && List.exists compares (expressions f)
    && begin
      let group = connected ~links functions [ f.name ] in
      let group = List.filter (fun f -> List.mem f.name group) functions in
      List.exists Splits.observed group && List.for_all readable group
    end in
  if layouts = [] then [] else List.filter eligible functions

(* Another module can only use a library's records as plain data, so records count only in a
   module that stands [alone]. *)
let uses_machine ?(alone = false) declarations =
  let fs = functions declarations in
  let scalar_only f = (not f.recursive) && List.for_all Fragment.value (f.output :: f.inputs) && not (Fragment.guarded f) in
  let data_effect d = List.exists (fun v -> List.exists (Fragment.exists_type Fragment.native) v.fields) d.variants in
  List.exists Fragment.needs_machine fs
  || (alone && compares_records declarations <> [])
  || List.exists data_effect (data_types declarations)
  || (List.exists (fun f -> rule Requires f <> None) fs && data_types declarations = [] && List.for_all scalar_only fs)

let split ?(alone = false) ~file declarations =
  let own = if alone then compares_records declarations else [] in
  let functions = functions declarations in
  let scalar = function Function_def f -> Fragment.scalar_function f | Data_type _ -> false in
  if List.for_all scalar declarations then { machine = functions; data = []; maps = [] }
  else begin
    let no_arrays d =
      let mentions v = List.exists (Fragment.exists_type Fragment.native) v.fields in
      if List.exists mentions d.variants then
        Issue.unsupported ~file d.data_span "keep arrays, strings and characters out of data type declarations" in
    List.iter no_arrays (data_types declarations);
    (* Such a worker has its own rule for the call, so the two can stay apart. *)
    let maps_to f =
      let rec before = function g :: rest when g != f -> g :: before rest | _ -> [] in
      match Data_map.candidate f with
      | None -> None
      | Some name ->
        let apart g = g.name = name && not (Fragment.scalar_function f && Fragment.scalar_function g) in
        if List.exists apart (before functions) then Some name else None in
    let links f =
      let rules = List.map (fun (_, r) -> r.predicate) f.rules in
      match maps_to f with
      | Some name -> List.filter (( <> ) name) (links { f with rules = [] }) @ rules
      | None -> links f in
    let needs f = Fragment.needs_machine f || List.memq f own in
    let native = connected ~links functions (List.map (fun f -> f.name) (List.filter needs functions)) in
    let crossing = List.filter_map (fun f -> Option.map (fun name -> f.name, name) (maps_to f)) functions in
    let crossing = List.filter (fun (_, name) -> not (List.mem name native)) crossing in
    let layouts = Records.layouts declarations in
    let supported f =
      Fragment.scalar_function f
      || ((not f.recursive) && Records.used layouts f <> []
          && List.for_all (fun t -> Records.supported layouts (Fragment.element t)) (f.output :: f.inputs)) in
    let machine f =
      List.mem f.name native
      && (List.mem_assoc f.name crossing || supported f
          || Issue.unsupported ~file f.span "keep recursive and algebraic functions independent of machine operations") in
    let machine = List.filter machine functions in
    let with_records = List.filter (fun f -> (not (List.mem_assoc f.name crossing)) && Records.used layouts f <> []) machine in
    if with_records <> [] then
      Records.check ~file (List.map (fun d -> Data_type d) layouts @ List.map (fun f -> Function_def f) with_records);
    let data = function Function_def f -> not (List.mem f.name native) | Data_type _ -> true in
    let data = Conditions.prepare ~file (List.filter data declarations) in
    let map f =
      let resolve name =
        match List.find_opt (fun g -> g.name = name) (Program.functions data) with
        | Some g -> f.name, Data_map.resolve ~file f g
        | None -> Issue.unsupported ~file f.span "the mapped function must belong entirely to the data group" in
      Option.map resolve (List.assoc_opt f.name crossing) in
    { machine; data; maps = List.filter_map map machine }
  end
