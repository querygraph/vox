(** Read the typed program that the reader writes as JSON. *)

type signature = { declarations : Program.declaration list }

type report = {
  declarations : Program.declaration list;
  signature : signature option;
  selected : bool;  (** Only part of the source file is included. *)
  libraries : report list;
}

val report : Yojson.Safe.t -> report
