"""Reviewed contracts for each public replay target.

The names here select statements to audit, not just declarations to
elaborate. The exact statements live in the referenced proof modules.
"""
from dataclasses import dataclass
import first
import batch
import queries
import ranked
import snapshot
import operands
import tables


@dataclass(frozen=True)
class Contract:
    scope: str
    claims: tuple[str, ...]
    requires: tuple[str, ...] = ()
    fragments: tuple[str, ...] = ()
    assumptions: tuple[str, ...] = ()


SLOT_ASSUMPTIONS = (
    "Array.make allocates fresh storage and Iarray.of_array preserves values in index order",
    "Mutex.protect publishes one initialized array and serializes worker reports",
    "disjoint writes are visible after completion and exception handlers receive the value raised",
)


arithmetic = Contract(
    "Parallel.chunks and Parallel.range on valid inputs",
    ("count_ok", "range_ok"),
    assumptions=("nonnegative arithmetic within the captured target limits",))
slots = Contract(
    "sequential slot model",
    ("slots_ok", "duplicate", "missing", "leaked"),
    ("slots", "slotProbe"),
    assumptions=("deterministic callback outcomes", "no observable effects or backtraces",
                 *SLOT_ASSUMPTIONS))
mailbox = Contract(
    "abstract mailbox protocol",
    ("counted", "can_report", "drained", "main_first", "worker_error", "propagated"),
    ("mailboxProbe",),
    assumptions=("one task per selected worker", "atomic critical sections"))
init = Contract(
    "Parallel.init on fresh domains with deterministic callbacks",
    arithmetic.claims + slots.claims + ("indexed", "disjoint", "cursor_safe", "fresh", "joined", "init_ok"),
    slots.requires, ("Claims", "Schedule", "Slots", "Init"),
    arithmetic.assumptions + slots.assumptions + (
        "successful allocation and fork", "linearizable atomic increment",
        "visibility at domain join", "terminating workers", "projection to per-slot traces"))
pool = Contract(
    "Parallel.with_workers and the Parallel.with_pool adapter",
    init.claims + mailbox.claims + ("pool_code", "all_returned", "reusable", "quiescent",
                                    "restart", "pooled_init"),
    init.requires + mailbox.requires + ("pool",),
    init.fragments + ("Mailbox", "Pool"),
    init.assumptions + (
        "mutex release/acquire visibility and atomic condition waits",
        "one coordinator, synchronous batches, no asynchronous cancellation",
        "the typed protocol recognizer maps to the specified mailbox transitions"))
reader = Contract(
    "Record_stream.iter on Record_stream.string with a total record decoder",
    pool.claims + ("seek_safe", "slice_safe", "incr_safe", "line_bound", "source_lines",
                   "block_results", "block_order", "emission_order", "first_error",
                   "banks", "separate", "reuse_safe", "stop_safe", "flush_failure",
                   "reader_code", "reader_batch", "reader_ok"),
    pool.requires + ("reader", "readerProbe"),
    pool.fragments + ("Blocks", "Emission", "Source", "Banks", "Reader"),
    pool.assumptions + (
        "string search and copy produce the indicated disjoint slices ending at LF or EOF",
        "Record.next decodes one line, returns invalid syntax as data, and retains no mutable storage",
        "buffers and per-index scratch are fresh, releasing a batch clears its records",
        "stateful consumer with deterministic transitions, no reentry, positive jobs",
        "string and scratch sizes fit the target, no allocation failure"))
ranges = Contract(
    "Consecutive input ranges over the Aurox scheduler",
    pool.claims + ("partition", "scheduler_code", "ranges_safe", "inline_ranges",
                   "fresh_ranges", "pooled_ranges"),
    pool.requires + ("aurox", "parallelProbe"),
    pool.fragments + ("Ranges", "Partition", "Adapters"),
    pool.assumptions + ("fresh allocations, private scratch, ownership transferred at return, one coordinator",))
histogram = Contract(
    "Aurox.Parallel, Aurox.Scheduler.S and Aurox.Histogram.Make over immutable byte strings",
    ranges.claims + ("write_bin", "other_bin", "frequency_bound", "private_bins", "group_bounds",
                     "scan_steps", "walk_result", "checked_reduce", "private_access",
                     "histogram_code", "histogram_ok", "reuse_code", "count_on_pool"),
    ranges.requires + ("histogramProbe",),
    ranges.fragments + ("Bins", "Traversal", "Reduction", "Histogram", "Reuse"),
    ranges.assumptions + (
        "immutable string, 256 bins fit, length at most Sys.max_array_length, positive jobs and grain",
        "Char.code represents exactly one byte, standard array, string and iarray operations",
        "typed cursor operations follow Walk, reduction visits 0 through 255, module aliases preserve bindings"))
