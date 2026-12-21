type 'a parcel = East of 'a * bool | West of bool * 'a | Empty

let address default = function
  | East (x, _) | West (_, x) -> x
  | Empty -> default

let stamp = function
  | (East (_, true) | West (true, _)) as ready -> ready
  | East (x, false) -> East (x, true)
  | West (false, x) -> West (true, x)
  | Empty -> Empty

let stamped = function
  | East (_, true) | West (true, _) | Empty -> true
  | _ -> false

let ready p = stamped (stamp p) [@@vox.check]

let pick default p =
  let open_box = Some p in
  match open_box with
  | Some (East (x, flag) | West (flag, x)) ->
      if flag then x else default
  | Some Empty | None -> default

let rec batch = function
  | [] -> []
  | p :: rest -> stamp p :: batch rest

let rec complete = function
  | [] -> true
  | p :: rest -> stamped p && complete rest

let sent ps = complete (batch ps) [@@vox.check]

let priority = function
  | Some x, _ | _, Some x -> Some x
  | None, None -> None
