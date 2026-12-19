/* Nanoseconds from a single monotonic clock shared by all domains.
   The release benchmarks target 64-bit Linux and macOS. */
#include <caml/mlvalues.h>
#include <time.h>

CAMLprim value vox_clock_ns(value unit)
{
  struct timespec ts;
  if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return Val_long(-1);
  return Val_long((intnat)ts.tv_sec * 1000000000 + ts.tv_nsec);
}
