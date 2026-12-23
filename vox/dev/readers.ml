(* Check that each reading edition has every example, link and screenshot of the manuscript. *)
open Vox_system

let read = Vox_build.Compiler.read_file
let refuse format = Printf.ksprintf failwith format

let output command = match Process.run command with
  | { status = Exited 0; out; _ } -> out
  | { err; _ } -> refuse "%s failed. %s" (List.hd command) err

type page = {
  blocks : string list;
  images : (string * string) list;  (** the text and the source *)
  captions : string list;
  targets : string list;
  links : (string * string) list;  (** to a place in this edition: the page, or nothing, and the place *)
}

let trimmed_newlines text =
  let rec start i = if i < String.length text && text.[i] = '\n' then start (i + 1) else i in
  let rec stop i = if i > 0 && text.[i - 1] = '\n' then stop (i - 1) else i in
  let start = start 0 in
  String.sub text start (max 0 (stop (String.length text) - start))
let words text = String.concat " " (List.filter (( <> ) "") (Str.split (Str.regexp "[ \t\n]+") text))

let page text =
  let local href = match String.index_opt href '#' with
    | Some i when not (Str.string_match (Str.regexp "^\\([a-zA-Z][a-zA-Z0-9+.-]*:\\|//\\)") href 0) ->
      let place = String.sub href (i + 1) (String.length href - i - 1) in
      if place = "" then [] else [ String.sub href 0 i, place ]
    | _ -> [] in
  let caption = ref None and code = ref None in
  let add part piece = Option.iter (fun b -> Buffer.add_string b piece) !part in
  let close part = let text = Option.fold ~none:"" ~some:Buffer.contents !part in part := None; text in
  let one p (event : Markup.event) = match event with
    | Text piece -> add caption piece; add code piece; p
    | Start (tag, fields) ->
      let field name = List.assoc_opt name fields in
      let p = { p with targets = Option.to_list (field "id") @ p.targets } in
      (match tag with
       | "a" -> { p with links = Option.fold ~none:[] ~some:local (field "href") @ p.links }
       | "figcaption" -> caption := Some (Buffer.create 80); p
       | "pre" -> code := Some (Buffer.create 400); p
       | "img" -> { p with images = (Option.value (field "alt") ~default:"", List.assoc "src" fields) :: p.images }
       | _ -> p)
    | End "figcaption" -> { p with captions = words (close caption) :: p.captions }
    | End "pre" -> { p with blocks = trimmed_newlines (close code) :: p.blocks }
    | End _ -> p in
  let p = List.fold_left one { blocks = []; images = []; captions = []; targets = []; links = [] } (Markup.events text) in
  { p with blocks = List.rev p.blocks; images = List.rev p.images; captions = List.rev p.captions }

(* [picture page source] gives the bytes of an image. *)
let check label documents ~examples ~screenshots ~picture =
  let pages = List.map (fun (name, text) -> name, page text) documents in
  let rec same number = function
    | [], [] -> ()
    | a :: rest, b :: others when a = b -> same (number + 1) (rest, others)
    | a, _ -> refuse "%s changed example %d: %s" label number (match a with t :: _ -> t | [] -> "one too many") in
  same 1 (examples, List.concat_map (fun (_, p) -> p.blocks) pages);
  let link name (path, place) =
    let target = if path = "" then name else Markup.resolve name path in
    match List.assoc_opt target pages with
    | Some p when List.mem (Markup.decoded place) p.targets -> ()
    | _ -> refuse "%s has a broken link in %s: %s#%s" label name path place in
  let shown (name, p) =
    List.iter (link name) p.links;
    (* The publisher also adds the cover. *)
    let images = List.filter (fun (alt, _) -> List.mem_assoc alt screenshots) p.images in
    if p.captions <> List.map fst images then refuse "%s changed a screenshot caption in %s" label name;
    let one (alt, source) =
      if picture name source <> read (List.assoc alt screenshots) then refuse "%s changed the screenshot %s" label alt;
      alt in
    List.map one images in
  if List.concat_map shown pages <> List.map fst screenshots then refuse "%s changed the order of the screenshots" label;
  Printf.printf "%s has the %d examples and %d screenshots, and its links work.\n%!" label (List.length examples) (List.length screenshots)

(* Pandoc fills tabs in sample output up to columns of four. *)
let expanded text =
  let line text =
    let b = Buffer.create (String.length text) in
    let one column = function
      | '\t' -> let n = 4 - (column mod 4) in Buffer.add_string b (String.make n ' '); column + n
      | c -> Buffer.add_char b c; if Char.code c land 0xC0 = 0x80 then column else column + 1 in
    ignore (String.fold_left one 0 text);
    Buffer.contents b in
  String.concat "\n" (List.map line (String.split_on_char '\n' text))

