(** Compile modules natively in a private directory, and read each one's typed program. *)

type t

val start : ?runtime:(unit -> Yojson.Safe.t * (string * string) list) -> Compiler.t -> string -> t
(** Work in this empty directory. [runtime] gives Aurox when a module turns out to need it, so that
    several builds can share it. *)

val module_ : t -> ?only:string -> ?helped:bool -> name:string -> source:string -> signature:string option -> unit -> Yojson.Safe.t
(** Compile the next module, which can use those before it. The report has the program and the
    identity of everything that it was compiled with. With [only], it has that function and what it
    needs, and if [helped] also the properties in front of it about the same functions. A problem in
    the source raises {!Vox_translate.Issue.Found}. *)

val finish : t -> (string * string) list
(** Every compiled file with its bytes, after a check that neither they nor the compiler changed. *)
