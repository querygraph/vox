(* Something that the author proves. The [template] is the start of that proof, with a hole. *)
type t = { statement : string; template : string }

let make ~name ~arguments ?(proof = "?") statement =
  let label = "proof_" ^ name in
  { statement; template = Printf.sprintf "%s : Code.Goal_%s\n%s = %s\n" label name (String.concat " " (label :: arguments)) proof }
