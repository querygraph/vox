[@@@vox.only advance]

let display frame = Printf.printf "frame %d\n" frame
let trace frame = display frame; frame

let valid frame last = 0 <= frame && frame <= last
let at_end (frame : int) last = frame = last

let follows frame last next =
  if frame < last then next = frame + 1 else next = 0

let advance frame last =
  if at_end frame last then 0 else frame + 1
