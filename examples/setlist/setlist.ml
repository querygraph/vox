(* Which songs fit in the show? Take each one that still has room. *)

type song = { title : string; seconds : int }

let rec fits room songs =
  match songs with
  | [] -> room >= 0
  | song :: rest -> 0 <= song.seconds && song.seconds <= room && fits (room - song.seconds) rest

let in_time room (_ : song list) chosen = room < 0 || fits room chosen

let rec choose room songs =
  match songs with
  | [] -> []
  | song :: rest ->
    if 0 <= song.seconds && song.seconds <= room then song :: choose (room - song.seconds) rest
    else choose room rest
[@@vox.ensures in_time]

let show songs = choose 3600 songs

let ends_in_time songs = fits 3600 (show songs) [@@vox.check]
