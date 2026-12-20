(* Views are generative identities. The public signature must never
   expose the second atomic cell for mutation, even for equal payloads. *)
open Typedtree
open Frontend
open Protocol

let representation name expected item =
  match item.str_desc with
  | Tstr_type (_, [{typ_name={txt;_};typ_id;typ_params=[t,_];typ_kind=Ttype_abstract;
                    typ_manifest=Some ty;typ_cstrs=[];_}]) when txt = name ->
      let inner ty path = match ty.ctyp_desc with
        | Ttyp_constr (actual,_,[arg]) when Path.same actual path -> arg
        | _ -> fail ty.ctyp_loc "expected %s in %s" (Path.name path) name in
      let atom = inner ty (path ["Atomic";"t"]) in
      let argument = match expected with None -> atom | Some view -> inner atom view in
      begin match t.ctyp_desc,argument.ctyp_desc with
      | Ttyp_var (Some a,None),Ttyp_var (Some b,None) when a = b -> Path.Pident typ_id
      | _ -> fail argument.ctyp_loc "unexpected type parameter of %s" name
      end
  | _ -> fail item.str_loc "expected a type alias for %s" name

let create = fn [bind "value"] @@
  event "newStore" (call "Atomic.make" [call "Atomic.make" [var "value"]])
let get role = fn [bind role] @@ event "load" (call "Atomic.get" [var role])
let publish =
  let expected = choice ["callerView",var "seen";"reloadHead",call "Atomic.get" [var "store"]] in
  let update = choice ["newView",call "Atomic.make" [var "value"];"reuseView",var "seen"] in
  labelled_fn [plain (bind "store");named "seen" (bind "seen");plain (bind "value")] @@
  event "compareAndSet" (call "Atomic.compare_and_set" [var "store";expected;update])

let inspect s =
  let read name rule =
    let _,uid,expr = exported s name in name,check uid rule expr in
  match s.str_items with
  | [view;store;_;_;_;_] ->
      let id = representation "view" None view in
      let _ = representation "t" (Some id) store in
      `Assoc [read "create" create;read "acquire" (get "store");read "read" (get "view");
              read "publish" publish]
  | _ -> failwith "unexpected Aurox.Snapshot structure"
