let advance i = if i < max_int then i + 1 else i
let forward i = i <= advance i [@@vox.check]
