open Decoder

let expect message f =
  match f () with
  | _ -> failwith "expected an invalid setting"
  | exception Invalid_argument actual -> assert (actual = message)

let input n =
  let table = [|High; Reserved; Low; Gap|] in
  Iarray.init n (fun i -> table.(i mod 4))

let () =
  let jobs = [min_int; -1; 0; 1; 2; 4; 8; 16; max_int] in
  let grains = [min_int; -1; 0; 1; 2; 7; 256; max_int] in
  let ok = ref 0 and errors = ref 0 in
  Aurox.Parallel.with_pool (fun pool ->
    let check values jobs grain =
      let fresh () = decode_batch ~jobs ~grain values in
      let pooled () = audit pool ~jobs ~grain values in
      if jobs < 1 || grain < 1 then begin
        let reason = if jobs < 1 then "invalid parallelism" else "invalid parallel range" in
        expect reason fresh;
        expect reason pooled;
        incr errors
      end else begin
        let answers = fresh () and verdicts = pooled () in
        assert (Iarray.length answers = Iarray.length values);
        assert (Iarray.length verdicts = Iarray.length values);
        Iarray.iteri (fun i code ->
          let decoded = Iarray.get answers i in
          assert (decoded = decode code);
          assert (encode decoded = code);
          assert (Iarray.get verdicts i)) values;
        incr ok
      end in
    List.iter (fun n ->
      let values = input n in
      List.iter (fun j -> List.iter (check values j) grains) jobs)
      [0; 1; 6; 7; 8; 255; 256; 257; 4097]);
  Printf.printf "%d admissible and %d rejected configurations, fresh and pooled\n" !ok !errors