ordered = Contract(
    "Aurox.Ordered.filter_map over a frozen array of candidates",
    ranges.claims + ("selection_code", "collect_ok", "collect_safe", "hidden_prefix",
                     "prefix_ok", "search_hidden", "local_prefix", "packed_prefix", "collect_parts",
                     "packed_safe", "gather_ranges", "first_kept", "eager_scan", "run_part",
                     "direct_part", "bounded_ranges", "range_writes", "list_scan", "list_writes",
                     "inline_sink", "range_order", "inline_order", "fresh_order", "pooled_order",
                     "selection_result"),
    ranges.requires + ("orderedProbe",),
    ranges.fragments + ("Prefix", "Selection", "Packing", "Collection", "Outcomes", "Compact", "Writes",
                        "ListScan", "RangeOrder"),
    ranges.assumptions + (
        "positive jobs and grain, nonnegative limit, input length at most the array limit",
        "immutable rows, terminating deterministic callback outcomes, no externally visible effects",
        "standard array and option operations, List.rev reverses its argument",
        "the typed traversal projects to the scan, first error, guarded writes and collection cursors"))
selection = Contract(
    "Aurox.First.select on an immutable list",
    ("collect_ok", "first_miss", "first_hit", "first_keep", "first_bound", "first_full",
     "first_empty", "direct_collect", "direct_prefix", "direct_visits", "visit_bound",
     "visit_enough", "visit_minimal", "visit_short"),
    ("aurox", "firstProbe"), ("Prefix", "First"),
    ("finite stable input and nonnegative representable limit, sufficient allocation",
     "the decision is total, deterministic and effect-free, List.rev reverses its argument",
     "typed evaluation follows firstWalk, logical visits count calls to the decision"))
publication = Contract(
    "Aurox.Snapshot acquisition and conditional publication",
    selection.claims + ("snapshot_expected", "snapshot_created", "snapshot_fresh", "snapshot_commit",
                        "snapshot_current", "snapshot_foreign", "snapshot_stale", "snapshot_step",
                        "snapshot_history", "snapshot_read", "snapshot_no_aba", "snapshot_select"),
    selection.requires + ("snapshotProbe",), selection.fragments + ("Snapshot",),
    selection.assumptions + (
        "immutable reachable values and fresh identity for each new atomic cell",
        "linearizable Atomic.get and Atomic.compare_and_set with physical identity and publication visibility",
        "one ghost ordinal per successful installation, foreign views have distinct identities",
        "the abstract interface protects inner cells, no unsafe casts or reconstruction of views"))
recall = Contract(
    "TypeSec policy tables, Recall.decide and Recall.search on a frozen ranking",
    ordered.claims + ("clearance_ok", "labels_ok", "verdict_ok", "disclosure_ok", "above_clearance",
                      "recall_code", "decision_ok", "decision_iff", "indexed_policy", "insertion_ok",
                      "recall_ok", "recall_hidden", "inline_recall", "fresh_recall", "pooled_recall",
                      "range_recall", "range_hidden", "projected_reason", "projected_action",
                      "matched_gate", "matched_reply", "source_decision", "source_total",
                      "source_order", "source_recall", "source_hidden"),
    ordered.requires + ("recall", "recallProbe"),
    ordered.fragments + ("Policy", "Recall", "RecallPrefix", "RecallRanges",
                         "Operands", "Patterns", "SourceRecall"),
    ordered.assumptions + (
        "a single frozen ranking, authoritative clearance and truthful row facts supplied by the caller",
        "the translator preserves binding identity, call order, branch bodies and constructor names",
        "immutable projections and exhaustive unguarded matches have standard OxCaml semantics",
        "the eager recall theorem observes the ID sequence, excluding timing, logs and the quality of the index"))


def combine(scope, left, right):
    def union(a, b):
        return tuple(dict.fromkeys(a + b))
    return Contract(scope, union(left.claims, right.claims), union(left.requires, right.requires),
                    union(left.fragments, right.fragments), union(left.assumptions, right.assumptions))


ranked_read = combine("Ranked.search on a frozen, authorized ranking",
    combine("Policy and stopping rule", recall, selection),
    Contract("Payload access",
             ("ranked_miss", "ranked_denied", "ranked_granted", "ranked_action", "no_payload",
              "ranked_decision", "ranked_prefix", "ranked_visits", "ranked_hidden", "ranked_eager"),
             fragments=("Ranked",),
             assumptions=("pure total projection and payload function on one immutable revision",
                          "query matching and record facts agree with this request, authority and time",
                          "only reveal projects a payload and it returns the approved value for that occurrence")))

searches = combine("Aurox.First.batch on one acquired view",
    combine("Scheduler and retained views", pool, publication),
    Contract("Ordered requests",
             ("batch_index", "batch_limit", "batch_bounds", "batch_answer", "batch_order",
              "batch_inline", "batch_fresh", "batch_pooled"),
             ("batchProbe",), ("Batch",),
             ("immutable request array, each decision satisfies the First.select contract",
              "request count fits an array, Iarray.length and Iarray.get have standard indexed semantics",
              "Parallel.init has positive jobs and grain and any pool has one live coordinator")))

