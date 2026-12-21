let positive width (_ : int iarray) = width > 0

let numbered width (image : int iarray) i row =
  0 < width && 0 <= i && i < Iarray.length image &&
  0 <= row && row <= i && row = i / width

let number_rows width (image : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length image)
    (fun i -> i / width)

let matches width (colors : int iarray) i pixel =
  0 < width && 0 <= i && i < Iarray.length colors &&
  pixel = Iarray.get colors (i / width)

let paint pool ~jobs ~grain width (colors : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length colors)
    (fun i -> Iarray.get colors (i / width))
