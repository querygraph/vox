(* Compare every sorted shelf of up to six books with a plain search, and also the other shelves. *)
open Shelves

let years = [ min_int; 1; 2; max_int ]
let rec shelves n = if n = 0 then [ [] ] else [] :: List.concat_map (fun rest -> List.map (fun y -> y :: rest) years) (shelves (n - 1))

let () =
  let count = ref 0 in
  let compare_ books =
    let shelf = Iarray.of_list books in
    let sorted = List.sort compare books = books in
    let one book =
      let found = place shelf book in
      assert (0 <= found && found <= List.length books);
      if sorted then begin
        assert (found = List.length (List.filter (fun y -> y < book) books));
        assert (copies shelf book = List.length (List.filter (( = ) book) books))
      end;
      incr count in
    List.iter one years;
    assert (newest books = List.fold_left max 0 books) in
  List.iter compare_ (List.sort_uniq compare (shelves 6));
  Printf.printf "%d searches\n" !count
