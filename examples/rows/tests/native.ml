open Rows

let sizes = [0; 1; 2; 7; 8; 9; 255; 256; 257; 4099]
let widths = [1; 2; 3; 7; 16; 255; 256; 257; max_int]
let settings = [1, 1; 2, 8; 4, 1; 8, 256; max_int, max_int]

let check pool image width =
  let n = Iarray.length image in
  assert (positive width image);
  let actual = number_rows width image in
  assert (Iarray.length actual = n);
  (* Count columns without division. This oracle also covers
     the short last row without padding the image. *)
  let row = ref 0 and column = ref 0 in
  let expected = Iarray.init n (fun i ->
    let r = !row in
    assert (Iarray.get actual i = r);
    assert (numbered width image i r);
    incr column;
    if !column = width then (incr row; column := 0);
    Iarray.get image r) in
  List.iter (fun (jobs, grain) ->
    let pixels = paint pool ~jobs ~grain width image in
    assert (Iarray.length pixels = n);
    Iarray.iteri (fun i v ->
      assert (v = Iarray.get expected i);
      assert (matches width image i v)) pixels) settings

let color i = if i = 0 then min_int else if i = 1 then max_int else -i

let () =
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun n ->
      let image = Iarray.init n color in
      List.iter (fun w ->
        assert (not (positive w image));
        assert (not (numbered w image 0 0));
        assert (not (matches w image 0 0))) [min_int; -1; 0];
      List.iter (check pool image) widths;
      assert (image = Iarray.init n color)) sizes);
  print_endline "90 numbered images and 450 painted images passed"
