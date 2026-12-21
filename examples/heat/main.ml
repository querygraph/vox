let show flags =
  Iarray.iteri (fun i hot -> if hot then Printf.printf "%d\n" i) flags

let empty label run =
  match run ~jobs:0 ~grain:0 25 [: :] with
  | exception Invalid_argument message -> Printf.printf "%s %s\n" label message
  | _ -> failwith "expected a rejected setting"

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let readings = [: 17; 26; 25; 34; 22 :] in
    show (Heat.scan pool ~jobs:4 ~grain:2 25 readings);
    empty "scan" (Heat.scan pool);
    empty "items" Heat.items)
