(** Check modules with every library that they rely on, and collect the objects of a project. *)

type options = {
  root : string;  (** The local store. *)
  cases : int;
  jobs : int;
}

val prove : ?progress:(string -> unit) -> options -> Project.t list -> Entry.t list
(** The checks of these modules, after those of the libraries whose rules they assume. *)

val split : 'a list -> 'a * 'a list
(** The module that was asked for, and its libraries. *)

val keep : Entry.t list -> string -> string
(** Copy a module's check to a new folder, with those of its libraries inside. The last entry is the
    module. Return the full path. *)

val verify_kept : string -> Project.t -> Entry.t list
(** Audit such a folder. *)

(** {1 Projects} *)

type project = {
  report : Yojson.Safe.t;
  folder : string;  (** The objects of the project, and [link.args0] for the compiler. *)
  entries : Entry.t list;
}

val local : string -> string
(** The store inside a project's folder. *)

val project : ?root:string -> cases:int -> jobs:int -> string -> project

val verify : ?saved:string -> string -> project
(** Audit the last build of a project, or the one in [saved]. An edit since then is an issue. *)

val stale : Manifest.t -> Project.t -> Project.sources -> Vox_translate.Issue.t option
(** Which files of this module differ from the last build of the project. This only serves as a
    hint for an editor. It reads the record of that build without an audit. *)
