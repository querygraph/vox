(** Check generated modules with both kernels, in a directory of their own. *)

type controls = {
  wrong : (string * string) list;
      (** A claim, and the module with a change that must make exactly this claim fail. *)
  core : (string * string) list;
      (** A claim, and a change to the module as the elaborator prints it: the definition and the two
          names to exchange there. Each kernel has to refuse this by itself. *)
}

val run : ?controls:controls -> jobs:int -> files:(string * string) list -> claims:string list -> unit -> string * string
(** The whole output, for {!Log.read}, and the digest of the library that was used. *)

exception Refused of string
(** The output, when the elaborator or a kernel doesn't accept the modules. *)

val goals : jobs:int -> (string * string) list -> string option
(** What the elaborator says is left to prove at each hole. This is only for messages. *)
