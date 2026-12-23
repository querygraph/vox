(** Translate one module to AnTT, with the proofs that it needs. *)

type proof = {
  files : (string * string) list;
  targets : (string * string) list;  (** Each claim and the function that it is about. *)
}

(** [None] if part of the module isn't translated in OxCaml yet: parallel calls and libraries.
    [offered] says that other modules use this one. [laws] is the author's own AnTT.
    [cases] is how many cases the proofs may use. *)
val translate :
  ?offered:bool -> file:string -> laws:string option -> cases:int -> Decode.report -> proof option
