let next frame last =
  if Timeline.valid frame last then Some (Timeline.advance frame last)
  else None

let wraps frame last =
  match next frame last with
  | None -> frame < 0 || last < frame
  | Some n -> 0 <= n && n <= last && (n = 0) = (frame = last)
[@@vox.check]
