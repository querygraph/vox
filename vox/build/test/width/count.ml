let rec length l = match l with [] -> 0 | _ :: rest -> 1 + length rest

let both a b = length a + length b
