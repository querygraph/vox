(* Random programs. The compiler ran each of them, and the properties say what it returned. AnTT has
   to compute the same from the text that Vox writes for it. *)
type shape = Dot | Bar of int | Box of int * bool
let rec f0 (a0 : int list) : shape = match a0 with [] -> (Bar (if false then 2 else 1)) | _ :: r -> (if (if true then (let v1 = true in v1) else (if true then false else false)) then (if (if false then false else false) then (Box (2, true)) else (f0 r)) else (if (match r with [] -> true | _ -> false) then Dot else (if false then Dot else Dot)))
let fact0_0 (n : int) = n <> 1 || (match f0 [2; 4] with Bar 1 -> true | _ -> false) [@@vox.check]
let fact0_1 (n : int) = n <> 1 || (match f0 [9; 8] with Bar 1 -> true | _ -> false) [@@vox.check]
let fact0_2 (n : int) = n <> 1 || (match f0 [] with Bar 1 -> true | _ -> false) [@@vox.check]
let f1 (a0 : int list) (a1 : (int * bool)) (a2 : shape) : shape = match a0 with [] -> Dot | x :: r -> (if (if true then (if false then false else false) else (true || true)) then (match a2 with Dot -> (match a1 with v4, v5 -> a2) | Bar v1 -> (if false then a2 else a2) | Box (v2, v3) -> (if v3 then a2 else a2)) else a2)
let fact1_0 (n : int) = n <> 1 || (match f1 [(-2); (-3)] (5, false) Dot with Dot -> true | _ -> false) [@@vox.check]
let fact1_1 (n : int) = n <> 1 || (match f1 [0] (6, true) (Bar (-1)) with Bar (-1) -> true | _ -> false) [@@vox.check]
let fact1_2 (n : int) = n <> 1 || (match f1 [(-3); (-3)] (4, true) (Box (1, false)) with Box (1, false) -> true | _ -> false) [@@vox.check]
let f2 (a0 : (int * bool)) (a1 : int list) : int option = (if (match a0 with v1, v2 -> v2) then (match a1 with v3 :: v4 :: v5 -> None | [] -> None | _ -> None) else (match a1 with [ _ ] -> None | [] -> None | v7 :: v8 -> None))
let fact2_0 (n : int) = n <> 1 || (match f2 (6, false) [0; 8; 7] with None -> true | _ -> false) [@@vox.check]
let fact2_1 (n : int) = n <> 1 || (match f2 (6, true) [] with None -> true | _ -> false) [@@vox.check]
let fact2_2 (n : int) = n <> 1 || (match f2 (1, true) [3; (-1); 6] with None -> true | _ -> false) [@@vox.check]
let rec f3 (a0 : int list) (a1 : shape) (a2 : int option) : bool = match a0 with [] -> (match a1 with Dot -> true | Bar _ -> false | Box (v1, v2) -> v2) | x :: r -> (f3 r (match a0 with [ v3 ] -> a1 | v4 :: _ :: v5 -> a1 | [] -> a1 | _ :: v6 -> a1) (if false then a2 else a2))
let fact3_0 (n : int) = n <> 1 || (match f3 [2; 3] (Box (2, false)) (Some (-1)) with false -> true | _ -> false) [@@vox.check]
let fact3_1 (n : int) = n <> 1 || (match f3 [] Dot None with true -> true | _ -> false) [@@vox.check]
let fact3_2 (n : int) = n <> 1 || (match f3 [] Dot None with true -> true | _ -> false) [@@vox.check]
let f4 (a0 : int list) : bool = match a0 with [] -> ((if false then false else true) && (let v1 = [] in true)) | x :: r -> ((if true then true else false) || (x = x))
let fact4_0 (n : int) = n <> 1 || (match f4 [] with true -> true | _ -> false) [@@vox.check]
let fact4_1 (n : int) = n <> 1 || (match f4 [] with true -> true | _ -> false) [@@vox.check]
let fact4_2 (n : int) = n <> 1 || (match f4 [9; 0] with true -> true | _ -> false) [@@vox.check]
let f5 (a0 : int list) (a1 : (int * bool)) (a2 : bool) : shape = match a0 with [] -> Dot | _ :: r -> (let v1 = (let v2 = a2 in a2) in (match a0 with [] -> Dot | v3 :: v4 -> Dot))
let fact5_0 (n : int) = n <> 1 || (match f5 [] (3, false) true with Dot -> true | _ -> false) [@@vox.check]
let fact5_1 (n : int) = n <> 1 || (match f5 [2] (2, false) false with Dot -> true | _ -> false) [@@vox.check]
let fact5_2 (n : int) = n <> 1 || (match f5 [2] (2, true) false with Dot -> true | _ -> false) [@@vox.check]
let f6 (a0 : shape) (a1 : bool) : bool = ((match a0 with Dot -> (if a1 then 6 else 7) | Bar v1 -> v1 | Box (v2, v3) -> v2) >= (if a1 then (match a0 with Dot -> 0 | Bar _ -> 3 | _ -> 9) else (match a0 with Dot -> 5 | Bar v5 -> v5 | Box (v6, v7) -> v6)))
let fact6_0 (n : int) = n <> 1 || (match f6 Dot false with true -> true | _ -> false) [@@vox.check]
let fact6_1 (n : int) = n <> 1 || (match f6 (Bar 7) false with true -> true | _ -> false) [@@vox.check]
let fact6_2 (n : int) = n <> 1 || (match f6 (Box (9, false)) true with true -> true | _ -> false) [@@vox.check]
let f7 (a0 : int list) (a1 : int) (a2 : int) : int list = (match a0 with [] -> ((let v1 = (Bar a1) in (a2 mod 4)) :: (a2 :: (let v2 = None in a0))) | v3 :: v4 -> (match v4 with v5 :: v6 :: v7 -> (match a0 with _ :: _ :: v8 -> v7 | [] -> a0 | v9 :: v10 -> a0) | [] -> (a1 :: (v3 :: a0)) | _ :: v11 -> (match v4 with v12 :: v13 :: v14 -> (match v14 with [ _ ] -> v11 | [] -> v4 | _ -> v4) | [] -> v11 | v16 :: _ -> v4)))
let fact7_0 (n : int) = n <> 1 || (match f7 [] 1 4 with [0; 4] -> true | _ -> false) [@@vox.check]
let fact7_1 (n : int) = n <> 1 || (match f7 [] 2 (-2) with [(-2); (-2)] -> true | _ -> false) [@@vox.check]
let fact7_2 (n : int) = n <> 1 || (match f7 [4; (-1); 6] 5 (-2) with [] -> true | _ -> false) [@@vox.check]
let f8 (a0 : shape) (a1 : int) (a2 : int list) : bool = (match a0 with Dot -> (match a2 with v3 :: _ :: v4 -> true | [] -> true | _ :: v5 -> false) | Bar v1 -> false | Box (_, v2) -> (match a2 with [ v6 ] -> v2 | v7 :: v8 :: _ -> v2 | [] -> v2 | _ -> v2))
let fact8_0 (n : int) = n <> 1 || (match f8 (Box (2, false)) (-3) [0; 6] with false -> true | _ -> false) [@@vox.check]
let fact8_1 (n : int) = n <> 1 || (match f8 (Bar 2) 3 [(-1); 3] with false -> true | _ -> false) [@@vox.check]
let fact8_2 (n : int) = n <> 1 || (match f8 (Bar 0) 4 [1] with false -> true | _ -> false) [@@vox.check]
let rec f9 (a0 : int list) (a1 : shape) : shape = match a0 with [] -> (let v1 = (match a1 with Dot -> 8 | Bar _ -> 9 | _ -> 7) in (if false then a1 else a1)) | x :: r -> (if (match a1 with Dot -> true | Bar v4 -> false | Box (_, _) -> true) then (if (x = x) then (Bar x) else (match a0 with _ :: _ :: _ -> a1 | [] -> a1 | v5 :: _ -> a1)) else (f9 r (match r with [ v6 ] -> a1 | _ :: v7 :: v8 -> a1 | [] -> a1 | _ -> a1)))
let fact9_0 (n : int) = n <> 1 || (match f9 [1] (Box ((-2), false)) with Bar 1 -> true | _ -> false) [@@vox.check]
let fact9_1 (n : int) = n <> 1 || (match f9 [] Dot with Dot -> true | _ -> false) [@@vox.check]
let fact9_2 (n : int) = n <> 1 || (match f9 [] (Bar 1) with Bar 1 -> true | _ -> false) [@@vox.check]
let f10 (a0 : (int * bool)) (a1 : int option) : int = (match a0 with _, v1 -> (match a1 with None -> (if v1 then 6 else 2) | Some _ -> (match a1 with None -> 6 | Some v2 -> v2)))
let fact10_0 (n : int) = n <> 1 || (match f10 (8, false) (Some 5) with 5 -> true | _ -> false) [@@vox.check]
let fact10_1 (n : int) = n <> 1 || (match f10 ((-2), false) (Some 7) with 7 -> true | _ -> false) [@@vox.check]
let fact10_2 (n : int) = n <> 1 || (match f10 (8, true) None with 6 -> true | _ -> false) [@@vox.check]
let f11 (a0 : bool) (a1 : shape) : bool = (if (1 = 2) then ((match a1 with Dot -> (not a0) | Bar _ -> (match a1 with Dot -> a0 | Bar v3 -> a0 | Box (v4, _) -> a0) | Box (v1, v2) -> v2) || a0) else ((not (3 < 7)) || (let v5 = a0 in v5)))
let fact11_0 (n : int) = n <> 1 || (match f11 true (Bar 0) with true -> true | _ -> false) [@@vox.check]
let fact11_1 (n : int) = n <> 1 || (match f11 true Dot with true -> true | _ -> false) [@@vox.check]
let fact11_2 (n : int) = n <> 1 || (match f11 true Dot with true -> true | _ -> false) [@@vox.check]
let f12 (a0 : int option) (a1 : (int * bool)) : int list = (if (2 = 0) then (if (if (let v1 = a0 in true) then (5 < 7) else (5 < 0)) then (let v2 = 6 in (match a1 with v3, _ -> [])) else (match a0 with None -> (if true then [] else []) | Some _ -> [])) else (if (let v4 = (Some 3) in (let v5 = [] in false)) then (1 :: []) else (if (let v6 = a1 in true) then (if true then [] else []) else (2 :: []))))
let fact12_0 (n : int) = n <> 1 || (match f12 (Some (-2)) (8, false) with [] -> true | _ -> false) [@@vox.check]
let fact12_1 (n : int) = n <> 1 || (match f12 None ((-2), true) with [] -> true | _ -> false) [@@vox.check]
let fact12_2 (n : int) = n <> 1 || (match f12 (Some 1) (9, false) with [] -> true | _ -> false) [@@vox.check]
let rec f13 (a0 : int list) (a1 : int) : bool = match a0 with [] -> ((a1 >= a1) && false) | _ :: r -> (if (match r with [] -> false | v1 :: v2 -> false) then (not false) else (f13 r a1))
let fact13_0 (n : int) = n <> 1 || (match f13 [] 3 with false -> true | _ -> false) [@@vox.check]
let fact13_1 (n : int) = n <> 1 || (match f13 [(-2); 6; 9] 3 with false -> true | _ -> false) [@@vox.check]
let fact13_2 (n : int) = n <> 1 || (match f13 [(-2); 3] 4 with false -> true | _ -> false) [@@vox.check]
