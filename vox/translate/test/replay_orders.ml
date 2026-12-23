(* Ask recorded questions about inequalities again, and compare the proofs byte for byte. *)
open Vox_translate
module J = Yojson.Safe.Util

let rec term j =
  match J.to_list j with
  | [ base; steps ] -> Term.extend (J.to_string steps) (Term.atom (J.to_string base))
  | [ base; steps; parts ] ->
    (match J.to_list parts with
     | [ op; a; b ] ->
       let op = if J.to_string op = "plus" then Term.Plus else Minus in
       let whole = Term.combine op (term a) (term b) in
       if whole.base <> J.to_string base then failwith "a sum is spelled differently";
       Term.extend (J.to_string steps) whole
     | _ -> failwith "parts")
  | _ -> failwith "term"

let fact j =
  match J.to_list j with
  | [ left; right; proof ] -> { Order.left = term left; right = term right; proof = J.to_string proof }
  | _ -> failwith "fact"

let ask line =
  let j = Yojson.Safe.from_string line in
  let facts = List.map fact (J.to_list (J.member "facts" j)) in
  let search =
    match J.member "linear" j with
    | `Null -> None
    | linear ->
      let table name value = List.map (fun (x, v) -> x, value v) (J.to_assoc (J.member name linear)) in
      let anchors = table "anchors" (fun v -> Z.of_string (J.to_string v)) in
      let limits = table "limits" J.to_string in
      let positive = Digits.positive ~anchors:((Term.one, Z.one) :: anchors) ~assume:(fun x -> List.assoc x limits) in
      Some (Certificate.derive ~anchors ~positive ~limit:(J.to_int (J.member "limit" linear)))
  in
  let order = Order.make ?search facts in
  let answer () =
    match J.member "goal" j with
    | `Null -> Order.contradiction order
    | goal ->
      match J.to_list goal with
      | [ a; b ] -> Order.prove order (term a) (term b)
      | _ -> failwith "goal" in
  let expected = J.member "answer" j in
  fun () ->
    match answer (), expected with
    | None, `Null -> true
    | Some proof, `String expected -> String.equal proof expected
    | exception Certificate.Large _ -> J.member "error" expected = `String "Large"
    | _ -> false

let () =
  let files = List.tl (Array.to_list Sys.argv) in
  let questions = List.concat_map (fun file -> In_channel.with_open_bin file In_channel.input_all
    |> String.split_on_char '\n' |> List.filter (( <> ) "") |> List.map (fun l -> file, l, ask l)) files in
  let start = Unix.gettimeofday () in
  let wrong = List.filter (fun (_, _, ask) -> not (ask ())) questions in
  let seconds = Unix.gettimeofday () -. start in
  Printf.printf "%d questions, %d different, %.3f s\n" (List.length questions) (List.length wrong) seconds;
  List.iteri (fun i (file, line, _) ->
    if i < 3 then Printf.printf "%s %s\n" file (String.sub line 0 (min 600 (String.length line)))) wrong;
  if wrong <> [] then exit 1
