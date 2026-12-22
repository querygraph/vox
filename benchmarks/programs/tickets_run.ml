(* Same checked call, different chunk size. The direct path is identical. *)
let size = 262_144
let ids = Iarray.init size (fun i -> if i mod 17 = 0 then max_int - 1 else i)
let expected = Some (Iarray.map (fun x -> Int64.(to_int (succ (of_int x)))) ids)

let prepare task direct =
  let grain = if task = 0 then 16 else 1024 in
  let batch f () =
    if f ids <> expected then failwith "wrong update" in
  fun use ->
    if direct then use (batch Tickets.direct)
    else Aurox.Parallel.with_pool (fun workers ->
      use (batch (Tickets.next workers ~jobs:8 ~grain)))

let () = Runner.series ~size prepare
