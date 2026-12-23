(* One spelling for each JSON value, so that its digest identifies it: sorted keys, no spaces, and
   only ASCII. Approved rules carry such digests, so this can never change. *)
let quote buffer text =
  let escape code = Printf.bprintf buffer "\\u%04x" code in
  Buffer.add_char buffer '"';
  let rec go at =
    if at < String.length text then begin
      let decoded = String.get_utf_8_uchar text at in
      let code = Uchar.to_int (Uchar.utf_decode_uchar decoded) in
      (match code with
       | 0x22 -> Buffer.add_string buffer "\\\""
       | 0x5c -> Buffer.add_string buffer "\\\\"
       | 0x0a -> Buffer.add_string buffer "\\n"
       | 0x0d -> Buffer.add_string buffer "\\r"
       | 0x09 -> Buffer.add_string buffer "\\t"
       | 0x08 -> Buffer.add_string buffer "\\b"
       | 0x0c -> Buffer.add_string buffer "\\f"
       | c when c < 0x20 || (c > 0x7e && c < 0x10000) -> if c = 0x7f then Buffer.add_char buffer '\x7f' else escape c
       | c when c >= 0x10000 ->
         let rest = c - 0x10000 in
         escape (0xd800 lor (rest lsr 10));
         escape (0xdc00 lor (rest land 0x3ff))
       | c -> Buffer.add_char buffer (Char.chr c));
      go (at + Uchar.utf_decode_length decoded)
    end in
  go 0;
  Buffer.add_char buffer '"'

let rec write buffer : Yojson.Safe.t -> unit = function
  | `Null -> Buffer.add_string buffer "null"
  | `Bool b -> Buffer.add_string buffer (string_of_bool b)
  | `Int n -> Buffer.add_string buffer (string_of_int n)
  | `Intlit n -> Buffer.add_string buffer n
  | `Float _ | `Tuple _ | `Variant _ -> invalid_arg "Canonical: expected text, whole numbers, lists and objects"
  | `String s -> quote buffer s
  | `List items ->
    Buffer.add_char buffer '[';
    List.iteri (fun i item -> if i > 0 then Buffer.add_char buffer ','; write buffer item) items;
    Buffer.add_char buffer ']'
  | `Assoc fields ->
    let fields = List.sort (fun (a, _) (b, _) -> String.compare a b) fields in
    Buffer.add_char buffer '{';
    let field i (name, value) =
      if i > 0 then Buffer.add_char buffer ',';
      quote buffer name;
      Buffer.add_char buffer ':';
      write buffer value in
    List.iteri field fields;
    Buffer.add_char buffer '}'

let to_string json =
  let buffer = Buffer.create 1024 in
  write buffer json;
  Buffer.contents buffer

let digest json = Sha256.string (to_string json)
