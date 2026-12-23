let gap (a : int iarray) (b : int iarray) i =
  if 0 <= i && i < Iarray.length a && i < Iarray.length b then
    let x = Iarray.get a i in
    let y = Iarray.get b i in
    if x < 0 && y >= 0 then 1
    else if x >= 0 && y < 0 then 2
    else 3
  else 0

let same_place (a : int iarray) i j =
  if 0 <= i && i < Iarray.length a && 0 <= j && j < Iarray.length a then
    let x = Iarray.get a i in
    let y = Iarray.get a j in
    i <> j || x = y
  else true
[@@vox.check]

let flags (a : bool iarray) (b : bool iarray) i =
  if 0 <= i && i < Iarray.length a && i < Iarray.length b then
    let p = Iarray.get a i in
    let q = Iarray.get b i in
    if p then if q then 1 else 2 else if q then 3 else 4
  else 0

let choices (a : int option iarray) i j =
  if 0 <= i && i < Iarray.length a && 0 <= j && j < Iarray.length a then
    match Iarray.get a i with
    | Some x -> (match Iarray.get a j with Some y -> i <> j || x = y | None -> i <> j)
    | None -> (match Iarray.get a j with Some _ -> i <> j | None -> true)
  else true
[@@vox.check]
