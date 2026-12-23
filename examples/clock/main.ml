open Clock

let print { hours; minutes; seconds } = Printf.printf "%02d:%02d:%02d\n" hours minutes seconds

let () =
  print (time_of 0);
  print (time_of 45296);
  print (time_of (later ~by:(12 * hour) 45296))
