open Account

(* Nobody gains money or ends up in debt, and a frozen account stays as it is. *)
let fair _price before after =
  after.frozen = before.frozen && after.balance <= before.balance
  && (before.balance < 0 || 0 <= after.balance)
  && (not before.frozen || after = before)

let charge price account =
  if can_pay price account then pay price account else account
[@@vox.ensures fair]
