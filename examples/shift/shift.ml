type 'a job = Desk of 'a * bool | Field of bool * 'a | Vacant

let present = function
  | Vacant -> false
  | _ -> true

let released = function
  | Desk (_, ok) | Field (ok, _) when ok -> true
  | _ -> false
[@@vox.requires present]

let ticket = function
  | Desk (x, _) | Field (_, x) -> Some x
  | Vacant -> None

let select = function
  | Vacant -> None
  | job when released job -> ticket job
  | _ -> None

let should_run = function
  | Desk (_, ok) | Field (ok, _) -> ok
  | Vacant -> false

let eligible job =
  match select job with
  | Some _ -> should_run job
  | None -> not (should_run job)
[@@vox.check]

let rec scan = function
  | [] -> None
  | job :: rest ->
      match select job with
      | Some _ as found -> found
      | None -> scan rest

let rec collect = function
  | [] -> []
  | job :: rest ->
      match select job with
      | Some x -> x :: collect rest
      | None -> collect rest

let first = function
  | [] -> None
  | x :: _ -> Some x

let all jobs = first (collect jobs)
