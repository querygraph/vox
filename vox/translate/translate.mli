(** Translate one module to AnTT and prove what it promises. *)

type proof = Proof.t = {
  files : (string * string) list;
  targets : (string * string) list;  (** Each claim and the function that it is about. *)
  audit : (string * string) list -> unit;
    (** Compare the claims with what the kernels print for each, and fail if one says something
        else than Vox claims. *)
  contents : Proof.contents;
  instead : Issue.t option;  (** The problem to show if the kernels refuse this proof, if there is a better one. *)
}

type project = {
  file : string;
  report : Decode.report;  (** With the reports of all the libraries below it, each after those that it uses. *)
  uses : (string * string list) list;  (** The files that each of these files names as its libraries. *)
  offered : bool;  (** Other modules use this one. *)
  laws : (string * string) list;  (** The AnTT that the authors wrote for these modules, by file. *)
}

(** [cases] limits how many paths the proofs may follow. The [moved] properties are about plain data,
    but the prover for arithmetic gets them. It can look further into an argument. *)
val translate : ?moved:string list -> cases:int -> project -> proof

val unlinked : project -> bool
(** A library that others use, and whose proof none of them links to. If [translate] has no proof for it, the
    same project with [offered] as [false] may have one. *)

val drafts : cases:int -> project -> (string * Draft.t) list
(** What the author can prove by hand about each exported function of the module. *)

val outline : cases:int -> project -> string
(** The generated code with every proof left to the author. *)

val split : cases:int -> project -> string -> string
(** The start of a proof by cases about a function on plain data. *)

val declarations : file:string -> Decode.report -> Program.declaration list
(** The functions and types of one module, with each contract resolved. *)
