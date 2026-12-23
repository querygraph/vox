(** Translate one module to AnTT and prove what it promises. *)

type proof = {
  files : (string * string) list;
  targets : (string * string) list;  (** Each claim and the function that it is about. *)
}

type project = {
  file : string;
  report : Decode.report;  (** With the reports of all the libraries below it, each after those that it uses. *)
  uses : (string * string list) list;  (** The files that each of these files names as its libraries. *)
  offered : bool;  (** Other modules use this one. *)
  laws : string option;  (** The author's own AnTT. *)
}

(** [cases] limits how many paths the proofs may follow. The result is [None] for what isn't in
    OxCaml yet: libraries of
    plain data. *)
val translate : cases:int -> project -> proof option
