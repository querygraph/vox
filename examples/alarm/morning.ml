let ring minutes = Alarm.hour (Alarm.snooze (Alarm.snooze (Alarm.at minutes)))

(* How much of the day is left? *)
let share minutes = 100 / (24 - ring minutes)
