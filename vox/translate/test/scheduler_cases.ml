(* The committed cases share what the reader found in the scheduler, and only name it. *)
let rec expand shared : Yojson.Safe.t -> Yojson.Safe.t = function
  | `Assoc fields ->
    let field = function
      | "parallel", `String name -> "parallel", Yojson.Safe.Util.member name (Lazy.force shared)
      | key, value -> key, (match key with "report" -> expand shared value | _ -> value) in
    `Assoc (List.map field fields)
  | json -> json
