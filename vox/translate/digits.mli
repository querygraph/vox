(** Proofs about constants, by binary addition with one checked carry in each column. *)

(** A natural number in binary, spelled with these names. *)
val spell : zero:string -> suc:string -> twice:string -> Z.t -> string

val numeral : Z.t -> string

(** A machine limit: its base name in a term, and its field in the captured target. *)
val limits : (string * string) list

(** A number, by the name that the generated Digits library gives it. *)
val literal : Z.t -> Term.t

(** [literal], as a single name in a sum. *)
val name : Z.t -> string

(** A proof that a character's code is in range, by its name there. The second is its text. *)
val byte : int -> string
val byte_proof : int -> Text.tree

(** Prove that a sum of signed names is more than zero. [assume] gives a premise that a
    limit has the value captured for this machine. *)
val positive : anchors:(string * Z.t) list -> assume:(string -> string) -> (string * int) list -> Text.tree

(** Is this the name of a constant, and not a limit or a variable? *)
val is_literal : string -> bool

(** The sum of two signed constants, with a proof that they add up to the [name] of its size,
    or to the negative of that. *)
val sum : anchors:(string * Z.t) list -> string * int -> string * int -> Z.t * Text.tree
