/* Elapsed time is monotonic. CPU time includes every domain. */
#if defined(__APPLE__)
#define _DARWIN_C_SOURCE
#define ELAPSED_CLOCK CLOCK_UPTIME_RAW
#else
#define _POSIX_C_SOURCE 200809L
#define ELAPSED_CLOCK CLOCK_MONOTONIC
#endif
#include <stdint.h>
#include <time.h>
#include <caml/mlvalues.h>
#include <caml/alloc.h>
#include <caml/fail.h>

CAMLprim value vox_bench_clock(value cpu) {
  struct timespec now;
  clockid_t clock = Bool_val(cpu) ? CLOCK_PROCESS_CPUTIME_ID : ELAPSED_CLOCK;
  if (clock_gettime(clock, &now) != 0) caml_failwith("clock_gettime");
  return caml_copy_int64((int64_t)now.tv_sec * INT64_C(1000000000) + now.tv_nsec);
}
