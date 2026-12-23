open Signal

let name = function Red -> "red" | Green -> "green" | Amber -> "amber"

let () =
  let rec run n signal =
    if n > 0 then begin
      let after = tick signal in
      if after.light <> signal.light then
        Printf.printf "%s for %d seconds\n" (name after.light) after.left;
      run (n - 1) after
    end in
  run 60 { light = Green; left = 2 };
  Printf.printf "red and amber %b, green and amber %b\n"
    (safe { light = Red; left = 9 } { light = Amber; left = 3 })
    (safe { light = Green; left = 9 } { light = Amber; left = 3 })
