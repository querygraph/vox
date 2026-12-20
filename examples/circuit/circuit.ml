let rec trip level = function
  | [] -> level
  | true :: rest ->
      Polarity.convert (trip (Polarity.convert level) rest)
  | false :: rest -> trip level rest

let restored level path =
  if level then trip level path else not (trip level path)
