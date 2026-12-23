(* An archive is a list of files, each a header of 512 bytes and its contents, filled up to a
   multiple of 512. A header of zeros ends it. *)
let block = 512
let filled length = (length + block - 1) / block * block

(* Text in a header ends at the first zero. *)
let text archive at length =
  let field = String.sub archive at length in
  match String.index_opt field '\000' with Some stop -> String.sub field 0 stop | None -> field

type place = { name : string; contents : int; length : int }

let rec entries archive at =
  if at + block > String.length archive || archive.[at] = '\000' then Seq.Nil
  else
    let length = int_of_string ("0o" ^ String.trim (text archive (at + 124) 12)) in
    let folder = if text archive (at + 257) 5 = "ustar" then text archive (at + 345) 155 else "" in
    let name = text archive at 100 in
    let name = if folder = "" then name else folder ^ "/" ^ name in
    let contents = at + block in
    Seq.Cons ({ name; contents; length }, fun () -> entries archive (contents + filled length))

let all wanted archive =
  Seq.filter (fun e -> wanted e.name) (fun () -> entries archive 0)
  |> Seq.map (fun e -> e.name, String.sub archive e.contents e.length) |> List.of_seq

let find wanted archive =
  Seq.find (fun e -> wanted e.name) (fun () -> entries archive 0)
  |> Option.map (fun e -> String.sub archive e.contents e.length)

type entry = File of string | Program of string | Link of string  (* to a program *)

let header ?(program = false) ?link name length =
  if String.length name >= 100 then failwith ("a shorter module name is needed for " ^ name);
  let header = Bytes.make block '\000' in
  let put at text = Bytes.blit_string text 0 header at (String.length text) in
  put 0 name;
  put 100 (if program then "0000755" else "0000644"); put 108 "0000000"; put 116 "0000000";
  put 124 (Printf.sprintf "%011o" length);
  put 136 "00000000000";
  (match link with Some target -> put 156 "1"; put 157 target | None -> put 156 "0");
  put 257 "ustar"; put 263 "00";
  (* The sum of all bytes, with spaces where it goes itself. *)
  put 148 "        ";
  let sum = Bytes.fold_left (fun sum c -> sum + Char.code c) 0 header in
  put 148 (Printf.sprintf "%06o\000 " sum);
  Bytes.to_string header

let write result (name, entry) =
  let file ?program contents =
    let length = String.length contents in
    Buffer.add_string result (header ?program name length);
    Buffer.add_string result contents;
    Buffer.add_string result (String.make (filled length - length) '\000') in
  match entry with
  | File contents -> file contents
  | Program contents -> file ~program:true contents
  | Link target -> Buffer.add_string result (header ~program:true ~link:target name 0)

let stop = String.make (2 * block) '\000'

let add archive files =
  let last = Seq.fold_left (fun _ e -> e.contents + filled e.length) 0 (fun () -> entries archive 0) in
  let result = Buffer.create (last + 65536) in
  Buffer.add_substring result archive 0 last;
  List.iter (fun (name, contents) -> write result (name, File contents)) files;
  Buffer.add_string result stop;
  Buffer.contents result

(* An archive for others ends as those of most programs do, at a multiple of 20 blocks. *)
let create entries =
  let result = Buffer.create 1_000_000 in
  List.iter (write result) entries;
  Buffer.add_string result stop;
  let record = 20 * block in
  Buffer.add_string result (String.make ((record - (Buffer.length result mod record)) mod record) '\000');
  Buffer.contents result
