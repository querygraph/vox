(* The string source is closed. The channel source has separate I/O
   assumptions, and does not enter the verified reader contract. *)
open Typedtree
open Frontend
open Protocol

let check_field name label loc =
  let ty = Data_types.lbl_res_type_path label in
  if label.lbl_name <> name || not (Path.same ty (core_path "Record.block")) then
    fail loc "expected Record.block.%s, found %s.%s" name (Path.name ty) label.lbl_name

let block data length ctx e =
  match e.exp_desc with
  | Texp_open ({open_expr={mod_desc=Tmod_ident (m,_);_};_},
               {exp_desc=Texp_record {fields;extended_expression=None;_};_})
    when Path.same m (core_path "Record") && Array.length fields = 2 ->
      let field index name rule =
        let label,_,form = fields.(index) in
        check_field name label e.exp_loc;
        match form with
        | Overridden (_,value) -> rule ctx value
        | _ -> fail e.exp_loc "expected fresh record field" in
      field 0 "data" data;
      field 1 "length" length
  | _ -> fail e.exp_loc "expected fresh Record.block"

let length source ctx e = match e.exp_desc with
  | Texp_field {record;label;_} ->
      check_field "length" label e.exp_loc;
      var source ctx record
  | _ -> fail e.exp_loc "expected block length"

let lazy_value rule ctx e = match e.exp_desc with
  | Texp_lazy value -> rule ctx value
  | _ -> fail e.exp_loc "expected fresh lazy allocation"

let empty _ e = match e.exp_desc with
  | Texp_array (Types.Immutable,_,[],_) -> ()
  | _ -> fail e.exp_loc "expected empty immutable array"

let newline _ e = match e.exp_desc with
  | Texp_constant (Const_char '\n') -> ()
  | _ -> fail e.exp_loc "expected newline"

let plus_one name = call "+" [var name;int 1]
let array name i = call "Array.get" [var name;var i]
let force name i = call "Lazy.force" [array name i]

let append =
  let grow =
    define "data" (call "Bytes.create" [var "length"]) @@
    seq [call "Bytes.blit" [var "buf";int 0;var "data";int 0;var "n"];var "data"] in
  fn (List.map bind ["buf";"n";"s";"pos";"len"]) @@
  define "length" (call "+" [var "n";var "len"]) @@
  define "data" (event "fitBlock"
    (branch (call "<=" [var "length";call "Bytes.length" [var "buf"]]) (var "buf") (Some grow))) @@
  seq [event "copySlice" (call "Bytes.blit_string" [var "s";var "pos";var "data";var "n";var "len"]);
       block (var "data") (var "length")]

let source =
  let seek = call "-" [call "+" [var "start";var "size"];int 1] in
  let search = cases (call "String.index_from_opt" [var "s";seek;newline])
    [pat_ctor Predef.path_option "Some" [bind "i"],plus_one "i";
     pat_ctor Predef.path_option "None" [],var "len"] in
  fn [bind "s"] @@
  binds [bind "pos",call "ref" [int 0];bind "len",call "String.length" [var "s"]] @@
  fn [bind "buf"] @@
  define "start" (get "pos") @@
  define "stop" (event "seekBoundary"
    (branch (call "<=" [call "-" [var "len";var "start"];var "size"]) (var "len") (Some search))) @@
  seq [event "advanceSource" (set "pos" (var "stop"));
       event "fillSlice" (invoke "append" [var "buf";int 0;var "s";var "start";
                                        call "-" [var "stop";var "start"]])]

let decode =
  let next = labelled (core "Record.next")
    [plain (var "buf");named "scratch" (var "scratch");plain (var "start")] in
  let body =
    fn [bind "start"] @@ guard (call "<" [var "start";length "buf"]) @@
    binds [unboxed_pat [bind "record";bind "next"],event "decodeNext" next] @@
    seq [event "appendRecord" (call "Dynarray.add_last" [var "records";var "record"]);
         invoke "loop" [var "next"]] in
  fn [bind "buf";tuple_pat [bind "scratch";bind "records"]] @@
  recursive "loop" body @@
  seq [invoke "loop" [int 0];event "resetScratch" (call "Buffer.reset" [var "scratch"]);var "records"]

