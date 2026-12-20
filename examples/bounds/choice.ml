let covered flags i =
  if 0 <= i && i <= 1 && 1 < Iarray.length flags then
    if Iarray.get flags i then
      Iarray.get flags 0 || Iarray.get flags 1
    else true
  else true
[@@vox.check]
