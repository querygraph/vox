(* The policy tables of TypeSec 1.1.0, which were generated from its own proofs. Vox needs other
   names for two of the types. The rules start below the tables. *)
type level = Public | Internal | Sensitive | Secret
let labels a b = match a, b with
  | Public, Public -> (true, Public)
  | Public, Internal -> (true, Internal)
  | Public, Sensitive -> (true, Sensitive)
  | Public, Secret -> (true, Secret)
  | Internal, Public -> (false, Internal)
  | Internal, Internal -> (true, Internal)
  | Internal, Sensitive -> (true, Sensitive)
  | Internal, Secret -> (true, Secret)
  | Sensitive, Public -> (false, Sensitive)
  | Sensitive, Internal -> (false, Sensitive)
  | Sensitive, Sensitive -> (true, Sensitive)
  | Sensitive, Secret -> (true, Secret)
  | Secret, Public -> (false, Secret)
  | Secret, Internal -> (false, Secret)
  | Secret, Sensitive -> (false, Secret)
  | Secret, Secret -> (true, Secret)

type reason = Outside | Quarantined | Invalid | Expired | Denied | Visible
let verdict inside unrestricted valid expired allowed = match inside, unrestricted, valid, expired, allowed with
  | false, false, false, false, false -> Outside
  | false, false, false, false, true -> Outside
  | false, false, false, true, false -> Outside
  | false, false, false, true, true -> Outside
  | false, false, true, false, false -> Outside
  | false, false, true, false, true -> Outside
  | false, false, true, true, false -> Outside
  | false, false, true, true, true -> Outside
  | false, true, false, false, false -> Outside
  | false, true, false, false, true -> Outside
  | false, true, false, true, false -> Outside
  | false, true, false, true, true -> Outside
  | false, true, true, false, false -> Outside
  | false, true, true, false, true -> Outside
  | false, true, true, true, false -> Outside
  | false, true, true, true, true -> Outside
  | true, false, false, false, false -> Quarantined
  | true, false, false, false, true -> Quarantined
  | true, false, false, true, false -> Quarantined
  | true, false, false, true, true -> Quarantined
  | true, false, true, false, false -> Quarantined
  | true, false, true, false, true -> Quarantined
  | true, false, true, true, false -> Quarantined
  | true, false, true, true, true -> Quarantined
  | true, true, false, false, false -> Invalid
  | true, true, false, false, true -> Invalid
  | true, true, false, true, false -> Invalid
  | true, true, false, true, true -> Invalid
  | true, true, true, false, false -> Denied
  | true, true, true, false, true -> Visible
  | true, true, true, true, false -> Expired
  | true, true, true, true, true -> Expired

type answer = Suppress | Redact | Reveal
let disclosure within report = match within, report with
  | false, false -> Suppress
  | false, true -> Redact
  | true, false -> Reveal
  | true, true -> Reveal

(* {1 What the tables have to say} *)

let below a b =
  match a, b with
  | Public, _ -> true
  | Internal, (Internal | Sensitive | Secret) -> true
  | Sensitive, (Sensitive | Secret) -> true
  | Secret, Secret -> true
  | _ -> false

(* A mix of two notes is as secret as the more secret one. *)
let labels_agree a b =
  match labels a b with
  | within, level -> within = below a b && level = (if below a b then b else a)
[@@vox.check]

(* The first reason to refuse is the one that counts. *)
let first_reason inside unrestricted valid expired allowed =
  if not inside then Outside
  else if not unrestricted then Quarantined
  else if not valid then Invalid
  else if expired then Expired
  else if not allowed then Denied
  else Visible

let verdict_agrees inside unrestricted valid expired allowed =
  verdict inside unrestricted valid expired allowed = first_reason inside unrestricted valid expired allowed
[@@vox.check]

let disclosure_agrees within report =
  disclosure within report = (if within then Reveal else if report then Redact else Suppress)
[@@vox.check]

(* {1 What a search may return} *)

type 'id note = {
  id : 'id;
  level : level;
  inside : bool;
  unrestricted : bool;
  valid : bool;
  expired : bool;
  allowed : bool;
}

let decide ceiling note =
  match verdict note.inside note.unrestricted note.valid note.expired note.allowed with
  | Outside | Quarantined | Invalid | Expired | Denied -> None
  | Visible ->
    let within, _ = labels note.level ceiling in
    match disclosure within false with
    | Reveal -> Some note.id
    | Suppress | Redact -> None

(* A search finds a note exactly when nothing speaks against it, and the reader may see its level. *)
let finds_what_is_allowed ceiling note =
  let allowed = note.inside && note.unrestricted && note.valid && not note.expired && note.allowed in
  match decide ceiling note with
  | Some _ -> allowed && below note.level ceiling
  | None -> not (allowed && below note.level ceiling)
[@@vox.check]
