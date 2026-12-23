(* The generated policy has three finite, exhaustive tables. Require the
   exact constructors and columns, then read the answers from the CMT.
   No rule about which answer is correct lives in this reader. *)
open Typedtree
open Frontend
open Protocol

type domain = { path : Path.t; names : string list }

let bits = {path=Predef.path_bool; names=["false";"true"]}

let declaration name item =
  match item.str_desc with
  | Tstr_type (_, [{typ_name={txt;_};typ_manifest=None;typ_params=[];
                   typ_cstrs=[];typ_private=Public;_} as d]) when txt = name -> d
  | _ -> fail item.str_loc "expected a definition of %s" name

let variant name names item =
  let d = declaration name item in
  let member c = match c.cd_args,c.cd_vars,c.cd_res with
    | Cstr_tuple [],[],None -> c.cd_name.txt
    | _ -> fail c.cd_loc "expected a constant constructor of %s" name in
  match d.typ_kind with
  | Ttype_variant cs when List.map member cs = names -> {path=Pident d.typ_id;names}
  | _ -> fail d.typ_loc "unexpected constructors of %s" name

let constructor domain e =
  match e.exp_desc with
  | Texp_construct (_,d,_,[],_) when
      Path.same domain.path (Data_types.cstr_res_type_path d)
      && List.mem d.cstr_name domain.names -> d.cstr_name
  | _ -> fail e.exp_loc "expected a constructor of %s" (Path.name domain.path)

let outputs domains e =
  match domains,e.exp_desc with
  | [d],_ -> [constructor d e]
  | _,Texp_tuple (xs,_) ->
      parts e.exp_loc domains xs;
      List.map2 constructor domains (unlabelled e.exp_loc xs)
  | _ -> fail e.exp_loc "expected a tuple of constructors"

let rec assignments = function
  | [] -> [[]]
  | (_,domain)::rest ->
      let tails = assignments rest in
      List.concat_map (fun name -> List.map (List.cons name) tails) domain.names

let table s name columns results =
  let _,uid,expr = exported s name in
  let strings xs = `List (List.map (fun x -> `String x) xs) in
  let entries = ref [] in
  let case inputs =
    let pattern = tuple_pat (List.map2 (fun (_,d) tag ->
      pat_ctor d.path tag []) columns inputs) in
    let answer _ e =
      let values = outputs results e in
      entries := `Assoc ["inputs",strings inputs;"outputs",strings values;
                         "span",span e.exp_loc] :: !entries in
    pattern,answer in
  let params = List.map fst columns in
  let rules = List.map case (assignments columns) in
  let body = fn (List.map bind params) (event name
    (cases (tuple (List.map var params)) rules)) in
  let code = check uid body expr in
  name,`Assoc ["code",code;"rows",`List (List.rev !entries)]

let inspect s =
  match s.str_items with
  | [levels;_;reasons;_;disclosures;_] ->
      let level = variant "level" ["Public";"Internal";"Sensitive";"Secret"] levels in
      let verdict = variant "verdict"
        ["Outside";"Quarantined";"Invalid";"Expired";"Denied";"Visible"] reasons in
      let disclosure = variant "disclosure" ["Suppress";"Redact";"Reveal"] disclosures in
      let flags names = List.map (fun name -> name,bits) names in
      `Assoc [
        table s "labels" ["level",level;"ceiling",level] [bits;level];
        table s "verdict" (flags ["inside";"unrestricted";"valid";"expired";"allowed"]) [verdict];
        table s "disclosure" (flags ["within";"report"]) [disclosure]]
  | _ -> failwith "unexpected policy structure"

(* The first project has just one pure, exhaustive Boolean function.
   The role names are internal. Parameters can have any source spelling. *)
let decision s =
  match s.str_items with
  | [_] -> snd (table s "keep" ["left",bits;"right",bits] [bits])
  | _ -> failwith "expected a single binding for keep"
