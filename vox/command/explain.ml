(* What the reviewed scheduler and library promise, in words and in the statements that the kernels
   checked. *)
module J = Yojson.Safe.Util

type contract = { binding : string; source : string; ensures : string; requires : string list; effects : string list; claims : string list; json : Yojson.Safe.t }

let contracts = lazy (
  let read json =
    let text name = J.to_string (J.member name json) and texts name = List.map J.to_string (J.to_list (J.member name json)) in
    { binding = text "binding"; source = text "source"; ensures = text "ensures"; requires = texts "requires"; effects = texts "effects";
      claims = texts "claims"; json } in
  let file name = List.map read (J.to_list (J.member "contracts" (Yojson.Safe.from_string (Reviewed.file name)))) in
  file "contracts.json" @ file "vox.json")

(* Each prover's own statement of a claim. *)
let statements claim =
  let provers = J.to_assoc (J.member "statements" (Yojson.Safe.from_string (Reviewed.file "contracts.lock.json"))) in
  List.filter_map (fun (prover, claims) -> match J.member claim claims with `String s -> Some (prover, s) | _ -> None) provers

let lines claim = List.map (fun (prover, statement) -> String.concat " " [ prover; claim; statement ]) (statements claim)
let json_statements claim : Yojson.Safe.t = `Assoc (List.map (fun (prover, s) -> prover, `String s) (statements claim))

let all () =
  let contracts = Lazy.force contracts in
  (`List (List.map (fun c -> c.json) contracts) : Yojson.Safe.t), List.map (fun c -> c.binding ^ " — " ^ c.ensures) contracts

(* A binding, the end of one, or a claim. *)
let one name =
  let named c = c.binding = name || String.ends_with ~suffix:("." ^ name) c.binding || List.mem name c.claims in
  match List.find_opt named (Lazy.force contracts), statements name with
  | None, [] -> failwith ("unknown contract or claim " ^ name)
  | None, _ -> json_statements name, lines name
  | Some c, _ ->
    let list label items = label ^ " " ^ String.concat ", " items in
    let claims = if List.mem name c.claims then [ name ] else c.claims in
    let json = match c.json with `Assoc fields -> `Assoc (fields @ [ "statements", `Assoc (List.map (fun claim -> claim, json_statements claim) claims) ]) | json -> json in
    json,
    [ c.binding ^ " in " ^ c.source; c.ensures; list "Requires" c.requires; list "Effects" c.effects; list "Reviewed claims" c.claims ]
    @ if List.mem name c.claims then lines name else []
