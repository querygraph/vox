(* The JSON that reports are made of. *)
open Vox_translate

type t = Yojson.Safe.t

let text s : t = `String s
let texts l : t = `List (List.map text l)
let object_ f l : t = `Assoc (List.map f l)

(* A field that is only there if it says something. *)
let optional name f = function None -> [] | Some value -> [ name, f value ]
let nonempty name f = function [] -> [] | l -> [ name, f l ]

let position (p : Issue.position) : t = `List [ `Int p.line; `Int p.column ]
let span (s : Issue.span) : t = `List [ position s.first; position s.last ]

let whole n : t = if Z.fits_int n then `Int (Z.to_int n) else `Intlit (Z.to_string n)

let rec ty (t : Program.ty) : t =
  match t with
  | Param i -> `List [ text "param"; `Int i ]
  | Data (name, args) -> `List (text "data" :: text name :: List.map ty args)
  | Arrow parts -> `List (text "arrow" :: List.map ty parts)
  | Tuple parts -> `List (text "tuple" :: List.map ty parts)
  | Capability name -> `List [ text "capability"; text name ]

let issue (i : Issue.t) : t =
  `Assoc [ "path", text i.file; "span", span i.span; "code", text i.code; "category", text i.category; "message", text i.message ]
