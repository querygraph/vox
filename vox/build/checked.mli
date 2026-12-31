(** Compile a module, translate it, and have both kernels check what it promises. *)

type refused = {
  project : Project.t;
  sources : Project.sources;
  report : Yojson.Safe.t;
  proof : Vox_translate.Translate.proof;
  output : string;
}

exception Failed of refused
(** AnTT didn't accept the modules. *)

type t = {
  project : Project.t;
  sources : Project.sources;
  report : Yojson.Safe.t;  (** The typed program, with those of the libraries. *)
  objects : (string * string) list;
  proof : Vox_translate.Translate.proof;
  statements : (string * string) list;
  dependencies : (string * int) list;
  binaries : string list;
  library : string;  (** The digest of AnTT's standard library. *)
  log : string;
  moved : string list;  (** The properties on plain data that the prover for arithmetic proved. *)
  alone : bool;  (** A library that others use has the proof that it has alone, see {!Vox_translate.Translate.unlinked}. *)
}

val temporary : (string -> 'a) -> 'a
(** Run this with a private folder, and remove the folder afterwards. *)

type kernels = files:(string * string) list -> claims:string list -> string * string
(** The output and the digest of the library. *)

val compile : ?runtime:(unit -> Yojson.Safe.t * (string * string) list) -> ?helped:bool ->
  Compiler.t -> Project.t -> Project.sources -> Yojson.Safe.t * (string * string) list
val input : Compiler.t -> Project.t -> Vox_translate.Translate.project
(** Compile a module, and give what there is to translate. *)

val translate :
  ?alone:bool -> ?moved:string list -> cases:int -> Project.t -> Project.sources -> Yojson.Safe.t -> Vox_translate.Translate.proof
(** With [alone], translate a library that others use as if nobody did. *)

val audit :
  ?alone:bool -> ?moved:string list -> Project.t -> sources:Project.sources -> report:Yojson.Safe.t -> objects:(string * string) list ->
  Vox_translate.Translate.proof -> string * string -> t
(** Judge an output of the kernels, new or saved. *)

val run :
  ?runtime:(unit -> Yojson.Safe.t * (string * string) list) -> ?progress:(string -> unit) ->
  cases:int -> kernels:kernels -> Compiler.t -> Project.t -> t
