open Vox_system

let file = "vox.project.json"
let fail format = Printf.ksprintf failwith format

type t = { folder : string; digest : string; targets : Project.t list }

let modules t =
  let add found m = if List.exists (fun (f : Project.t) -> f.file = m.Project.file) found then found else found @ [ m ] in
  List.fold_left add [] (List.concat_map (fun target -> Project.closure target @ [ target ]) t.targets)

let simple = Str.regexp "^[a-zA-Z][a-zA-Z0-9_]*\\.ml$"

(* Each target with the libraries that it names. *)
let parse folder text =
  let known = Hashtbl.create 16 in
  let unit = function
    | `String name when Str.string_match simple name 0 ->
      let folded = String.lowercase_ascii name in
      if Option.value (Hashtbl.find_opt known folded) ~default:name <> name then fail "ambiguous case of unit %s" name;
      Hashtbl.replace known folded name;
      name
    | _ -> fail "expected a local .ml filename in %s" file in
  let target = function
    | `String _ as name -> unit name, []
    | `Assoc fields when List.sort compare (List.map fst fields) = [ "file"; "using" ] ->
      let name = unit (List.assoc "file" fields) in
      let libraries = match List.assoc "using" fields with `List l -> List.map unit l | one -> [ unit one ] in
      if libraries = [] || List.length (List.sort_uniq compare libraries) <> List.length libraries then
        fail "list each library of %s once in %s" name file;
      name, libraries
    | _ -> fail "expected a .ml name or file and using in %s" file in
  let add found item =
    let name, libraries = target item in
    if List.mem_assoc name found then fail "duplicate target %s" name;
    found @ [ name, libraries ] in
  let rec unique : Yojson.Safe.t -> unit = function
    | `Assoc fields ->
      if List.length (List.sort_uniq compare (List.map fst fields)) <> List.length fields then fail "duplicate key in %s" file;
      List.iter (fun (_, value) -> unique value) fields
    | `List items -> List.iter unique items
    | _ -> () in
  let json = Yojson.Safe.from_string text in
  unique json;
  match json with
  | `Assoc [ "modules", `List (_ :: _ as items) ] ->
    List.map (fun (name, libraries) -> Filename.concat folder name, List.map (Filename.concat folder) libraries) (List.fold_left add [] items)
  | _ -> fail "expected a nonempty modules list in %s" file

let connect uses =
  let libraries = List.concat_map snd uses in
  let made = Hashtbl.create 16 in
  let rec visit path file =
    if List.mem file path then begin
      let rec from = function f :: _ as l when f = file -> l | _ :: rest -> from rest | [] -> [] in
      let cycle = List.map Filename.basename (from (List.rev path) @ [ file ]) in
      let rec steps = function a :: (b :: _ as rest) -> Printf.sprintf "%s uses %s" a b :: steps rest | _ -> [] in
      fail "cycle in vox.project.json, %s" (String.concat ", " (steps cycle))
    end;
    match Hashtbl.find_opt made file with
    | Some m -> m
    | None ->
      let below = List.map (visit (file :: path)) (Option.value (List.assoc_opt file uses) ~default:[]) in
      let m = Project.make ~offered:(List.mem file libraries) file below in
      Hashtbl.replace made file m;
      m in
  List.map (fun (file, _) -> visit [] file) uses

let find folder =
  let path = Filename.concat folder file in
  match Unix.lstat path with
  | exception Unix.Unix_error (ENOENT, _, _) -> None
  | { st_kind = S_REG; _ } ->
    let text = Compiler.read_file path in
    Some { folder; digest = Sha256.string text; targets = connect (parse folder text) }
  | _ -> fail "expected a regular %s" file

let read folder =
  match find folder with Some t -> t | None -> fail "create %s with the modules to check" (Filename.concat folder file)

let real path = try Unix.realpath path with Unix.Unix_error _ -> path

let select ?(using = []) ?only path =
  let listed = match find (Filename.dirname path) with Some plan -> modules plan | None -> [] in
  let known path = List.find_opt (fun (m : Project.t) -> real m.file = real path) listed in
  let found = known path in
  let offered = match found with Some m -> m.offered | None -> false in
  match using, found with
  | [], Some m -> Project.make ?only ~offered path m.uses
  | [], None -> Project.make ?only path []
  | _, _ ->
    let library path = match known path with Some m -> m | None -> Project.make ~offered:true path [] in
    let libraries = List.map library using in
    let files l = List.sort_uniq compare (List.map (fun (m : Project.t) -> real m.file) l) in
    (match found with
     | Some m when files m.uses <> files libraries -> fail "different libraries for %s in %s" (Filename.basename path) file
     | _ -> ());
    Project.make ?only ~offered path libraries

type snapshot = (string * string) list list

let snapshot ?partial t =
  let one target =
    Project.check_paths target;
    List.map (fun (name, text) -> name, Sha256.string text) (Project.sources ?partial target) in
  let all = List.map one t.targets in
  let agree (name, digest) = List.for_all (fun files -> Option.value (List.assoc_opt name files) ~default:digest = digest) all in
  if not (List.for_all (List.for_all agree) all) then failwith "a shared file changed while reading the project";
  all

let validate t saved =
  let now = read t.folder in
  if now.digest <> t.digest || snapshot now <> saved then failwith "changed project during verification"
