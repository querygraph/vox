type role = Visitor | Member | Operator

type 'a badge = {
  owner : 'a;
  role : role;
  current : bool;
  frozen : bool;
}

let issue owner role current frozen = { frozen; current; owner; role }

let correct owner role current frozen =
  let b = issue owner role current frozen in
  b.role = role && b.current = current && b.frozen = frozen

let active { frozen; current; _ } = not frozen && current

let admitted b = active b && not (b.role = Visitor)

let suspend b = { b with frozen = true }

let blocked b = not (admitted (suspend b))

let unchanged b =
  let after = suspend b in
  after.current = b.current && after.role = b.role

let owner b = b.owner

let transfer b owner = { b with owner }

let rec suspend_all = function
  | [] -> []
  | b :: rest -> suspend b :: suspend_all rest

let rec owners = function
  | [] -> []
  | b :: rest -> owner b :: owners rest

let rec denied = function
  | [] -> true
  | b :: rest -> not (admitted b) && denied rest

let closed badges = denied (suspend_all badges)
