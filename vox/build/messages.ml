(* Turn what the compiler and the reader print into problems at a place in the source. *)
open Vox_translate

let start : Issue.span = { first = { line = 1; column = 0 }; last = { line = 1; column = 0 } }
let raise_ file span code category message = raise (Issue.Found { file; span; code; category; message })

(* An error of the compiler. *)
let typing file text =
  let text = String.trim text in
  let place = Str.regexp {|File "\([^"]+\)", lines? \([0-9]+\)\(-\([0-9]+\)\)?, characters \([0-9]+\)-\([0-9]+\):|} in
  match Str.search_forward place text 0 with
  | exception Not_found ->
    let long = 1000 and length = String.length text in
    raise_ file start "V501" "tool" (if length > long then String.sub text (length - long) long else text)
  | _ ->
    let group n = Str.matched_group n text in
    let number n = int_of_string (group n) in
    let name = group 1 and line = number 2 in
    let last = match number 4 with n -> n | exception Not_found -> line in
    let span : Issue.span = { first = { line; column = number 5 }; last = { line = last; column = number 6 } } in
    let reason =
      match Str.search_forward (Str.regexp_string "Error:") text 0 with
      | at -> Str.string_after text at
      | exception Not_found -> text in
    raise_ name span "V202" "typing" reason

(* A construct that the reader doesn't know: [file:line:column: message], with columns from 1. *)
let unsupported file text =
  let text = String.trim text in
  let place = Str.regexp {|\([^:]+\):\([0-9]+\):\([0-9]+\): |} in
  if Str.string_match place text 0 then begin
    let line = int_of_string (Str.matched_group 2 text) and column = int_of_string (Str.matched_group 3 text) - 1 in
    let message = Str.string_after text (Str.match_end ()) in
    raise_ file { first = { line; column }; last = { line; column = column + 1 } } "V201" "unsupported" message
  end
  else raise_ file start "V201" "unsupported" text
