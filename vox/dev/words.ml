(* The words that AnTT keeps for itself, read from its own source at the pinned revision. The translation
   refuses a function or a type with such a name, from a list of its own. This says when the two differ. *)
let refuse format = Printf.ksprintf failwith format
let table = "antt/crates/antt-elab/src/token.rs"
let root = "antt/crates/antt-text/src/show.rs"

(* No program has one of these as a name, because OxCaml keeps them too. *)
let kept_by_oxcaml =
  [ "and"; "as"; "assert"; "asr"; "begin"; "class"; "constraint"; "do"; "done"; "downto"; "else"; "end"; "exception";
    "external"; "false"; "for"; "fun"; "function"; "functor"; "if"; "in"; "include"; "inherit"; "initializer"; "land";
    "lazy"; "let"; "lor"; "lsl"; "lsr"; "lxor"; "match"; "method"; "mod"; "module"; "mutable"; "new"; "nonrec";
    "object"; "of"; "open"; "or"; "private"; "rec"; "sig"; "struct"; "then"; "to"; "true"; "try"; "type"; "val";
    "virtual"; "when"; "while"; "with" ]

(* The first group of each place where the pattern matches. *)
let all pattern text =
  let form = Str.regexp pattern in
  let rec from at = match Str.search_forward form text at with
    | exception Not_found -> []
    | _ -> let found = Str.matched_group 1 text and next = Str.match_end () in found :: from next in
  from 0

(* A row of the table is a word in quotes, or the name of a constant that another file gives. [show] reads a
   file of AnTT's source. *)
let of_antt show =
  let source = show table in
  let between first last =
    match Str.search_forward (Str.regexp_string first) source 0 with
    | exception Not_found -> refuse "%s has no %s" table first
    | start -> String.sub source start (Str.search_forward (Str.regexp_string last) source start - start) in
  let rows = between "const RESERVED:" "\n];" in
  let constant name = match all ("const " ^ name ^ ": &str = \"\\([^\"]*\\)\"") (show root) with
    | [ word ] -> word
    | _ -> refuse "%s doesn't say what %s is" root name in
  let written = all "\n *(\"\\([^\"]*\\)\"," rows and named = all "\n *(antt_text::show::\\([A-Z_]+\\)," rows in
  if List.length (all "\n *\\((\\)" rows) <> List.length written + List.length named then
    refuse "%s has a row in RESERVED that is neither a word nor a constant of show.rs" table;
  List.filter (fun word -> Vox_translate.Names.simple word && not (List.mem word kept_by_oxcaml))
    (written @ List.map constant named)

let check show =
  let theirs = List.sort_uniq compare (of_antt show) and ours = List.sort_uniq compare Vox_translate.Names.words in
  let only a b = match List.filter (fun word -> not (List.mem word b)) a with [] -> "nothing" | words -> String.concat ", " words in
  if theirs <> ours then
    refuse "Names.words in vox/translate/names.ml differs from RESERVED in %s. Only AnTT has %s. Only Vox has %s."
      table (only theirs ours) (only ours theirs);
  Printf.printf "AnTT keeps %d words that a program could use as names, and Vox refuses each of them.\n" (List.length ours)
