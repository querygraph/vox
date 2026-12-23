(* The reader as a command. It prints what it finds as JSON. *)
open Reading

let () =
  try match Array.to_list Sys.argv with
    | [_;"arguments";file] ->
        let args = (Cmt_format.read_cmt file).cmt_args in
        Reader_json.to_channel stdout (`Assoc [
          "argv",`List (List.map (fun arg -> `String arg) (Array.to_list args))])
    | _ :: "interfaces" :: files ->
        Reader_json.to_channel stdout (`List (List.map interface_id files))
    | [_;("parallel-op" | "range-op" as kind);src;cmt] ->
        Reader_json.to_channel stdout (operation kind src cmt)
    | _ :: "module-interface" :: src :: cmti :: providers ->
        Reader_json.to_channel stdout (module_interface ~providers src cmti)
    | [_;"signature";src;cmt] -> Reader_json.to_channel stdout
        (interface "Aurox__Scheduler" "aurox/scheduler.mli" Signatures.scheduler src cmt)
    | [_;"snapshot-interface";src;cmt] -> Reader_json.to_channel stdout
        (interface "Aurox__Snapshot" "aurox/snapshot.mli" Signatures.snapshot src cmt)
    | [_;"parallel-interface";src;cmt] -> Reader_json.to_channel stdout
        (interface "Aurox__Parallel" "aurox/parallel.mli" Signatures.parallel src cmt)
    | _ :: "module" :: src :: cmt :: options ->
        let request,options = match options with
          | "--only" :: name :: rest -> Some name,rest
          | rest -> None,rest in
        let signature,providers = match options with
          | "--interface" :: mli :: cmti :: rest -> Some (mli,cmti),rest
          | rest -> None,rest in
        Reader_json.to_channel stdout
          (inspect ~providers ?signature ?request "module" src cmt)
    | [_;kind;src;cmt] -> Reader_json.to_channel stdout (inspect kind src cmt)
    | _ -> failwith "expected contract, source and annotation"
  with Failure msg -> prerr_endline msg;exit 1
