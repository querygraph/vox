(* The little of HTML and XML that the checks of the reading editions need. *)

type event = Start of string * (string * string) list | End of string | Text of string

let entity name =
  let code number = match int_of_string_opt number with
    | Some n when Uchar.is_valid n -> let b = Buffer.create 4 in Buffer.add_utf_8_uchar b (Uchar.of_int n); Some (Buffer.contents b)
    | _ -> None in
  match name with
  | "amp" -> Some "&" | "lt" -> Some "<" | "gt" -> Some ">" | "quot" -> Some "\"" | "apos" -> Some "'"
  | "nbsp" -> Some "\u{a0}"
  | _ when String.starts_with ~prefix:"#x" name || String.starts_with ~prefix:"#X" name -> code ("0x" ^ String.sub name 2 (String.length name - 2))
  | _ when String.starts_with ~prefix:"#" name -> code (String.sub name 1 (String.length name - 1))
  | _ -> None

let unescape text =
  let one t =
    let whole = Str.matched_string t in
    Option.value (entity (String.sub whole 1 (String.length whole - 2))) ~default:whole in
  Str.global_substitute (Str.regexp "&#?[A-Za-z0-9]+;") one text

let attributes text =
  let form = Str.regexp "\\([^ \t\n=/\"']+\\)[ \t\n]*=[ \t\n]*\\(\"\\([^\"]*\\)\"\\|'\\([^']*\\)'\\)" in
  let rec from at =
    match Str.search_forward form text at with
    | exception Not_found -> []
    | _ ->
      let name = Str.matched_group 1 text and stop = Str.match_end () in
      let value = try Str.matched_group 3 text with Not_found -> Str.matched_group 4 text in
      (name, unescape value) :: from stop in
  from 0

(* Where a tag ends. A quoted value may have a > in it. *)
let rec tag_end text at quote =
  match text.[at], quote with
  | '>', None -> at
  | ('"' | '\'' as c), None -> tag_end text (at + 1) (Some c)
  | c, Some q when c = q -> tag_end text (at + 1) None
  | _ -> tag_end text (at + 1) quote

let after text at stop = match Str.search_forward (Str.regexp_string stop) text at with
  | found -> found + String.length stop
  | exception Not_found -> String.length text

let events text =
  let length = String.length text in
  let rec from at found =
    if at >= length then List.rev found
    else if text.[at] <> '<' then
      let stop = Option.value (String.index_from_opt text at '<') ~default:length in
      from stop (Text (unescape (String.sub text at (stop - at))) :: found)
    else if at + 3 < length && String.sub text at 4 = "<!--" then from (after text at "-->") found
    else
      let stop = tag_end text at None in
      let inside = String.sub text (at + 1) (stop - at - 1) in
      match inside.[0] with
      | '!' | '?' -> from (stop + 1) found
      | '/' -> from (stop + 1) (End (String.trim (String.sub inside 1 (String.length inside - 1))) :: found)
      | _ ->
        let size = Option.value (Option.map fst (Str.(try Some (search_forward (regexp "[ \t\n/]") inside 0, ()) with Not_found -> None))) ~default:(String.length inside) in
        let name = String.sub inside 0 size in
        let start = Start (name, attributes (String.sub inside size (String.length inside - size))) in
        match name with
        | "script" | "style" -> from (after text stop ("</" ^ name ^ ">")) (End name :: start :: found)
        | _ -> from (stop + 1) (if String.ends_with ~suffix:"/" inside then End name :: start :: found else start :: found) in
  from 0 []

let decoded link =
  let one t = String.make 1 (Char.chr (int_of_string ("0x" ^ Str.matched_group 1 t))) in
  Str.global_substitute (Str.regexp "%\\([0-9A-Fa-f][0-9A-Fa-f]\\)") one link

(* The path that a link in a page names. *)
let resolve page link =
  let step path = function
    | "" | "." -> path
    | ".." -> (match path with _ :: rest -> rest | [] -> [ ".." ])
    | name -> name :: path in
  let folder = match Filename.dirname page with "." -> "" | f -> f in
  String.split_on_char '/' (folder ^ "/" ^ decoded link) |> List.fold_left step [] |> List.rev |> String.concat "/"