let read =
  let step =
    define "b" (invoke "fill" [force "buffers" "i"]) @@
    seq [call "Array.set" [var "blocks";var "i";var "b"];
         branch (call "=" [length "b";int 0]) (var "i") (Some (invoke "read" [plus_one "i"]))] in
  fn [bind "i"] @@
  branch (call "=" [var "i";call "Array.length" [var "blocks"]]) (var "i") (Some step)

let flush =
  let consume = fn [bind "record"] (seq [
      event "numberLine" (call "incr" [var "line"]);
      event "emitLine" (invoke "emit" [get "line";var "record"])]) in
  let drain = fn [bind "records"] (seq [
      call "Dynarray.iter" [consume;var "records"];
      event "clearRecords" (call "Dynarray.clear" [var "records"])]) in
  thunk @@ seq [event "drainInOrder" (call "Iarray.iter" [drain;get "pending"]);
               event "clearPending" (set "pending" empty)]

let adapter =
  let main = thunk (seq [event "flushPrior" (invoke "flush" [unit]);
                         event "helpCurrent" (invoke "work" [unit])]) in
  fn [bind "extra";bind "work"] @@
  labelled (var "dispatch") [plain (var "extra");named "main" main;plain (var "work")]

let loop =
  let iterate =
    define "block" (fn [bind "k"] (event "decodeOwned"
      (invoke "decode" [array "blocks" "k";force "active" "k"]))) @@
    define "records" (event "joinDecode"
      (init ~pool:(some (var "pool")) ~jobs:(var "jobs") ~grain:(int 1)
         ~length:(var "n") (var "block"))) @@
    seq [event "flushInline" (invoke "flush" [unit]);
         event "publishPending" (set "pending" (var "records"));
         event "swapBanks" (invoke "loop" [var "spare";var "active"])] in
  fn [bind "active";bind "spare"] @@
  define "n" (event "readPrefix" (invoke "read" [int 0])) @@
  branch (call "=" [var "n";int 0]) (event "drainLast" (invoke "flush" [unit])) (Some iterate)

let iter =
  let width = call "Array.length" [var "buffers"] in
  let buffer = fn [any] (lazy_value (call "Bytes.create" [call "*" [int 2;var "size"]])) in
  let slot = fn [any] (lazy_value (tuple [call "Buffer.create" [int 256];call "Dynarray.create" [unit]])) in
  let use =
    fn [bind "dispatch"] @@
    binds [bind "pending",call "ref" [empty];bind "line",call "ref" [int 0]] @@
    define "flush" flush @@
    define "pool" adapter @@
    recursive "loop" loop @@
    event "distinctBanks" (invoke "loop" [invoke "batch" [unit];invoke "batch" [unit]]) in
  labelled_fn [named "jobs" (bind "jobs");plain (bind "fill");plain (bind "emit")] @@
  define "buffers" (event "privateBuffers" (call "Array.init" [int 64;buffer])) @@
  define "batch" (event "privateSlots" (thunk (call "Array.init" [width;slot]))) @@
  define "blocks" (call "Array.make" [width;block (std "Bytes.empty") (int 0)]) @@
  recursive "read" (event "boundedRead" read) @@
  app (core "Parallel.with_workers") [use]

let inspect structure =
  let read name rule locals =
    let id,uid,expr = exported structure name in
    id,check ~locals uid (explain name rule) expr in
  let size,_ = read "block_size" (call "*" [int 16;int 1024]) [] in
  let append,copy = read "append" append [] in
  let _,source = read "string" source ["size",size;"append",append] in
  let decode,worker = read "decode" decode [] in
  let _,driver = read "iter" iter ["size",size;"decode",decode] in
  `Assoc ["copy",copy;"source",source;"decoder",worker;"driver",driver]
