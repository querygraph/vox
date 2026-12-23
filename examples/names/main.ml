open Name

let report s =
  if clean s && valid s then
    Printf.printf "%s starts with %c and has %d digits\n" s (initial s) (digits s)
  else Printf.printf "%S is not a name\n" s

let () = List.iter report [ "x86_64"; "let"; "64bit"; "two words"; "" ]
