(* A module can have plain data next to machine arithmetic. Functions that are connected by a
   call or a contract belong together, and one that needs machine integers brings its whole
   group along. The rest keeps its simpler translation. *)
open Program

type t = {
  machine : func list;
  data : declaration list;
  maps : (string * Data_map.t) list;  (* The machine functions that apply a data function. *)
}

let split ~file declarations =
  let functions = functions declarations in
  let scalar = function Function_def f -> Fragment.scalar_function f | Data_type _ -> false in
  if List.for_all scalar declarations then { machine = functions; data = []; maps = [] }
  else begin
    let no_arrays d =
      let mentions v = List.exists (Fragment.exists_type Fragment.array) v.fields in
      if List.exists mentions d.variants then
        Issue.unsupported ~file d.data_span "keep arrays out of data type declarations" in
    List.iter no_arrays (data_types declarations);
    let links f =
      let callee e = match e.term with Call (name, _) | Function name -> Some name | _ -> None in
      List.filter_map callee (expressions f) @ List.map (fun (_, r) -> r.predicate) f.rules in
    (* Such a worker has its own rule for the call, so the two can stay apart. *)
    let maps_to f =
      let earlier g = g.name <> f.name && List.memq g functions && g.span.first < f.span.first in
      match Data_map.candidate f with
      | None -> None
      | Some name ->
        let apart g = g.name = name && earlier g && not (Fragment.scalar_function f && Fragment.scalar_function g) in
        if List.exists apart functions then Some name else None in
    let links f =
      let rules = List.map (fun (_, r) -> r.predicate) f.rules in
      match maps_to f with
      | Some name -> List.filter (( <> ) name) (links { f with rules = [] }) @ rules
      | None -> links f in
    let linked = List.map (fun f -> f.name, links f) functions in
    let neighbors name =
      List.assoc name linked @ List.filter_map (fun (f, links) -> if List.mem name links then Some f else None) linked in
    let rec reach found = function
      | [] -> found
      | name :: rest when List.mem name found -> reach found rest
      | name :: rest -> reach (name :: found) (neighbors name @ rest) in
    let native = reach [] (List.filter_map (fun f -> if Fragment.needs_machine f then Some f.name else None) functions) in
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
