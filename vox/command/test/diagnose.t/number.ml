let rec count l = match l with [] -> 0 | (x : int) :: rest -> let n = count rest in if x > 5000 && x < 5010 && n < 9 then n + 1 else n
let none l = count l = 0 [@@vox.check]
