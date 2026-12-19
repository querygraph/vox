open Aurox.Histogram

let reference s =
  let freq = Array.make 256 0 in
  String.iter (fun c ->
    let key = Char.code c in
    freq.(key) <- freq.(key) + 1) s;
  Iarray.of_array freq

let () =
  let cases = ref 0 in
  let check s =
    let expected = reference s in
    List.iter (fun jobs ->
      List.iter (fun grain ->
        let check name count =
          let result = count ~jobs ~grain s in
          if result <> expected then
            failwith (Printf.sprintf "%s: length %d, jobs %d, grain %d"
              name (String.length s) jobs grain);
          incr cases in
        check "fresh" Fresh.count;
        check "pooled" Pooled.count)
        [1;7;255;256;1024;max_int])
      [1;2;8] in
  List.iter check ["";"a";"\000\255\000";String.init 256 Char.chr;
                   String.make 1025 'a';String.init 4097 (fun i -> Char.chr ((i * 17) mod 256))];
  List.iter (fun count ->
    List.iter (fun (jobs,grain) ->
      match count ~jobs ~grain "abc" with
      | exception Invalid_argument _ -> ()
      | _ -> failwith "accepted invalid jobs or grain")
      [0,1;1,0;-1,2;2,-1]) [Fresh.count; Pooled.count];
  Printf.printf "%d histogram comparisons passed\n" !cases
