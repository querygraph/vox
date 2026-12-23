(* Compile recorded projects again, and compare each report with the recorded one. *)
module J = Yojson.Safe.Util
open Vox_build
open Vox_system

let member name json = J.member name json

(* The recorded reports have another digest of the compiler. *)
let rec difference path (a : Yojson.Safe.t) (b : Yojson.Safe.t) =
  match a, b with
  | _ when String.ends_with ~suffix:".compiler" path -> None
  | `Assoc x, `Assoc y ->
    let names = List.sort_uniq compare (List.map fst x @ List.map fst y) in
    List.find_map (fun n -> difference (path ^ "." ^ n) (member n a) (member n b)) names
  | `List x, `List y when List.compare_lengths x y = 0 ->
    List.find_map Fun.id (List.mapi (fun i (a, b) -> difference (Printf.sprintf "%s[%d]" path i) a b) (List.combine x y))
  | _ ->
    if a = b then None
    else
      let short json = let s = Yojson.Safe.to_string json in if String.length s > 200 then String.sub s 0 200 else s in
      Some (Printf.sprintf "%s\n  expected %s\n  got      %s" path (short a) (short b))

let temporary run =
  let root = Filename.temp_dir "vox-test-" "" in
  let root = Unix.realpath root in
  Fun.protect ~finally:(fun () -> ignore (Process.run [ "rm"; "-r"; root ])) (fun () -> run root)

let compile compiler input root =
  let name = J.to_string (member "name" input) in
  let sources = J.to_assoc (member "sources" input) in
  let source file = Option.map J.to_string (List.assoc_opt ("source/" ^ file) sources) in
  let uses = match member "uses" input with `Assoc uses -> uses | _ -> [] in
  let below file = match List.assoc_opt file uses with Some l -> List.map J.to_string (J.to_list l) | None -> [] in
  let rec closure file = List.concat_map (fun l -> closure l @ [ l ]) (below file) in
  let order = List.fold_left (fun seen f -> if List.mem f seen then seen else seen @ [ f ]) [] (closure name) in
  let build = Compile.start compiler root in
  let one ?only file = Compile.module_ build ?only ~name:file ~source:(Option.get (source file)) ~signature:(source (file ^ "i")) () in
  let libraries = List.map one order in
  let only = match member "selection" (member "report" input) with `Null -> None | s -> J.to_string_option (member "request" s) in
  let caller = one ?only name in
  ignore (Compile.finish build);
  if libraries = [] then caller else Compiler.set [ "libraries", `List libraries ] caller

let () =
  let compiler = Compiler.find () in
  let same = ref 0 and wrong = ref 0 in
  let folders = List.tl (Array.to_list Sys.argv) in
  let one folder =
    let input = Yojson.Safe.from_file (Filename.concat folder "input.json") in
    let expected = member "report" input in
    match difference "" expected (temporary (compile compiler input)) with
    | None -> incr same
    | Some text -> incr wrong; Printf.printf "%s: %s\n%!" (Filename.basename folder) text
    | exception Vox_translate.Issue.Found issue -> incr wrong; Printf.printf "%s: %s:%d %s\n%!" (Filename.basename folder) issue.file issue.span.first.line issue.message
    | exception Failure text -> incr wrong; Printf.printf "%s: failed, %s\n%!" (Filename.basename folder) text in
  List.iter one folders;
  Printf.printf "%d the same, %d different\n" !same !wrong;
  if !wrong > 0 then exit 1
