(* Additional callbacks on the exact runtime that ran the image proof. *)
module P = Aurox.Parallel
exception Bad of int

let size = 65_536

let skew i =
  let x = ref (i + 1) in
  let cost = if i / 256 mod 8 = 0 then 1_017 else 1 in
  for _ = 1 to cost do
    x := (!x * 48271 + 1) land 0x3fff_ffff
  done;
  !x

let prepare task direct =
  let grain = if task = 0 then 1 else 256 in
  let batch f inspect =
    fun use ->
      if direct then use (fun () -> inspect (fun () -> Iarray.init size f))
      else P.with_pool (fun pool ->
        use (fun () -> inspect (fun () -> P.init ~pool ~jobs:8 ~grain size f))) in
  let check f =
    let expected = Iarray.init size f in
    batch f (fun run -> if run () <> expected then failwith "different results") in
  let errors first fails =
    batch (fun i -> if fails i then raise (Bad i) else i) (fun run ->
      match run () with
      | exception Bad i when i = first -> ()
      | _ -> failwith "wrong exception") in
  match task with
  | 0 -> check Fun.id
  | 1 -> check skew
  | 2 -> check (fun i -> if i land 1 = 0 then Some i else None)
  | 3 -> check (fun i -> 0.25 *. float_of_int i)
  | 4 -> errors 65_000 (fun i -> i = 65_000 || i = 65_280 || i = size - 1)
  | 5 -> errors 257 (fun i -> i >= 257)
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
