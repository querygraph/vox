(* Compile separately against the installed Aurox 0.3.0 adapter. *)
open Ground

let store _ = fst (Typesec_memory.Store.in_memory ())

let prepare scene ~side ~width ~jobs ~prepared =
  match side, prepared with
  | "plain", false ->
      fun _ -> read_many scene width (Typesec_memory.Vault.create scene.store)
  | "released", false ->
      fun pool -> read_many scene width
          (Typesec_vox.create_vault ?pool ~jobs ~grain scene.store)
  | "released", true ->
      let visibility, rows = matches scene in
      let frozen = Typesec_vox.freeze visibility rows in
      fun pool -> check_ids scene width (fun limit ->
          Typesec_vox.search ?pool ~jobs ~grain ~ceiling:Typesec_memory.Label.public
            ~limit frozen)
  | _ -> invalid_arg "unsupported released reader"
