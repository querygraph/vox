(* Compare an even spread of ages with the two price boundaries. *)
let size = 262_144

let () =
  let task = int_of_string Sys.argv.(3) in
  let ages = Iarray.init size (fun i ->
    if task = 0 then i mod 96
    else match i land 7 with
      | 0 -> 11
      | 1 -> 12
      | 2 -> 64
      | 3 -> 65
      | 4 -> 0
      | 5 -> -1
      | 6 -> min_int
      | _ -> max_int) in
  let expected = Iarray.map (fun age ->
    if age < 0 then None
    else if age <= 11 then Some 0
    else if age >= 65 then Some 100
    else Some 250) ages in
  let check i =
    let fare = Gate.buy (Iarray.get ages i) in
    Option.equal Int.equal fare (Iarray.get expected i) in
  Runner.run ~size ~depth:task ~grain:256 ~failure:"fares" check
