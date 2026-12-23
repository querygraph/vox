type status = Exited of int | Killed of int
type result = { status : status; out : string; err : string }

exception Timeout
exception Unavailable of string

let unavailable format = Printf.ksprintf (fun message -> raise (Unavailable message)) format

let find name =
  let runs path = match Unix.access path [ X_OK ] with () -> not (Sys.is_directory path) | exception Unix.Unix_error _ -> false in
  if String.contains name '/' then if runs name then Some name else None
  else
    let folders = String.split_on_char ':' (Option.value (Sys.getenv_opt "PATH") ~default:"") in
    List.find_opt runs (List.map (fun folder -> Filename.concat (if folder = "" then "." else folder) name) folders)

let environment () =
  let entry line =
    match String.index_opt line '=' with
    | Some i -> String.sub line 0 i, String.sub line (i + 1) (String.length line - i - 1)
    | None -> line, "" in
  List.map entry (Array.to_list (Unix.environment ()))

(* A program that stops reading gives an error where we write, instead of stopping Vox. *)
let () = Sys.Safe.set_signal Sys.sigpipe Signal_ignore

let rec retry f = try f () with Unix.Unix_error (EINTR, _, _) -> retry f

(* Write the input and read both outputs as each is ready, so that neither side waits for the
   other. Closing a pipe early is the program's right. *)
let exchange ~deadline ~input feed outputs =
  let buffer = Bytes.create 65536 in
  let rec go written feed outputs =
    if feed <> None || outputs <> [] then begin
      let wait = match deadline with None -> -1. | Some at -> Float.max 0. (at -. Unix.gettimeofday ()) in
      let readable, writable, _ = retry (fun () -> Unix.select (List.map fst outputs) (Option.to_list feed) [] wait) in
      if readable = [] && writable = [] then raise Timeout;
      let written, feed =
        match feed with
        | Some pipe when writable <> [] ->
          let left = String.length input - written in
          let sent = match Unix.write_substring pipe input written (min left 65536) with
            | n -> n
            | exception Unix.Unix_error ((EPIPE | EINTR | EAGAIN) as reason, _, _) -> if reason = EPIPE then left else 0 in
          if sent = left then begin Unix.close pipe; written, None end else written + sent, feed
        | _ -> written, feed in
      let still (pipe, text) =
        if not (List.mem pipe readable) then true
        else match retry (fun () -> Unix.read pipe buffer 0 (Bytes.length buffer)) with
          | 0 -> Unix.close pipe; false
          | n -> Buffer.add_subbytes text buffer 0 n; true in
      go written feed (List.filter still outputs)
    end in
  go 0 feed outputs

let run ?directory ?environment ?input ?(together = false) ?seconds command =
  let name = List.hd command in
  let program = match find name with Some path -> path | None -> unavailable "missing program %s" name in
  let cwd = match directory with Some path -> Spawn.Working_dir.Path path | None -> Inherit in
  let env = Option.map (fun all -> Spawn.Env.of_list (List.map (fun (k, v) -> k ^ "=" ^ v) all)) environment in
  let deadline = Option.map (fun s -> Unix.gettimeofday () +. s) seconds in
  let from, feed = Spawn.safe_pipe () in
  let out, to_out = Spawn.safe_pipe () in
  let err, to_err = Spawn.safe_pipe () in
  let theirs = [ from; to_out; to_err ] in
  let pid =
    match Spawn.spawn ?env ~cwd ~prog:program ~argv:command ~stdin:from ~stdout:to_out ~stderr:(if together then to_out else to_err) () with
    | pid -> pid
    | exception error -> List.iter Unix.close (feed :: out :: err :: theirs); raise error in
  List.iter Unix.close theirs;
  let finish () = snd (retry (fun () -> Unix.waitpid [] pid)) in
  let texts = Buffer.create 4096, Buffer.create 256 in
  Unix.set_nonblock feed;
  (try Tasks.waiting (fun () -> exchange ~deadline ~input:(Option.value input ~default:"") (Some feed) [ out, fst texts; err, snd texts ])
   with error ->
     (try Unix.kill pid Sys.sigkill with Unix.Unix_error _ -> ());
     ignore (finish ());
     raise error);
  let status = match finish () with WEXITED n -> Exited n | WSIGNALED n | WSTOPPED n -> Killed n in
  { status; out = Buffer.contents (fst texts); err = Buffer.contents (snd texts) }
