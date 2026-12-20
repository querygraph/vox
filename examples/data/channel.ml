type 'a sample = Missing | Reading of 'a | Conflict of 'a * 'a

let usable = function Reading _ -> true | Missing -> false | Conflict _ -> false

let value = function Reading x -> Some x | Missing -> None | Conflict _ -> None

let present = function None -> false | Some _ -> true

let agrees sample = usable sample = present (value sample)
[@@vox.check]

let prefer x y = match x with None -> y | Some _ -> x

let available x y = present (prefer x y) = (present x || present y)
[@@vox.check]
