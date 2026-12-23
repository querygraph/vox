(** What the two kernels of AnTT print when they check a module. *)

type t = {
  binaries : string list;  (** The digests of the two programs that ran. *)
  statements : (string * string) list;  (** What each claim says, with every name in full. *)
  dependencies : (string * int) list;  (** On how many other items each claim rests. *)
}

val read : ?wrong:string list -> ?core:string list -> claims:string list -> string -> t
(** Fail unless both kernels checked every claim and nothing else, without an axiom or an answer
    from native code. The same run must also have refused a module with a hole and one with an
    axiom, and any other controls of the same names. This doesn't judge what the claims say. *)
