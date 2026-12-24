(* What a report can say about the program besides the claims. *)
type contents = {
  client : Program.declaration list;
  imported : Program.declaration list;  (* What the client uses of its libraries, if it was copied into this proof. *)
  provider : Program.declaration list option;  (* The library of plain data checked in the same run. *)
  machine : Resolved.definition list;  (* The functions of [client] on machine integers. *)
  scheduler : string list;  (* The claims about the scheduler. *)
  written : (string * Draft.t) list;  (* The goals that the author's proofs have to prove. *)
  hypotheses : string list;  (* The laws of [provider] that the client's proof may use. *)
  offers : string option;  (* The interface file with the rules that callers of this module assume. *)
  relies : (string * string) list;  (* The libraries whose rules this proof assumes, with their interface files. *)
  proved : string list;  (* The libraries that need a proof of their own. *)
}

(* The AnTT for one run of the kernels. *)
type t = {
  files : (string * string) list;
  targets : (string * string) list;  (* Each claim and the function that it is about. *)
  audit : Audit.statements -> unit;  (* Fail unless these say exactly what Vox claims. *)
  contents : contents;
  instead : Issue.t option;  (* What the prover for arithmetic missed, if the other one only got this program for that reason. *)
}

(* A module on its own, without machine integers. *)
let plain client =
  { client; imported = []; provider = None; machine = []; scheduler = []; written = []; hypotheses = []; offers = None; relies = []; proved = [] }

(* Run the audit of one part on its own claims, without the prefix that they have here. *)
let part prefix audit statements =
  let own (claim, statement) =
    if String.starts_with ~prefix claim then Some (Audit.without prefix claim, statement) else None in
  audit (List.filter_map own statements)
