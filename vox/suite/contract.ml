(* What the whole suite proves. The names select statements to audit. The statements themselves are
   in proofs/, and the ones that a person reviewed are in contracts.lock.json. *)

let scope = "Parallel, string reader, Aurox library and TypeSec recall"

(* Each of these files of proofs/ builds on the ones before it. *)
let fragments =
  [
    "Claims"; "Schedule"; "Slots"; "Init"; "Mailbox"; "Pool"; "Blocks"; "Emission"; "Source"; "Banks";
    "Reader"; "Ranges"; "Partition"; "Adapters"; "Bins"; "Traversal"; "Reduction"; "Histogram"; "Reuse";
    "Prefix"; "Selection"; "Packing"; "Collection"; "Outcomes"; "Compact"; "Writes"; "ListScan"; "RangeOrder";
    "First"; "Snapshot"; "Batch"; "Policy"; "Recall"; "RecallPrefix"; "RecallRanges"; "Operands"; "Patterns";
    "SourceRecall"; "Ranked"; "Queries";
  ]

let claims =
  [
    "count_ok"; "range_ok"; "slots_ok"; "duplicate"; "missing"; "leaked"; "indexed"; "disjoint";
    "cursor_safe"; "fresh"; "joined"; "init_ok"; "counted"; "can_report"; "drained"; "main_first";
    "worker_error"; "propagated"; "pool_code"; "all_returned"; "reusable"; "quiescent"; "restart";
    "pooled_init"; "seek_safe"; "slice_safe"; "incr_safe"; "line_bound"; "source_lines"; "block_results";
    "block_order"; "emission_order"; "first_error"; "banks"; "separate"; "reuse_safe"; "stop_safe";
    "flush_failure"; "reader_code"; "reader_batch"; "reader_ok"; "partition"; "scheduler_code"; "ranges_safe";
    "inline_ranges"; "fresh_ranges"; "pooled_ranges"; "write_bin"; "other_bin"; "frequency_bound";
    "private_bins"; "group_bounds"; "scan_steps"; "walk_result"; "checked_reduce"; "private_access";
    "histogram_code"; "histogram_ok"; "reuse_code"; "count_on_pool"; "selection_code"; "collect_ok";
    "collect_safe"; "hidden_prefix"; "prefix_ok"; "search_hidden"; "local_prefix"; "packed_prefix";
    "collect_parts"; "packed_safe"; "gather_ranges"; "first_kept"; "eager_scan"; "run_part"; "direct_part";
    "bounded_ranges"; "range_writes"; "list_scan"; "list_writes"; "inline_sink"; "range_order";
    "inline_order"; "fresh_order"; "pooled_order"; "selection_result"; "first_miss"; "first_hit";
    "first_keep"; "first_bound"; "first_full"; "first_empty"; "direct_collect"; "direct_prefix";
    "direct_visits"; "visit_bound"; "visit_enough"; "visit_minimal"; "visit_short"; "snapshot_expected";
    "snapshot_created"; "snapshot_fresh"; "snapshot_commit"; "snapshot_current"; "snapshot_foreign";
    "snapshot_stale"; "snapshot_step"; "snapshot_history"; "snapshot_read"; "snapshot_no_aba";
    "snapshot_select"; "batch_index"; "batch_limit"; "batch_bounds"; "batch_answer"; "batch_order";
    "batch_inline"; "batch_fresh"; "batch_pooled"; "clearance_ok"; "labels_ok"; "verdict_ok"; "disclosure_ok";
    "above_clearance"; "recall_code"; "decision_ok"; "decision_iff"; "indexed_policy"; "insertion_ok";
    "recall_ok"; "recall_hidden"; "inline_recall"; "fresh_recall"; "pooled_recall"; "range_recall";
    "range_hidden"; "projected_reason"; "projected_action"; "matched_gate"; "matched_reply";
    "source_decision"; "source_total"; "source_order"; "source_recall"; "source_hidden"; "ranked_miss";
    "ranked_denied"; "ranked_granted"; "ranked_action"; "no_payload"; "ranked_decision"; "ranked_prefix";
    "ranked_visits"; "ranked_hidden"; "ranked_eager"; "queries_clock"; "queries_ceiling"; "queries_bounds";
    "queries_decision"; "queries_each"; "queries_order"; "queries_inline"; "queries_fresh"; "queries_pooled";
  ]

(* What the proofs take for granted about OxCaml and about the callers. *)
let assumptions =
  [
    "nonnegative arithmetic within the captured target limits";
    "deterministic callback outcomes";
    "no observable effects or backtraces";
    "Array.make allocates fresh storage and Iarray.of_array preserves values in index order";
    "Mutex.protect publishes one initialized array and serializes worker reports";
    "disjoint writes are visible after completion and exception handlers receive the value raised";
    "successful allocation and fork";
    "linearizable atomic increment";
    "visibility at domain join";
    "terminating workers";
    "projection to per-slot traces";
    "mutex release/acquire visibility and atomic condition waits";
    "one coordinator, synchronous batches, no asynchronous cancellation";
    "the typed protocol recognizer maps to the specified mailbox transitions";
    "string search and copy produce the indicated disjoint slices ending at LF or EOF";
    "Record.next decodes one line, returns invalid syntax as data, and retains no mutable storage";
    "buffers and per-index scratch are fresh, releasing a batch clears its records";
    "stateful consumer with deterministic transitions, no reentry, positive jobs";
    "string and scratch sizes fit the target, no allocation failure";
    "fresh allocations, private scratch, ownership transferred at return, one coordinator";
    "immutable string, 256 bins fit, length at most Sys.max_array_length, positive jobs and grain";
    "Char.code represents exactly one byte, standard array, string and iarray operations";
    "typed cursor operations follow Walk, reduction visits 0 through 255, module aliases preserve bindings";
    "positive jobs and grain, nonnegative limit, input length at most the array limit";
    "immutable rows, terminating deterministic callback outcomes, no externally visible effects";
    "standard array and option operations, List.rev reverses its argument";
    "the typed traversal projects to the scan, first error, guarded writes and collection cursors";
    "finite stable input and nonnegative representable limit, sufficient allocation";
    "the decision is total, deterministic and effect-free, List.rev reverses its argument";
    "typed evaluation follows firstWalk, logical visits count calls to the decision";
    "immutable reachable values and fresh identity for each new atomic cell";
    "linearizable Atomic.get and Atomic.compare_and_set with physical identity and publication visibility";
    "one ghost ordinal per successful installation, foreign views have distinct identities";
    "the abstract interface protects inner cells, no unsafe casts or reconstruction of views";
    "immutable request array, each decision satisfies the First.select contract";
    "request count fits an array, Iarray.length and Iarray.get have standard indexed semantics";
    "Parallel.init has positive jobs and grain and any pool has one live coordinator";
    "a single frozen ranking, authoritative clearance and truthful row facts supplied by the caller";
    "the translator preserves binding identity, call order, branch bodies and constructor names";
    "immutable projections and exhaustive unguarded matches have standard OxCaml semantics";
    "the eager recall theorem observes the ID sequence, excluding timing, logs and the quality of the index";
    "pure total projection and payload function on one immutable revision";
    "query matching and record facts agree with this request, authority and time";
    "only reveal projects a payload and it returns the approved value for that occurrence";
    "Iarray.mapi supplies each request with its original index";
    "each Timed row has one fact per request, Shared rows agree for all readers";
    "authorized clearances and facts match the request and its retention clock";
  ]
