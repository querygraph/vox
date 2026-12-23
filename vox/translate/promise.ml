(* What a library tells its callers about a function with a result predicate. They receive any
   function of the same type, and a proof that it keeps the promise. They never see its body. *)
open Program

type t = Resolved.promise = { unit_name : string; promised : string; needs : t list }

(* The names in AnTT. *)
let interface unit_name = "Of_" ^ unit_name
let path unit_name = Printf.sprintf "Interface/%s.antt" (interface unit_name)
let value p = Printf.sprintf "given₀%s₀%s" p.unit_name p.promised
let proof p = Printf.sprintf "kept₀%s₀%s" p.unit_name p.promised
let values = List.map value
let shape p = Printf.sprintf "%s.Shape₀%s" (interface p.unit_name) p.promised
let rule p func = String.concat " " ((Printf.sprintf "%s.Rule₀%s" (interface p.unit_name) p.promised :: values p.needs) @ [ func ])
let functions = List.map (fun p -> value p, shape p)

(* Every function comes before the rules, which can mention several. *)
let assumptions promises = functions promises @ List.map (fun p -> proof p, rule p (value p)) promises

(* Each promise once, where it first occurs. *)
let merge groups =
  List.rev (List.fold_left (fun found p -> if List.mem p found then found else p :: found) [] (List.concat groups))

(* A body is hidden only if the rule can say everything that a caller may use. *)
let hidden f (body : Resolved.body) =
  let plain = match body with Compute _ -> true | Entry _ | Each _ | Map _ | Fold _ | Search _ -> false in
  f.public && plain && Program.rule Ensures f <> None && Fragment.scalar f.output
  && List.for_all (fun t -> Fragment.scalar (Fragment.element t)) f.inputs

let promised (library : Resolved.library) (d : Resolved.definition) = library.hides && hidden d.func d.body

let make unit_name ~definitions (d : Resolved.definition) =
  let clause kind = Option.map (fun r -> (List.assoc r.predicate definitions).Resolved.given) (Program.rule kind d.func) in
  { unit_name; promised = d.func.name; needs = merge (List.filter_map clause [ Requires; Ensures ]) }

let of_library (l : Resolved.library) = make l.library ~definitions:l.definitions

(* The promises that a body uses, with those behind the calls that it can see. *)
let needed body =
  let rec visit (e : Resolved.expr) =
    let own =
      match e.node with
      | Call { callee; guard; library; _ } ->
        let use (d : Resolved.definition) =
          match library with
          | Some l when promised l d -> let p = of_library l d in merge [ p.needs; [ p ] ]
          | _ -> d.given in
        List.map use (Option.to_list guard @ [ callee ])
      | _ -> [] in
    own @ List.concat_map visit (Resolved.children e) in
  merge (List.concat_map visit (Resolved.parts body))
