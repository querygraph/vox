(* Give rejection priority over invalid settings. On accepted
   input the runtime checks jobs before grain, even at length zero. *)
let checks = ref 0

let observed f =
  match f () with
  | exception Invalid_argument s -> Error s
  | value -> Ok value

let check pool ids =
  let expected =
    if Iarray.exists (fun x -> x < 0 || x = max_int) ids then None
    else Some (Iarray.map (fun x -> Int64.(to_int (succ (of_int x)))) ids) in
  let test jobs grain f =
    let answer =
      match expected with
      | None -> Ok None
      | Some _ when jobs < 1 -> Error "invalid parallelism"
      | Some _ when grain < 1 -> Error "invalid parallel range"
      | Some _ -> Ok expected in
    if observed f <> answer then failwith "wrong outcome";
    incr checks in
  test 1 1 (fun () -> Tickets.direct ids);
  let settings = [min_int; -1; 0; 1; 4; max_int] in
  List.iter (fun jobs ->
    test jobs 256 (fun () -> Tickets.fresh ~jobs ids);
    List.iter (fun grain ->
      test jobs grain (fun () -> Tickets.next pool ~grain ~jobs ids)) settings)
    settings

let () =
  Aurox.Parallel.with_pool (fun pool ->
    check pool [: :];
    List.iter (fun n ->
      let normal = Iarray.init n (fun i -> if i mod 3 = 0 then max_int - 1 else i) in
      check pool normal;
      List.iter (fun value ->
        check pool (Iarray.mapi (fun i x -> if i = n - 1 then value else x) normal))
        [min_int; -1; max_int])
      [1; 2; 255; 256; 257; 1025; 4097]);
  Printf.printf "%d calls checked\n" !checks
