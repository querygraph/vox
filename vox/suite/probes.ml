(* Run the compiled programs. This finds what a proof about their source cannot: a wrong compiler,
   library or assumption about the threads. *)
module J = Yojson.Safe.Util

let aurox = [ "parallel"; "histogram"; "ordered"; "first"; "snapshot"; "batch" ]
let probe = "vox/probe/probe.exe"
let reader = "vox/probe/reader_test.exe"
let recall = "examples/typesec/test_recall.exe"
let test name = "aurox/" ^ name ^ "_test.exe"
let targets = [ "lib/leanox_core.cmxa"; probe; reader; recall; "aurox/frequencies.exe" ] @ List.map test aurox

let expected ~domains = function
  | "parallel" -> "168 parallel array batches passed"
  | "histogram" -> "715 histogram comparisons passed"
  | "ordered" -> "18432 ordered prefixes passed"
  | "first" -> "9288 prefix and visit counts matched, including repeated results."
  | "batch" -> "100 batches matched whole-list filtering in request order."
  | "snapshot" ->
    let writers = min 8 domains in
    Printf.sprintf "%d snapshot writers, %d committed updates. Retained views stayed stable." writers (1024 * writers)
  | _ ->
    "512 policy cases, 2048 controls, 18432 ordered prefixes, 3092 ranked reads, 1376 grouped requests. Limit one returns B with or without A."

let same name found expected = if found <> expected then failwith (Printf.sprintf "%s printed %s\nExpected %s" name found expected)

let run compiler ~jobs root =
  let output ?arguments name = Tree.output ?arguments compiler ~jobs root name in
  let json ?arguments () = Yojson.Safe.from_string (output ?arguments probe) in
  same "the probe" (Yojson.Safe.to_string (json ())) {|{"chunks":1,"range":[0,2],"changed":-1}|};
  let slots jobs =
    let found = json ~arguments:[ "--slots"; string_of_int jobs ] () in
    if J.member "jobs" found <> `Int jobs || J.member "cases" found <> `Int 24 then failwith "unexpected cases of Parallel.init";
    J.to_int (J.member "capacity" found) in
  let domains = slots 1 in
  if slots 8 <> domains || domains < 1 || domains > jobs then failwith "unexpected number of domains";
  (* Each round has six batches, and their workers are none, one, all, all, one and all. *)
  let workers = min 7 (domains - 1) in
  let mailbox = json ~arguments:[ "--mailbox" ] () in
  let number name = J.to_int (J.member name mailbox) in
  if (number "workers", number "calls", number "batches") <> (workers, 16 * ((2 * min workers 1) + (3 * workers)), 96) then
    failwith "unexpected batches of the dispatcher";
  ignore (output reader);
  List.iter (fun name -> same name (output (test name)) (expected ~domains name)) aurox;
  same "recall" (output recall) (expected ~domains "recall");
  domains
