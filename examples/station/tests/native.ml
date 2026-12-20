let test_controls () =
  List.iter (fun hot ->
    assert (Wire.level (Fan.drive Fan.Auto hot) = hot);
    assert (Wire.level (Fan.drive Fan.Override hot));
    assert (Fan.cooling Fan.Auto hot && Fan.cooling Fan.Override hot);
    List.iter (fun fault ->
      assert (Wire.level (Lamp.drive hot fault) = (hot || fault));
      assert (Lamp.visible hot fault))
      [true; false])
    [true; false]

let test_sensor n =
  let readings = Iarray.init n (fun i ->
    if i = 0 then min_int else if i = n - 1 then max_int else i - n / 2) in
  List.iter (fun k ->
    let hot = Sensor.hot readings k in
    let ordered = Sensor.ordered readings 0 k in
    assert (Iarray.length hot = n && Iarray.length ordered = n);
    for i = 0 to n - 1 do
      let b = Iarray.get hot i in
      assert (b = (Iarray.get readings i >= k));
      assert (Iarray.get ordered i);
      assert (Wire.level (Fan.drive Fan.Auto b) = b);
      assert (Wire.level (Lamp.drive b false) = b)
    done)
    [min_int; -1; 0; 1; max_int]

let () =
  test_controls ();
  List.iter test_sensor [0; 1; 1023; 1024; 1025; 32769];
  print_endline "controls and 30 batches passed"
