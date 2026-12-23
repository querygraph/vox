(* Check every proof request, including attributes that the typed
   traversal might drop on local bindings. Only the compiler's typed
   items can contribute a declaration, type or equation. *)
open Frontend

let prefix = "vox."

let vox a =
  a.Parsetree.attr_name.txt = "vox" ||
  String.starts_with ~prefix a.attr_name.txt

(* The function that an attribute names. *)
let rule key attributes = List.find_map (fun (a : Parsetree.attribute) -> match a.attr_payload with
  | PStr [{pstr_desc=Pstr_eval ({pexp_desc=Pexp_ident {txt=Lident name;_};_},[]);_}] when a.attr_name.txt = key ->
      Some (name,span a.attr_loc)
  | _ -> None) attributes

let request ~interface attributes =
  let conditions, requests =
    List.partition (fun a ->
      match a.Parsetree.attr_name.txt with
      | "vox.requires" | "vox.ensures" | "vox.ensures_each" | "vox.same_as"
      | "vox.invariant" | "vox.step" | "vox.first" | "vox.test" -> true
      | _ -> false) (List.filter vox attributes) in
  let check,law = match requests with
    | [] -> `Null,`Null
    | [{attr_name={txt="vox.check";_};attr_payload=PStr [];attr_loc;_}] ->
        span attr_loc,`Null
    | [{attr_name={txt="vox.law";_};attr_payload=PStr [];attr_loc;_}] when interface ->
        `Null,span attr_loc
    | a::_ when interface -> fail a.attr_loc "expected [@@vox.check] or [@@vox.law] without a payload"
    | a::_ -> fail a.attr_loc "expected one [@@vox.check] without a payload" in
  let add acc (a : Parsetree.attribute) =
    let start = String.length prefix in
    let key = String.sub a.attr_name.txt start (String.length a.attr_name.txt - start) in
    if List.mem_assoc key acc then fail a.attr_loc "duplicate [@@vox.%s]" key;
    match a.attr_payload with
    | PStr [{pstr_desc=Pstr_eval
                ({pexp_desc=Pexp_ident {txt=Lident name;_};pexp_attributes=[];_},[]);_}] ->
        let term = `Assoc ["name",`String name; "span",span a.attr_loc] in
        (key,term) :: acc
    | _ -> fail a.attr_loc "expected [@@vox.%s name] with a local function name" key in
  let result = if interface then ["check",check; "law",law] else ["check",check] in
  List.fold_left add result conditions

let wrap seen name attributes =
  match List.filter vox attributes with
  | [] -> []
  | [({attr_name={txt="vox.wrap";_};attr_payload=PStr [];attr_loc;_} as a)]
      when name = "+" || name = "-" || name = "~-" ->
      seen := a :: !seen;
      ["wrap",span attr_loc]
  | a::_ -> fail a.attr_loc "expected one [@vox.wrap] on integer + or -"

let check ?(omitted=[]) ~interface source attributes =
  let key a =
    let loc = a.Parsetree.attr_loc in
    loc.loc_start.pos_cnum,loc.loc_end.pos_cnum,a.attr_name.txt in
  let expected = List.map key (List.filter vox attributes) in
  let found = ref [] in
  let base = Ast_iterator.default_iterator in
  let attribute self a =
    if vox a then begin
      if not (List.mem (key a) expected) then
        fail a.attr_loc "put the Vox attribute on a top-level %s"
          (if interface then "val" else "function binding");
      found := key a :: !found
    end;
    base.attribute self a in
  (* A temporary check can leave a whole declaration outside its
     boundary, including expression attributes such as [@vox.wrap].
     Match both byte positions with the compiler's typed item. *)
  let omitted = List.to_seq omitted |> Seq.map (fun (loc : Location.t) ->
    (loc.loc_start.pos_cnum,loc.loc_end.pos_cnum),()) |> Hashtbl.of_seq in
  let structure_item self (item : Parsetree.structure_item) =
    let loc = item.pstr_loc in
    if not (Hashtbl.mem omitted (loc.loc_start.pos_cnum,loc.loc_end.pos_cnum)) then
      base.structure_item self item in
  let iter = {base with attribute; structure_item} in
  let buffer = Lexing.from_string (In_channel.with_open_bin source In_channel.input_all) in
  (* Match the compiler's local filenames when we reparse attributes.
     The driver distinguishes interface diagnostics from implementation ones. *)
  Location.init buffer (Filename.basename source);
  if interface then iter.signature iter (Parse.interface buffer)
  else iter.structure iter (Parse.implementation buffer);
  if List.sort compare expected <> List.sort compare !found then
    failwith "Vox attributes disagree with the typed module"
