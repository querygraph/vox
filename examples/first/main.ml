let () =
  let requests = [: ("Ada", true, true); ("Ben", false, false);
                   ("Cleo", true, false); ("Dana", true, false) :] in
  let names = Aurox.Ordered.filter_map ~jobs:2 ~grain:2 ~limit:1
      (fun (name, granted, expired) ->
         if Decision.keep granted expired then Some name else None)
      requests in
  List.iter print_endline names
