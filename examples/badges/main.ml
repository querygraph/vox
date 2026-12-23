open Badges

let show guest =
  let b = badge guest in
  Printf.printf "%s, %s %s\n" (greeting guest) b.title (String.make b.stars '*')

let () =
  List.iter show
    [ { name = "Ada"; company = None; visits = 0 };
      { name = ""; company = Some "Acme"; visits = 2 };
      { name = ""; company = None; visits = 40 } ]