grouped_read = combine("Queries.search on per-reader facts",
    combine("TypeSec policy and batch search", recall, searches),
    Contract("Per-request policy",
             ("queries_clock", "queries_ceiling", "queries_bounds", "queries_decision",
              "queries_each", "queries_order", "queries_inline", "queries_fresh", "queries_pooled"),
             fragments=("Queries",),
             assumptions=("Iarray.mapi supplies each request with its original index",
                          "each Timed row has one fact per request, Shared rows agree for all readers",
                          "authorized clearances and facts match the request and its retention clock")))

library = combine("Aurox scheduler, histogram, ordered selection and first matches",
                  combine("Eager library", histogram, ordered), searches)
applications = combine("Parallel, string reader, Aurox library and TypeSec recall",
                       combine("Native applications", reader, library),
                       combine("Recall clients", ranked_read, grouped_read))
CONTRACTS = {"antt": arithmetic, "slots": slots, "init": init, "mailbox": mailbox,
             "pool": pool, "reader": reader, "histogram": histogram, "ordered": ordered,
             "first": selection, "snapshot": publication, "batch": searches, "ranked": ranked_read,
             "library": library, "recall": recall, "queries": grouped_read,
             "applications": applications}


def negative_programs(contract, source, program):
    """Run these after clean replay. An unrelated elaboration failure is not a pass."""
    edits = []
    if "slots_ok" in contract.claims:
        edits.append(("saved_read", "store free v = full v", "store free v = invalid"))
        edits.append(("betterPair", "chooseReport i x j y (yes _) = some (i,x)",
                      "chooseReport i x j y (yes _) = some (j,y)"))
        edits.append(("boundedReport", "belowLimit n i x (yes _) = some (i,x)",
                      "belowLimit n i x (yes _) = none"))
    if "Pool" in contract.fragments:
        edits.append(("pool_code", "waitZero ∷ endBatch", "endBatch ∷ waitZero"))
    if "Reader" in contract.fragments:
        edits.append(("reader_code", "flushInline ∷ publishPending", "publishPending ∷ flushInline"))
    if "Adapters" in contract.fragments:
        edits.append(("scheduler_code", "rangeOf ∷ visitRange", "visitRange ∷ rangeOf"))
    if "Histogram" in contract.fragments:
        edits.append(("histogram_code", "awaitParts ∷ zeroOutput", "zeroOutput ∷ awaitParts"))
        edits.append(("reuse_code", "forwardPool ∷ runCounter", "runCounter ∷ forwardPool"))
    if "Selection" in contract.fragments:
        edits.append(("selection_code", "passHidden ∷ takeVisible", "takeVisible ∷ takeVisible"))
    if "First" in contract.fragments:
        edits.extend(first.RULE.negative_edits(program["first"]))
    if "Batch" in contract.fragments:
        edits.extend(batch.RULE.negative_edits(program["batch"]))
    if "Snapshot" in contract.fragments:
        edits.extend(snapshot.RULE.negative_edits(program["snapshot"]))
    if "Queries" in contract.fragments:
        edits.extend(queries.RULE.negative_edits(program["queries"]))
    if "Ranked" in contract.fragments:
        edits.extend(ranked.RULE.negative_edits(program["ranked"]))
    if "Compact" in contract.fragments:
        edits.append(("first_kept", "firstError (some d) (raised e ∷ xs) = firstError (some d) xs",
                      "firstError (some d) (raised e ∷ xs) = firstError (some e) xs"))
        edits.append(("eager_scan", "scanPart zero (value (some x) ∷ xs) = scanPart zero xs",
                      "scanPart zero (value (some x) ∷ xs) = value []"))
        edits.append(("collect_parts", "collectParts next.0 ps next.1", "collectParts (suc k) ps next.1"))
    if "ListScan" in contract.fragments:
        edits.append(("list_scan", "pushHits k xs (x ∷ acc)", "pushHits k xs acc"))
    if "Recall" in contract.fragments:
        edits.append(("recall_code", "searchOnly ∷ revealId", "hideId ∷ revealId"))
    if "Policy" in contract.fragments:
        for claim, name, args, before, after in tables.CHANGES:
            edits.append((claim, tables.equation(name, args, before), tables.equation(name, args, after)))
    if "Operands" in contract.fragments:
        edits.extend(operands.negative_edits(program["operands"]))
    for claim, before, after in edits:
        if before.encode() not in source:
            raise ValueError("missing negative program for " + claim)
        # Change the generated program only. Leave its specification intact.
        yield claim, source.replace(before.encode(), after.encode(), 1)
