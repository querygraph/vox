(* Hold a project to the rules that a person approved and exported from the editor.

   The file says the same on every machine. It names each source by its path from its own
   folder. A person approves a rule by putting its digest there, and others see that in review.
   Vox only compares, and never writes this file. Rox reads the same format, and
   editors/core/test/cases has the cases that both have to get right. *)
module J = Yojson.Safe.Util

type standing = Approved | Changed | Gone | Not_checked
type t = { file : string; subject : string; standing : standing }

let named = [ Approved, "approved"; Changed, "changed"; Gone, "gone"; Not_checked, "not checked" ]
let held t = List.mem t.standing [ Approved; Not_checked ]

(* A path that means the same everywhere, and stays in the folder. *)
let portable file =
  file <> "" && not (String.contains file '\\') && file.[0] <> '/' && not (List.mem ".." (String.split_on_char '/' file))

(* The file, function and digest of each approved rule. *)
let read ~name text =
  let refuse format = Printf.ksprintf (fun why -> failwith (name ^ " " ^ why)) format in
  let json = try Yojson.Safe.from_string text with Yojson.Json_error why -> refuse "can't be read. %s" why in
  let rules = match json with
    | `Assoc fields when List.assoc_opt "format" fields = Some (`String "approved-rules-1") && List.assoc_opt "tool" fields = Some (`String "vox") ->
      (match List.assoc_opt "rules" fields with Some (`List rules) -> rules | _ -> refuse "has no list of rules")
    | _ -> refuse "doesn't have rules approved for Vox" in
  let rule = function
    | `Assoc fields ->
      (match List.map (fun key -> List.assoc_opt key fields) [ "file"; "function"; "digest" ] with
       | [ Some (`String file); Some (`String subject); Some (`String digest) ] ->
         if not (portable file) then refuse "names %s in a way that isn't portable" file;
         (file, subject), digest
       | _ -> refuse "has a rule without a file, a function or a digest")
    | _ -> refuse "has a rule without a file, a function or a digest" in
  let rules = List.map rule rules in
  let keys = List.map fst rules in
  if List.length (List.sort_uniq compare keys) <> List.length keys then refuse "has the same rule twice";
  rules

(* [now] gives the digest of a function's rule in a file, if it has one. *)
let compare_ rules ~checked ~exists ~now =
  let one ((file, subject), digest) =
    let standing =
      if not (checked file) then if exists file then Not_checked else Gone
      else match now file subject with
        | None -> Gone
        | Some other -> if other = digest then Approved else Changed in
    { file; subject; standing } in
  List.map one rules

let json t : Json.t =
  `Assoc [ "file", Json.text t.file; "function", Json.text t.subject; "standing", Json.text (List.assoc t.standing named) ]
