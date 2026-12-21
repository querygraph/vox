type reading = { station : int; level : int }
let clamp x = if x.level < 0 then { x with level = 0 } else x
let clean x = (clamp x).level >= 0
