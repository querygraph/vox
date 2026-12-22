(* Compare creating workers for each accepted frame with reusing them.
   In both tasks the direct measurement calls Photos.direct. *)
let size = 262_144
let frame = Iarray.init size (fun i -> (i * 111 + 19) land 255)
let expected = Some (Iarray.map (fun x -> x lxor 255) frame)

let prepare task direct =
  let batch f () =
    if f frame <> expected then failwith "incorrect negative" in
  fun use ->
    if direct then use (batch Photos.direct)
    else if task = 0 then use (batch Photos.fresh)
    else Aurox.Parallel.with_pool (fun pool ->
      use (batch (Photos.reuse pool)))

let () = Runner.series ~size prepare
