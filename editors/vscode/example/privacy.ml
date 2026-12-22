type answer = Suppress | Redact | Reveal

let disclosure within report =
  if within then Reveal
  else if report then Redact
  else Suppress

let correct within answer =
  match within, answer with
  | true, Reveal -> true
  | false, Suppress -> true
  | _ -> false

let search within =
  disclosure within false
[@@vox.ensures correct]
