(** Read the typed program that the reader writes as JSON. *)

(** The machine that the code was compiled for. *)
type target = { int_bits : int; array_limit : Z.t }

type signature = { declarations : Program.declaration list; signature_target : target option }

type report = {
  declarations : Program.declaration list;
  signature : signature option;
  selected : bool;  (** Only part of the source file is included. *)
  target : target option;
  libraries : report list;
  compiled : Yojson.Safe.t;  (** Everything else that the reader found, for {!Scheduler}. *)
}

(** An integer of any size. *)
val whole : Yojson.Safe.t -> Z.t

val span : Yojson.Safe.t -> Issue.span

val report : Yojson.Safe.t -> report
