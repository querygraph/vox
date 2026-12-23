let rec app xs ys = match xs with [] -> ys | x :: r -> x :: app r ys
let rec len xs = match xs with [] -> true | [_] -> false | _ :: _ :: r -> len r
let f xs ys = len (app xs ys) [@@vox.check]
