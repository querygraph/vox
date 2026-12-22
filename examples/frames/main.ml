let () =
  let report sizes =
    Printf.printf "ready %b, rejected %b\n"
      (Frames.ready 64 sizes) (Frames.rejected 64 sizes) in
  report [: 12; 64; 32 :];
  report [: 12; 0; 32 :];
  report [: :];
  Printf.printf "incomplete %b\n" (Frames.incomplete [: Some 12; None :])
