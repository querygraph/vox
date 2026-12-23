(* AnTT reads a module from top to bottom. Definitions that need each other go in one block. *)

(* Each block after those that it needs, and otherwise in the order of [items]. This is
   Tarjan's algorithm: an item closes a block if nothing after it leads back to before it. *)
let sort ~name ~needs items =
  let numbers = Hashtbl.create 16 and closed = Hashtbl.create 16 in
  let open_ = ref [] and blocks = ref [] in
  let find other = List.find_opt (fun item -> name item = other) items in
  let rec visit item =
    let number = Hashtbl.length numbers in
    Hashtbl.replace numbers (name item) number;
    open_ := item :: !open_;
    let reach low other =
      match Hashtbl.find_opt numbers (name other) with
      | None -> min low (visit other)
      | Some n -> if Hashtbl.mem closed (name other) then low else min low n in
    let low = List.fold_left reach number (List.filter_map find (needs item)) in
    if low = number then begin
      let rec take = function
        | first :: rest when first == item -> [ first ], rest
        | first :: rest -> let block, rest = take rest in first :: block, rest
        | [] -> invalid_arg "Blocks.sort" in
      let block, rest = take !open_ in
      open_ := rest;
      List.iter (fun item -> Hashtbl.replace closed (name item) ()) block;
      blocks := List.filter (fun item -> List.memq item block) items :: !blocks
    end;
    low in
  List.iter (fun item -> if not (Hashtbl.mem numbers (name item)) then ignore (visit item)) items;
  List.rev !blocks

(* The text of a block. [abbreviated] definitions compute in the types of others. *)
let write ?(abbreviated = false) ?(opening = []) texts =
  let short = if abbreviated then "abbrev " else "" in
  match texts with
  | [ text ] when opening = [] -> short ^ text
  | texts ->
    let indent line = if line = "" then line else "  " ^ line in
    let lines = List.concat_map (String.split_on_char '\n') (opening @ [ String.concat "\n\n" texts ]) in
    String.concat "\n" ((short ^ "mutual") :: List.map indent lines)
