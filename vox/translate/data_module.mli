(** Translate a module of plain data to AnTT, with the proofs of its marked properties. *)

type proof = {
  files : (string * string) list;
  targets : (string * string) list;  (** Each claim and the function that it is about. *)
}

(** [None] if the module computes with machine integers or arrays, or uses another module.
    [laws] is the author's own AnTT. [cases] is how many cases the proofs may use. *)
val translate : file:string -> laws:string option -> cases:int -> Decode.report -> proof option