let manuscript text =
  let one (block, blocks, shots) line = match block with
    | Some lines when String.starts_with ~prefix:"```" line -> None, expanded (trimmed_newlines (String.concat "\n" (List.rev lines))) :: blocks, shots
    | Some lines -> Some (line :: lines), blocks, shots
    | None when String.starts_with ~prefix:"```" line -> Some [], blocks, shots
    | None when Str.string_match Guide.screenshot line 0 -> None, blocks, (Str.matched_group 1 line, Str.matched_group 2 line) :: shots
    | None -> None, blocks, shots in
  let _, blocks, shots = List.fold_left one (None, [], []) (String.split_on_char '\n' text) in
  let files = Guide.files_in Guide.screens in
  if List.sort compare (List.map snd shots) <> files then failwith "Use each screenshot once";
  List.rev blocks, List.rev shots

let base64 text =
  let value = function
    | 'A' .. 'Z' as c -> Char.code c - 65 | 'a' .. 'z' as c -> Char.code c - 71 | '0' .. '9' as c -> Char.code c + 4
    | '+' -> 62 | '/' -> 63 | c -> refuse "unexpected %C in an image" c in
  let b = Buffer.create (String.length text) in
  let one (bits, size) c =
    if c = '=' then bits, size
    else
      let bits = (bits lsl 6) lor value c and size = size + 6 in
      if size < 8 then bits, size
      else (Buffer.add_char b (Char.chr ((bits lsr (size - 8)) land 255)); bits land ((1 lsl (size - 8)) - 1), size - 8) in
  ignore (String.fold_left one (0, 0) text);
  Buffer.contents b

let inline label name source =
  let prefix = "data:image/png;base64," in
  if not (String.starts_with ~prefix source) then refuse "%s needs an offline screenshot in %s" label name;
  base64 (String.sub source (String.length prefix) (String.length source - String.length prefix))

(* The first page of the EPUB, its picture and the reading order *)
let opened epub =
  let inside name = output [ "unzip"; "-p"; epub; name ] in
  let starts name text = List.filter_map (function
      | Markup.Start (tag, fields) when List.nth (List.rev (String.split_on_char ':' tag)) 0 = name -> Some fields
      | _ -> None) (Markup.events text) in
  let opf = List.assoc "full-path" (List.hd (starts "rootfile" (inside "META-INF/container.xml"))) in
  let package = inside opf in
  let items = starts "item" package in
  let place fields = Markup.resolve opf (List.assoc "href" fields) in
  let by_id fields = List.find (fun item -> List.assoc "id" item = List.assoc "idref" fields) items in
  let spine = List.map (fun fields -> place (by_id fields)) (starts "itemref" package) in
  let is_cover fields = List.mem "cover-image" (String.split_on_char ' ' (Option.value (List.assoc_opt "properties" fields) ~default:"")) in
  let cover = place (List.find is_cover items) in
  let first = List.hd spine in
  let pictures = List.concat_map (function
      | Markup.Start (_, fields) -> List.filter_map (fun (k, v) -> if List.mem k [ "src"; "xlink:href" ] then Some (Markup.resolve first v) else None) fields
      | _ -> []) (Markup.events (inside first)) in
  if not (List.mem cover pictures && inside cover = read "cover/vox-cover.png") then
    failwith "The first EPUB page and thumbnail must use cover/vox-cover.png";
  inside, spine

let imprint pdf =
  let links = output [ "pdfinfo"; "-f"; "2"; "-l"; "2"; "-url"; pdf ] in
  let one url = if Guide.count url links = 0 then refuse "Missing PDF imprint link to %s" url in
  List.iter one [ "https://chiefscientist.org"; "https://firstpair.press" ]

let check_all epub =
  imprint (Filename.remove_extension epub ^ ".pdf");
  let folder = Filename.dirname epub in
  let examples, screenshots = manuscript (read Guide.out) in
  let inside, spine = opened epub in
  check "EPUB" (List.map (fun p -> p, inside p) spine) ~examples ~screenshots ~picture:(fun page source -> inside (Markup.resolve page source));
  check "HTML" [ "vox.html", read (Filename.concat folder "vox.html") ] ~examples ~screenshots ~picture:(inline "HTML");
  let chapters = Filename.concat folder "vox-chapters" in
  let names = List.filter (fun n -> Str.string_match (Str.regexp "chapter-.*\\.html$") n 0) (List.sort compare (Array.to_list (Sys.readdir chapters))) in
  check "Chapters" (List.map (fun n -> n, read (Filename.concat chapters n)) names) ~examples ~screenshots
    ~picture:(fun name source ->
      (* Pandoc copies the PNG next to the chapters, or puts it into the page. *)
      if String.starts_with ~prefix:"data:" source then inline "Chapters" name source else read (Filename.concat chapters source))
