let halfway low high =
  if 0 <= low && low <= high then begin
    assert (high - low >= 0);
    low + ((high - low) / 2)
  end
  else 0

let first items =
  let n = Iarray.length items in
  if n > 0 then begin
    assert (n - 1 < n);
    Iarray.get items 0
  end
  else 0

let sign x = if x < 0 then -1 else if x >= 0 then 1 else assert false

let read items i = if 0 <= i && i < Iarray.length items then Some (Iarray.get items i) else None
let reached items = match read items 0 with Some x -> Option.get (Some x) | None -> 0
