open Program

type proof = { files : (string * string) list; targets : (string * string) list }

(* The laws that the signature promises. *)
let required ~file (report : Decode.report) =
  let interface = Filename.remove_extension file ^ ".mli" in
  let law = function
    | Function_def { name; law = Some span; _ } -> Some ("law_" ^ name, (interface, span))
    | _ -> None in
  match report.signature with None -> [] | Some s -> List.filter_map law s.declarations

let translate ?(offered = false) ~file ~laws ~cases (report : Decode.report) =
  let declarations = Settings.prepare ~file (Interface.visible ~file report) in
  let required = required ~file report in
  if report.libraries <> [] then None
  else
    let translated () =
      let machine = Fragment.uses_machine declarations in
      if machine && offered then raise Resolve.Later;
      if machine then Machine_module.translate ~file ~cases ~laws ~required report declarations
      else Data_module.translate ~file ~laws ~cases ~required declarations in
    match translated () with
    | files, targets -> Some { files; targets }
    | exception Resolve.Later -> None
