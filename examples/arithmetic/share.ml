let indivisible x =
  if 0 <= x && x <= 1 then x <> 1 - x else true
[@@vox.check]
