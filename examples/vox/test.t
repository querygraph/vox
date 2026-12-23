The Guide's complete programs, with the installed library alone

  $ . ../test.sh
  $ run squares
  0 -> 0
  1 -> 1
  2 -> 4
  3 -> 9
  4 -> 16
  5 -> 25
  6 -> 36
  7 -> 49
  8 -> 64
  9 -> 81
  sum = 285
  $ run errors
  first error = 5
  next batch = 12 rows
  $ run bins
  i 4
  m 1
  p 2
  s 4
  $ run prefix
  limit 2 failed on C
  limit 0 failed on C
  B, B

The answers don't depend on the scheduler or the size of a range

  $ edit bins.ml Scheduler.Pooled Scheduler.Fresh
  $ run bins
  i 4
  m 1
  p 2
  s 4
  $ edit prefix.ml '~jobs:3 ~grain:4' '~jobs:3 ~grain:1'
  $ run prefix
  limit 2 failed on C
  limit 0 failed on C
  B, B
  $ edit prefix.ml '~jobs:3 ~grain:1' '~jobs:1 ~grain:1'
  $ run prefix
  limit 2 failed on C
  limit 0 failed on C
  B, B

The command describes the library anywhere

  $ vox explain Aurox.Parallel.init
  Aurox.Parallel.init in parallel.mli
  Return the sequential immutable array or raise the least-index exception after all workers have finished.
  Requires positive jobs and grain, 0 <= n <= Sys.max_array_length, deterministic terminating callback, fresh domains or a live pool on its owning coordinator
  Effects read-only shared inputs, private scratch, no observable callback effects beyond values and exceptions
  Reviewed claims count_ok, range_ok, indexed, disjoint, cursor_safe, slots_ok, joined, init_ok, pooled_init
  $ vox explain Recall.search
  Recall.search in examples/typesec/recall.ml
  Return the first permitted IDs up to the limit in rank order, including duplicates. Inserting inaccessible rows leaves every such prefix unchanged.
  Requires Recall.decide preconditions, one frozen ranking that fits in an array, positive jobs and grain, nonnegative limit, one coordinator per pool
  Effects parallel reads, private list, range buffers or direct slots, observe only the returned IDs, excluding timing and logs
  Reviewed claims indexed_policy, insertion_ok, recall_ok, recall_hidden, inline_recall, fresh_recall, pooled_recall, range_recall, range_hidden, source_total, source_order, source_recall, source_hidden
