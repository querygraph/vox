type role = Visitor | Member | Operator

type 'a badge = {
  owner : 'a;
  role : role;
  current : bool;
  frozen : bool;
}

val issue : 'a -> role -> bool -> bool -> 'a badge
val correct : 'a -> role -> bool -> bool -> bool [@@vox.check]
val admitted : 'a badge -> bool
val suspend : 'a badge -> 'a badge [@@vox.law]
val blocked : 'a badge -> bool [@@vox.check]
val unchanged : 'a badge -> bool [@@vox.check]
val owner : 'a badge -> 'a
val transfer : 'a badge -> 'b -> 'b badge [@@vox.law]
val suspend_all : 'a badge list -> 'a badge list [@@vox.law]
val owners : 'a badge list -> 'a list
val closed : 'a badge list -> bool [@@vox.check]
