(* The AnTT that Vox generates, for a person to read. *)
open Vox_translate

(* If Vox cannot prove the module, show what is left to prove instead. *)
let code ~cases input =
  let main files = List.find_map (fun name -> List.assoc_opt name files) [ "Client.antt"; "Code.antt" ] in
  match Translate.translate ~cases input with
  | proof -> Option.get (main proof.files)
  | exception Issue.Found { code = "V302" | "V110"; _ } -> Translate.outline ~cases input
