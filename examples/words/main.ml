let () =
  let text = "one two   three" in
  let blank = Iarray.init (String.length text) (fun i -> text.[i] = ' ') in
  Aurox.Parallel.with_pool (fun pool ->
    let marks = Words.mark pool blank in
    Iarray.iteri (fun i start -> if start then Printf.printf "%d\n" i) marks)
