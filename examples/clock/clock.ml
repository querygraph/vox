type seconds = int
type time = { hours : int; minutes : int; seconds : int }

let minute = 60
let hour = 60 * minute
let day = 24 * hour

let on_clock s = 0 <= s && s < day

let valid t =
  0 <= t.hours && t.hours < 24
  && 0 <= t.minutes && t.minutes < 60
  && 0 <= t.seconds && t.seconds < 60

(* The seconds since midnight. *)
let since_midnight t : seconds = (t.hours * hour) + (t.minutes * minute) + t.seconds
[@@vox.requires valid]

(* The time to show, a while after midnight. *)
let time_of (s : seconds) =
  let rest = s mod hour in
  { hours = s / hour; minutes = rest / minute; seconds = rest mod minute }
[@@vox.requires on_clock]

let shows_valid s = if on_clock s then valid (time_of s) else true
[@@vox.check]

let same_seconds s =
  if on_clock s then valid (time_of s) && since_midnight (time_of s) = s else true
[@@vox.check]

let same_time t =
  if valid t then on_clock (since_midnight t) && time_of (since_midnight t) = t else true
[@@vox.check]

(* Turn the hands forward, past midnight if necessary. *)
let later_requires ~by now = 0 <= by && by <= max_int - day && on_clock now
let later_ensures ~by:_ _ result = on_clock result
let later ~by now = (now + by) mod day
[@@vox.requires later_requires] [@@vox.ensures later_ensures]
