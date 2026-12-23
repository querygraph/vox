(* A module that both kernels accepted, with its place in the local store. *)
type t = {
  checked : Checked.t;
  key : string;  (* The digest of everything that went into it. *)
  directory : string;
  fresh : bool;  (* This run compiled it, instead of finding it in the store. *)
  replay : string option;  (* The key of the build whose kernel run it shares, if any. *)
}

let name t = Project.name t.checked.project
