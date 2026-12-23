(* The author's AnTT file. Its names select what the kernels are asked about. The statements
   themselves come only from the checked result. *)
open Program

exception Nothing_to_prove of string  (* A law in this file would change that. *)

type kind = Law | Proof
type request = { claim : string; kind : kind; subject : string; span : span }

let blank c = c = ' ' || c = '\t'

(* A line such as [pub law_name : ...]. *)
let request number line =
  let length = String.length line in
  let rec skip i = if i < length && blank line.[i] then skip (i + 1) else i in
  let starts i word = i + String.length word <= length && String.sub line i (String.length word) = word in
  let start =
    let i = skip 0 in
    if starts i "pub" && skip (i + 3) > i + 3 then skip (i + 3) else i in
  let letter c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') in
  let rec word i =
    if i < length && (letter line.[i] || (line.[i] >= '0' && line.[i] <= '9') || line.[i] = '_') then word (i + 1)
    else if starts i Text.inner_dot then word (i + String.length Text.inner_dot)
    else i in
  let found kind prefix =
    let name = start + String.length prefix in
    if not (starts start prefix && name < length && letter line.[name]) then None
    else
      let stop = word name in
      let colon = skip stop in
      let ends = colon + 1 = length || (colon + 1 < length && blank line.[colon + 1]) in
      if colon > stop && colon < length && line.[colon] = ':' && ends then
        let at column : Issue.position = { line = number; column } in
        Some { claim = String.sub line start (stop - start); kind; subject = String.sub line name (stop - name);
               span = { first = at start; last = at stop } }
      else None in
  match found Law "law_" with Some r -> Some r | None -> found Proof "proof_"

let requests text = List.filter_map Fun.id (List.mapi (fun i -> request (i + 1)) (String.split_on_char '\n' text))

(* Functions whose generated proof the author replaces. *)
let manual text = List.filter_map (fun r -> if r.kind = Proof then Some r.subject else None) (requests text)

let file source = Filename.remove_extension source ^ ".antt"

let main_module = function None -> "pub mod Code\n" | Some text -> "mod Code\n" ^ text

(* Every claim to check, with the function that it is about. Without [replace] the author can
   only add laws. A library may have nothing to prove, as its callers can still use its types. *)
let targets ?(replace = true) ?(allow_empty = false) ~file ~generated ~required text declarations =
  let exported = List.filter_map (fun f -> if f.public then Some f.name else None) (functions declarations) in
  let fail span = Issue.contract ~file span in
  let add targets { claim; kind; subject; span } =
    let replaced = if replace then List.find_opt (fun (_, f) -> f = subject) generated else None in
    if kind = Proof && replaced = None then fail span "no generated obligation for %s in this module" subject;
    if List.mem_assoc claim targets || not (List.mem subject exported) then
      fail span "expected one %s for exported function %s" (if kind = Law then "law" else "proof") subject;
    let targets =
      match kind, replaced with
      | Proof, Some (generated, _) -> List.remove_assoc generated targets
      | _ -> targets in
    targets @ [ claim, subject ] in
  let found = requests (Option.value text ~default:"") in
  let targets = List.fold_left add generated found in
  let missing (claim, (path, span)) =
    if not (List.mem_assoc claim targets) then
      Issue.contract ~file:path span "the signature requires %s in %s" claim file in
  List.iter missing required;
  if text <> None && found = [] then
    failwith (Printf.sprintf "write at least one law_function%s : ... in %s naming an exported function"
      (if replace then " or proof_function" else "") file);
  if targets = [] && not allow_empty then
    raise (Nothing_to_prove file);
  targets
