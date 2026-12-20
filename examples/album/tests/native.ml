open Album

let rec layouts count =
  if count = 1 then [Tile None; Tile (Some false); Tile (Some true)]
  else
    List.concat_map (fun left ->
      let right = layouts (count - left) in
      List.concat_map (fun l -> List.map (fun r -> Spread (l, r)) right)
        (layouts left)) (List.init (count - 1) succ)

let rec compare fallback before after visible =
  match before, after, visible with
  | Tile item, Tile (Some value), Tile photo ->
      assert (value = Option.value ~default:fallback item && photo = value)
  | Spread (l,r), Spread (x,y), Spread (a,b) ->
      compare fallback l x a;
      compare fallback r y b
  | _ -> failwith "changed the layout or lost a tile"

let test page =
  List.iter (fun fallback ->
    let result = fill fallback page in
    assert (filled fallback page && complete result);
    compare fallback page result (render (not fallback) result);
    assert (render fallback page = render fallback result)) [false; true]

let () =
  let count = ref 0 in
  for n = 1 to 6 do
    List.iter (fun page -> incr count; test page) (layouts n)
  done;
  assert (!count = 34_491);
  let spine = ref (Tile None) in
  for n = 1 to 1_500 do
    let leaf = Tile (Some (n mod 3 = 1)) in
    spine := if n mod 2 = 0 then Spread (!spine, leaf)
             else Spread (leaf, !spine)
  done;
  test !spine;
  print_endline "34491 layouts and a spine of depth 1500 with both defaults passed"
